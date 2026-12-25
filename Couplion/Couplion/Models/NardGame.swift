import Foundation

// MARK: - Basic types

/// Player 1 = `.white` (moves 24 -> 1, home board = points 1...6, bears off past point 1).
/// Player 2 = `.black` (moves 1 -> 24, home board = points 19...24, bears off past point 24).
enum NardSide: String, CaseIterable, Hashable {
    case white, black

    var other: NardSide { self == .white ? .black : .white }
    /// Direction of travel along point numbers.
    var direction: Int { self == .white ? -1 : 1 }
    var homeRange: ClosedRange<Int> { self == .white ? 1...6 : 19...24 }
    /// Point where a checker enters from the bar with the given die (opponent's home board).
    func entryPoint(die: Int) -> Int { self == .white ? 25 - die : die }
    /// Pips a checker on `point` still has to travel to bear off.
    func pipDistance(from point: Int) -> Int { self == .white ? point : 25 - point }
}

enum NardLocation: Hashable {
    case bar
    case point(Int)   // 1...24
    case off
}

struct NardMove: Hashable {
    let from: NardLocation
    let to: NardLocation
    let die: Int
    let isHit: Bool
}

/// Surfaced to the UI when a turn ends without the player using every die.
enum NardTurnEvent: Equatable {
    /// Rolled, but nothing could be played; the turn was passed automatically.
    case noLegalMoves(side: NardSide, dice: [Int])
    /// Some dice were played, the rest could not be; the turn ended automatically.
    case unplayableDiceForfeited(side: NardSide, dice: [Int])
}

typealias NardDieRoller = () -> Int

// MARK: - Position (board state + move generation, no turn bookkeeping)

struct NardPosition: Equatable {
    static let checkersPerSide = 15

    /// Index 0 = point 1 ... index 23 = point 24. Positive = white checkers, negative = black checkers.
    var board: [Int]
    var bar: [NardSide: Int]
    var borneOff: [NardSide: Int]

    static var start: NardPosition {
        var b = Array(repeating: 0, count: 24)
        for (p, n) in [(24, 2), (13, 5), (8, 3), (6, 5)] {
            b[p - 1] = n          // white
            b[25 - p - 1] = -n    // black, mirrored
        }
        return NardPosition(board: b, bar: [.white: 0, .black: 0], borneOff: [.white: 0, .black: 0])
    }

    func count(_ side: NardSide, at point: Int) -> Int {
        let v = board[point - 1]
        return side == .white ? max(v, 0) : max(-v, 0)
    }

    func barCount(_ side: NardSide) -> Int { bar[side, default: 0] }
    func borneOffCount(_ side: NardSide) -> Int { borneOff[side, default: 0] }

    func canBearOff(_ side: NardSide) -> Bool {
        guard barCount(side) == 0 else { return false }
        let inHome = side.homeRange.reduce(0) { $0 + count(side, at: $1) }
        return inHome + borneOffCount(side) == Self.checkersPerSide
    }

    private func hasChecker(_ side: NardSide, fartherThanPips pip: Int) -> Bool {
        (1...24).contains { count(side, at: $0) > 0 && side.pipDistance(from: $0) > pip }
    }

    /// Single-die moves ignoring the "must play as many dice as possible" rules.
    func moves(for side: NardSide, die: Int) -> [NardMove] {
        let opp = side.other
        if barCount(side) > 0 {
            let p = side.entryPoint(die: die)
            let oc = count(opp, at: p)
            guard oc < 2 else { return [] }
            return [NardMove(from: .bar, to: .point(p), die: die, isHit: oc == 1)]
        }
        var out: [NardMove] = []
        let bearing = canBearOff(side)
        for p in 1...24 where count(side, at: p) > 0 {
            let t = p + side.direction * die
            if (1...24).contains(t) {
                let oc = count(opp, at: t)
                if oc < 2 { out.append(NardMove(from: .point(p), to: .point(t), die: die, isHit: oc == 1)) }
            } else if bearing {
                let pip = side.pipDistance(from: p)
                if pip == die || (die > pip && !hasChecker(side, fartherThanPips: pip)) {
                    out.append(NardMove(from: .point(p), to: .off, die: die, isHit: false))
                }
            }
        }
        return out
    }

    private mutating func add(_ side: NardSide, at point: Int, _ delta: Int) {
        board[point - 1] += side == .white ? delta : -delta
    }

    mutating func apply(_ m: NardMove, by side: NardSide) {
        switch m.from {
        case .bar: bar[side, default: 0] -= 1
        case .point(let p): add(side, at: p, -1)
        case .off: break
        }
        switch m.to {
        case .point(let t):
            if m.isHit {
                board[t - 1] = 0
                bar[side.other, default: 0] += 1
            }
            add(side, at: t, 1)
        case .off: borneOff[side, default: 0] += 1
        case .bar: break
        }
    }

    /// Max number of the remaining dice that can be played in sequence.
    func maxPlayable(side: NardSide, remaining: [Int]) -> Int {
        var best = 0
        for die in Set(remaining) {
            for m in moves(for: side, die: die) {
                var next = self
                next.apply(m, by: side)
                var rest = remaining
                if let i = rest.firstIndex(of: die) { rest.remove(at: i) }
                best = max(best, 1 + next.maxPlayable(side: side, remaining: rest))
                if best == remaining.count { return best }
            }
        }
        return best
    }
}

// MARK: - Game

/// Local short-nardy (backgammon-style start, hitting + bar) rules engine. No UI dependencies.
/// TODO(backend): server-authoritative dice and move validation for remote play.
struct NardGame {
    private(set) var position: NardPosition
    private(set) var turn: NardSide
    /// Current turn's roll (empty until rolled; cleared when the turn ends).
    private(set) var dice: [Int] = []
    /// Dice values still to play this turn (four entries for doubles).
    private(set) var remainingMoves: [Int] = []
    /// Most recent roll, kept after the turn ends (for display).
    private(set) var lastRoll: [Int] = []
    private(set) var lastEvent: NardTurnEvent?
    private(set) var legal: [NardMove] = []

    private struct Snapshot {
        let position: NardPosition
        let turn: NardSide
        let dice: [Int]
        let remaining: [Int]
        let event: NardTurnEvent?
    }
    private var history: [Snapshot] = []
    private let dieRoller: NardDieRoller

    static let systemDieRoller: NardDieRoller = {
        var rng = SystemRandomNumberGenerator()
        return Int.random(in: 1...6, using: &rng)
    }

    init(dieRoller: @escaping NardDieRoller = NardGame.systemDieRoller) {
        self.init(position: .start, turn: .white, dieRoller: dieRoller)
    }

    /// Custom position (tests / harnesses).
    init(position: NardPosition, turn: NardSide = .white, dieRoller: @escaping NardDieRoller = NardGame.systemDieRoller) {
        self.position = position
        self.turn = turn
        self.dieRoller = dieRoller
    }

    // MARK: Read access

    var board: [Int] { position.board }
    var bar: [NardSide: Int] { position.bar }
    var borneOff: [NardSide: Int] { position.borneOff }
    var hasRolled: Bool { !dice.isEmpty }
    var canUndo: Bool { !history.isEmpty }

    var winner: NardSide? {
        NardSide.allCases.first { position.borneOffCount($0) == NardPosition.checkersPerSide }
    }

    /// Checkers of `side` on `point` (1...24).
    func checkerCount(_ side: NardSide, at point: Int) -> Int { position.count(side, at: point) }

    func pipCount(for side: NardSide) -> Int {
        let onBoard = (1...24).reduce(0) { $0 + position.count(side, at: $1) * side.pipDistance(from: $1) }
        return onBoard + position.barCount(side) * 25
    }

    func legalMoves() -> [NardMove] { legal }
    func legalMoves(from location: NardLocation) -> [NardMove] { legal.filter { $0.from == location } }

    // MARK: Mutation

    /// Rolls with the injected roller. Returns false if a roll is not allowed now.
    @discardableResult
    mutating func rollDice() -> Bool {
        rollDice(dieRoller(), dieRoller())
    }

    /// Rolls forced values (tests / server-supplied dice).
    @discardableResult
    mutating func rollDice(_ a: Int, _ b: Int) -> Bool {
        guard winner == nil, dice.isEmpty, (1...6).contains(a), (1...6).contains(b) else { return false }
        history.removeAll()
        lastEvent = nil
        dice = [a, b]
        lastRoll = dice
        remainingMoves = a == b ? Array(repeating: a, count: 4) : [a, b]
        refreshLegal()
        if legal.isEmpty {
            lastEvent = .noLegalMoves(side: turn, dice: dice)
            endTurn()
        }
        return true
    }

    /// Applies a move from `legalMoves()`. Returns false (no change) if it is not legal.
    @discardableResult
    mutating func apply(_ move: NardMove) -> Bool {
        guard legal.contains(move) else { return false }
        history.append(Snapshot(position: position, turn: turn, dice: dice, remaining: remainingMoves, event: lastEvent))
        lastEvent = nil
        let side = turn
        position.apply(move, by: side)
        if let i = remainingMoves.firstIndex(of: move.die) { remainingMoves.remove(at: i) }
        if winner != nil {
            remainingMoves = []
            legal = []
            return true
        }
        if remainingMoves.isEmpty {
            endTurn()
            return true
        }
        refreshLegal()
        if legal.isEmpty {
            lastEvent = .unplayableDiceForfeited(side: side, dice: remainingMoves)
            endTurn()
        }
        return true
    }

    /// Undoes the last move. Allowed until the next player rolls (so a move that auto-ended the turn can still be undone).
    @discardableResult
    mutating func undoLastMoveInTurn() -> Bool {
        guard let s = history.popLast() else { return false }
        position = s.position
        turn = s.turn
        dice = s.dice
        lastRoll = s.dice
        remainingMoves = s.remaining
        lastEvent = s.event
        refreshLegal()
        return true
    }

    // MARK: Internals

    private mutating func endTurn() {
        turn = turn.other
        dice = []
        remainingMoves = []
        legal = []
    }

    private mutating func refreshLegal() {
        guard winner == nil, !remainingMoves.isEmpty else { legal = []; return }
        let total = position.maxPlayable(side: turn, remaining: remainingMoves)
        var result: [NardMove] = []
        if total > 0 {
            for die in Set(remainingMoves).sorted() {
                for m in position.moves(for: turn, die: die) {
                    var next = position
                    next.apply(m, by: turn)
                    var rest = remainingMoves
                    if let i = rest.firstIndex(of: die) { rest.remove(at: i) }
                    if 1 + next.maxPlayable(side: turn, remaining: rest) == total { result.append(m) }
                }
            }
            // Only one die can be played: it must be the larger one if that is possible.
            if total == 1, remainingMoves.count == 2, remainingMoves[0] != remainingMoves[1],
               let big = remainingMoves.max(), result.contains(where: { $0.die == big }) {
                result = result.filter { $0.die == big }
            }
        }
        legal = result
    }
}

// MARK: - Online (server) state

/// Turn event on the wire (shared by short and long nardy).
struct NardEventState: Codable, Equatable {
    var kind: String          // "noLegalMoves" | "forfeited"
    var side: String          // NardSide.rawValue
    var dice: [Int]
}

/// Wire form of a short-nardy game stored in `game_sessions.state`. Side arrays are [white, black].
struct NardGameState: Codable, Equatable {
    var board: [Int]
    var bar: [Int]
    var borneOff: [Int]
    var turn: String
    var dice: [Int]
    var remaining: [Int]
    var lastRoll: [Int]
    var event: NardEventState?
}

extension NardGame {
    var state: NardGameState {
        let ev: NardEventState? = switch lastEvent {
        case .noLegalMoves(let s, let d): NardEventState(kind: "noLegalMoves", side: s.rawValue, dice: d)
        case .unplayableDiceForfeited(let s, let d): NardEventState(kind: "forfeited", side: s.rawValue, dice: d)
        case nil: nil
        }
        return NardGameState(board: position.board,
                             bar: [position.barCount(.white), position.barCount(.black)],
                             borneOff: [position.borneOffCount(.white), position.borneOffCount(.black)],
                             turn: turn.rawValue, dice: dice, remaining: remainingMoves, lastRoll: lastRoll, event: ev)
    }

    /// Restores a game from server state (legal moves are recomputed locally); nil if malformed.
    init?(state s: NardGameState) {
        guard s.board.count == 24, s.bar.count == 2, s.borneOff.count == 2, let turn = NardSide(rawValue: s.turn),
              s.dice.allSatisfy({ (1...6).contains($0) }), s.remaining.allSatisfy({ (1...6).contains($0) }) else { return nil }
        let pos = NardPosition(board: s.board, bar: [.white: s.bar[0], .black: s.bar[1]],
                               borneOff: [.white: s.borneOff[0], .black: s.borneOff[1]])
        self.init(position: pos, turn: turn)
        dice = s.dice
        remainingMoves = s.remaining
        lastRoll = s.lastRoll
        if let e = s.event, let side = NardSide(rawValue: e.side) {
            lastEvent = e.kind == "noLegalMoves" ? .noLegalMoves(side: side, dice: e.dice) : .unplayableDiceForfeited(side: side, dice: e.dice)
        }
        refreshLegal()
    }
}
