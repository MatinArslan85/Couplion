import Foundation

// MARK: - Paths (all rules are expressed in path-index space)

extension NardSide {
    /// Ordered 24 board points a side travels, index 0 = head point, index 23 = last point before bearing off.
    /// White: 24 -> 1.  Black: 12 -> 1, then 24 -> 13. Both sides circulate in the same rotational direction.
    var longPath: [Int] {
        self == .white ? LongNardPaths.white : LongNardPaths.black
    }
    var longHead: Int { longPath[0] }
    /// Path indices 18...23 (white: points 6...1, black: points 18...13).
    static let longHomeIndices = 18...23
    /// Index of `point` on this side's path.
    func longIndex(of point: Int) -> Int { longPath.firstIndex(of: point)! }
    /// Pips a checker at path index `i` still has to travel to bear off.
    func longPips(atIndex i: Int) -> Int { 24 - i }
}

enum LongNardPaths {
    static let white: [Int] = Array((1...24).reversed())
    static let black: [Int] = Array((1...12).reversed()) + Array((13...24).reversed())
    /// opponent-path index lookup tables (point -> index)
    static let whiteIndex: [Int] = { var t = Array(repeating: 0, count: 25); for (i, p) in white.enumerated() { t[p] = i }; return t }()
    static let blackIndex: [Int] = { var t = Array(repeating: 0, count: 25); for (i, p) in black.enumerated() { t[p] = i }; return t }()
}

private extension NardSide {
    func idx(_ point: Int) -> Int { self == .white ? LongNardPaths.whiteIndex[point] : LongNardPaths.blackIndex[point] }
}

// MARK: - Types

struct LongNardMove: Hashable {
    let from: NardLocation   // .point only
    let to: NardLocation     // .point or .off
    let die: Int
}

enum LongNardTurnEvent: Equatable {
    case noLegalMoves(side: NardSide, dice: [Int])
    case unplayableDiceForfeited(side: NardSide, dice: [Int])
}

// MARK: - Position

struct LongNardPosition: Equatable {
    static let checkersPerSide = 15
    static let blockLength = 6

    /// Index 0 = point 1 ... 23 = point 24. Positive = white, negative = black.
    var board: [Int]
    var borneOff: [NardSide: Int]
    /// Checkers taken from the head this turn, and how many are allowed (1, or 2 on a qualifying first-turn double).
    var headTaken = 0
    var headAllowance = 1

    static var start: LongNardPosition {
        var b = Array(repeating: 0, count: 24)
        b[24 - 1] = 15
        b[12 - 1] = -15
        return LongNardPosition(board: b, borneOff: [.white: 0, .black: 0])
    }

    func count(_ side: NardSide, at point: Int) -> Int {
        let v = board[point - 1]
        return side == .white ? max(v, 0) : max(-v, 0)
    }
    func borneOffCount(_ side: NardSide) -> Int { borneOff[side, default: 0] }

    func canBearOff(_ side: NardSide) -> Bool {
        let path = side.longPath
        let inHome = NardSide.longHomeIndices.reduce(0) { $0 + count(side, at: path[$1]) }
        return inHome + borneOffCount(side) == Self.checkersPerSide
    }

    /// BLOCK (PRIME) RULE, exact formulation:
    /// A move is illegal if, after it, the mover owns >= 6 consecutive occupied points in path order
    /// (the run containing the destination) AND no opponent checker is "ahead" of that run.
    /// "Ahead" = in the OPPONENT's path-index space, an opponent checker sits on an index greater than the
    /// largest opponent-index of any point in the run (it has already passed the run), or the opponent has
    /// already borne off a checker. A run that spans the opponent's path start/end wraps to index 23, so nobody is ahead.
    static func formsIllegalBlock(_ board: LongNardPosition, side: NardSide, throughPoint point: Int) -> Bool {
        let path = side.longPath
        let i = side.idx(point)
        func occ(_ k: Int) -> Bool { board.count(side, at: path[k]) > 0 }
        guard occ(i) else { return false }
        var lo = i, hi = i
        while lo > 0 && occ(lo - 1) { lo -= 1 }
        while hi < 23 && occ(hi + 1) { hi += 1 }
        guard hi - lo + 1 >= blockLength else { return false }
        let opp = side.other
        let maxOppIdx = (lo...hi).map { opp.idx(path[$0]) }.max()!
        if board.borneOffCount(opp) > 0 { return false }
        for p in 1...24 where board.count(opp, at: p) > 0 && opp.idx(p) > maxOppIdx { return false }
        return true
    }

    func moves(for side: NardSide, die: Int) -> [LongNardMove] {
        let opp = side.other
        let path = side.longPath
        let bearing = canBearOff(side)
        var out: [LongNardMove] = []
        for i in 0..<24 {
            let p = path[i]
            guard count(side, at: p) > 0 else { continue }
            if i == 0 && headTaken >= headAllowance { continue }
            let t = i + die
            if t <= 23 {
                let tp = path[t]
                guard count(opp, at: tp) == 0 else { continue }
                if count(side, at: tp) == 0 {
                    var next = self
                    next.apply(LongNardMove(from: .point(p), to: .point(tp), die: die), by: side)
                    if Self.formsIllegalBlock(next, side: side, throughPoint: tp) { continue }
                }
                out.append(LongNardMove(from: .point(p), to: .point(tp), die: die))
            } else if bearing {
                let pips = side.longPips(atIndex: i)
                let fartherBack = (0..<i).contains { count(side, at: path[$0]) > 0 }
                if pips == die || (die > pips && !fartherBack) {
                    out.append(LongNardMove(from: .point(p), to: .off, die: die))
                }
            }
        }
        return out
    }

    mutating func apply(_ m: LongNardMove, by side: NardSide) {
        let sign = side == .white ? 1 : -1
        if case .point(let p) = m.from {
            board[p - 1] -= sign
            if p == side.longHead { headTaken += 1 }
        }
        switch m.to {
        case .point(let t): board[t - 1] += sign
        case .off: borneOff[side, default: 0] += 1
        case .bar: break
        }
    }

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

/// Local long-nardy (Uzun nərd) rules engine. No UI dependencies. Shares `NardSide`, `NardLocation`, `NardDieRoller` with short nardy.
struct LongNardGame {
    private(set) var position: LongNardPosition
    private(set) var turn: NardSide
    private(set) var dice: [Int] = []
    private(set) var remainingMoves: [Int] = []
    private(set) var lastRoll: [Int] = []
    private(set) var lastEvent: LongNardTurnEvent?
    private(set) var legal: [LongNardMove] = []
    /// Completed turns per side (a first-turn double 3-3/4-4/6-6 allows two head checkers).
    private(set) var turnsTaken: [NardSide: Int] = [.white: 0, .black: 0]

    private struct Snapshot {
        let position: LongNardPosition
        let turn: NardSide
        let dice: [Int]
        let remaining: [Int]
        let event: LongNardTurnEvent?
        let turnsTaken: [NardSide: Int]
    }
    private var history: [Snapshot] = []
    private let dieRoller: NardDieRoller

    static let systemDieRoller: NardDieRoller = {
        var rng = SystemRandomNumberGenerator()
        return Int.random(in: 1...6, using: &rng)
    }

    init(dieRoller: @escaping NardDieRoller = LongNardGame.systemDieRoller) {
        self.init(position: .start, turn: .white, dieRoller: dieRoller)
    }

    init(position: LongNardPosition, turn: NardSide = .white, dieRoller: @escaping NardDieRoller = LongNardGame.systemDieRoller) {
        self.position = position
        self.turn = turn
        self.dieRoller = dieRoller
    }

    // MARK: Read access

    var board: [Int] { position.board }
    var borneOff: [NardSide: Int] { position.borneOff }
    var hasRolled: Bool { !dice.isEmpty }
    var canUndo: Bool { !history.isEmpty }
    var winner: NardSide? {
        NardSide.allCases.first { position.borneOffCount($0) == LongNardPosition.checkersPerSide }
    }
    func headPoint(for side: NardSide) -> Int { side.longHead }
    func checkerCount(_ side: NardSide, at point: Int) -> Int { position.count(side, at: point) }
    func pipCount(for side: NardSide) -> Int {
        let path = side.longPath
        return (0..<24).reduce(0) { $0 + position.count(side, at: path[$1]) * side.longPips(atIndex: $1) }
    }
    func legalMoves() -> [LongNardMove] { legal }
    func legalMoves(from location: NardLocation) -> [LongNardMove] { legal.filter { $0.from == location } }

    // MARK: Mutation

    @discardableResult
    mutating func rollDice() -> Bool { rollDice(dieRoller(), dieRoller()) }

    @discardableResult
    mutating func rollDice(_ a: Int, _ b: Int) -> Bool {
        guard winner == nil, dice.isEmpty, (1...6).contains(a), (1...6).contains(b) else { return false }
        history.removeAll()
        lastEvent = nil
        dice = [a, b]
        lastRoll = dice
        remainingMoves = a == b ? Array(repeating: a, count: 4) : [a, b]
        position.headTaken = 0
        position.headAllowance = (turnsTaken[turn, default: 0] == 0 && a == b && [3, 4, 6].contains(a)) ? 2 : 1
        refreshLegal()
        if legal.isEmpty {
            lastEvent = .noLegalMoves(side: turn, dice: dice)
            endTurn()
        }
        return true
    }

    @discardableResult
    mutating func apply(_ move: LongNardMove) -> Bool {
        guard legal.contains(move) else { return false }
        history.append(Snapshot(position: position, turn: turn, dice: dice, remaining: remainingMoves, event: lastEvent, turnsTaken: turnsTaken))
        lastEvent = nil
        let side = turn
        position.apply(move, by: side)
        if let i = remainingMoves.firstIndex(of: move.die) { remainingMoves.remove(at: i) }
        if winner != nil { remainingMoves = []; legal = []; return true }
        if remainingMoves.isEmpty { endTurn(); return true }
        refreshLegal()
        if legal.isEmpty {
            lastEvent = .unplayableDiceForfeited(side: side, dice: remainingMoves)
            endTurn()
        }
        return true
    }

    @discardableResult
    mutating func undoLastMoveInTurn() -> Bool {
        guard let s = history.popLast() else { return false }
        position = s.position
        turn = s.turn
        dice = s.dice
        lastRoll = s.dice
        remainingMoves = s.remaining
        lastEvent = s.event
        turnsTaken = s.turnsTaken
        refreshLegal()
        return true
    }

    // MARK: Internals

    private mutating func endTurn() {
        turnsTaken[turn, default: 0] += 1
        turn = turn.other
        dice = []
        remainingMoves = []
        legal = []
        position.headTaken = 0
        position.headAllowance = 1
    }

    private mutating func refreshLegal() {
        guard winner == nil, !remainingMoves.isEmpty else { legal = []; return }
        let total = position.maxPlayable(side: turn, remaining: remainingMoves)
        var result: [LongNardMove] = []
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
            if total == 1, remainingMoves.count == 2, remainingMoves[0] != remainingMoves[1],
               let big = remainingMoves.max(), result.contains(where: { $0.die == big }) {
                result = result.filter { $0.die == big }
            }
        }
        legal = result
    }
}

// MARK: - Online (server) state

/// Wire form of a long-nardy game stored in `game_sessions.state`. Side arrays are [white, black].
struct LongNardGameState: Codable, Equatable {
    var board: [Int]
    var borneOff: [Int]
    var headTaken: Int
    var headAllowance: Int
    var turnsTaken: [Int]
    var turn: String
    var dice: [Int]
    var remaining: [Int]
    var lastRoll: [Int]
    var event: NardEventState?
}

extension LongNardGame {
    var state: LongNardGameState {
        let ev: NardEventState? = switch lastEvent {
        case .noLegalMoves(let s, let d): NardEventState(kind: "noLegalMoves", side: s.rawValue, dice: d)
        case .unplayableDiceForfeited(let s, let d): NardEventState(kind: "forfeited", side: s.rawValue, dice: d)
        case nil: nil
        }
        return LongNardGameState(board: position.board,
                                 borneOff: [position.borneOffCount(.white), position.borneOffCount(.black)],
                                 headTaken: position.headTaken, headAllowance: position.headAllowance,
                                 turnsTaken: [turnsTaken[.white, default: 0], turnsTaken[.black, default: 0]],
                                 turn: turn.rawValue, dice: dice, remaining: remainingMoves, lastRoll: lastRoll, event: ev)
    }

    init?(state s: LongNardGameState) {
        guard s.board.count == 24, s.borneOff.count == 2, s.turnsTaken.count == 2, let turn = NardSide(rawValue: s.turn),
              s.dice.allSatisfy({ (1...6).contains($0) }), s.remaining.allSatisfy({ (1...6).contains($0) }) else { return nil }
        var pos = LongNardPosition(board: s.board, borneOff: [.white: s.borneOff[0], .black: s.borneOff[1]])
        pos.headTaken = s.headTaken
        pos.headAllowance = s.headAllowance
        self.init(position: pos, turn: turn)
        dice = s.dice
        remainingMoves = s.remaining
        lastRoll = s.lastRoll
        turnsTaken = [.white: s.turnsTaken[0], .black: s.turnsTaken[1]]
        if let e = s.event, let side = NardSide(rawValue: e.side) {
            lastEvent = e.kind == "noLegalMoves" ? .noLegalMoves(side: side, dice: e.dice) : .unplayableDiceForfeited(side: side, dice: e.dice)
        }
        refreshLegal()
    }
}
