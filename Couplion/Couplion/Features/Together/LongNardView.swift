import SwiftUI

/// Long nardy (Uzun nərd), local pass-and-play on one device. No hitting; 15 checkers start on one head point.
/// TODO(backend): server-authoritative dice and moves for remote play between partners.
struct LongNardView: View {
    /// When set, plays against the partner through `game_sessions` (white = first player). Nil = local pass-and-play practice.
    var online: OnlineGameController? = nil
    @State private var game = LongNardGame()
    @State private var selected: Int?
    @State private var isRolling = false
    @State private var rollingFaces: [Int] = [1, 1]
    @State private var showWin = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var mySide: NardSide? { online.map { $0.isFirstPlayer ? .white : .black } }
    /// Offline: always true. Online: only the player whose turn it is (server and local state agree).
    private var canAct: Bool { online == nil || (online!.isMyTurn && game.turn == mySide) }

    private func who(_ s: NardSide) -> String {
        guard let online else { return s.playerName }
        return s == mySide ? L("You") : online.partnerName
    }

    private var status: String {
        if let w = game.winner { return online == nil ? L("%@ wins!", w.playerName) : (w == mySide ? L("You win!") : L("%@ wins!", online!.partnerName)) }
        if let online, online.game?.status != "active", online.game?.status != "waiting" {
            if online.game?.status == "abandoned" { return L("Game cancelled") }
            return online.iWon ? L("You win!") : L("%@ wins!", online.partnerName)
        }
        let who = online == nil ? L("%@'s turn", game.turn.playerName) : (game.turn == mySide ? L("Your turn") : L("%@'s turn", online!.partnerName))
        if !game.hasRolled { return L("%@: roll the dice", who) }
        let n = game.remainingMoves.count
        return n == 1 ? L("%@: 1 move left", who) : L("%@: %lld moves left", who, n)
    }

    private var eventMessage: String? {
        switch game.lastEvent {
        case .noLegalMoves(let side, let dice):
            L("%@ rolled %@ but has no legal move. Turn passes to %@.", who(side), describe(dice), who(side.other))
        case .unplayableDiceForfeited(let side, let dice):
            L("%@ can't play the remaining %@. Turn passes to %@.", who(side), describe(dice), who(side.other))
        case nil: nil
        }
    }

    private func describe(_ dice: [Int]) -> String {
        if dice.count == 4 || (dice.count == 2 && dice[0] == dice[1]) { return L("double %lld", dice[0]) }
        switch dice.count {
        case 2: return L("%lld and %lld", dice[0], dice[1])
        case 3: return L("%lld, %lld and %lld", dice[0], dice[1], dice[2])
        default: return dice.map(String.init).joined(separator: ", ")
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.md) {
                Text(status).appText(.headlineSm, color: AppColor.deepBurgundy)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                if let msg = eventMessage {
                    Label { Text(msg).appText(.bodySm, color: AppColor.onSurface) } icon: {
                        Image(systemName: "arrow.uturn.right.circle").foregroundStyle(AppColor.secondary)
                    }
                    .padding(AppSpacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
                LongNardBoardView(game: game, selected: selected, onTapPoint: tapPoint)
                    .frame(maxWidth: 600)
                legend
                LongNardTrayRow(game: game, selected: selected, onTap: tapTray)
                    .frame(maxWidth: 600)
                diceRow
                CouplionButton(title: "Roll dice", systemImage: "die.face.5") { roll() }
                    .disabled(game.hasRolled || game.winner != nil || isRolling || !canAct)
                    .frame(maxWidth: 600)
                if online == nil {
                    HStack(spacing: AppSpacing.sm) {
                        CouplionButton(title: "Undo", variant: .secondary, systemImage: "arrow.uturn.backward") {
                            if game.undoLastMoveInTurn() { selected = nil; announce(L("Move undone")) }
                        }
                        .disabled(!game.canUndo)
                        CouplionButton(title: "New game", variant: .secondary, systemImage: "arrow.counterclockwise") {
                            game = LongNardGame(); selected = nil; showWin = false
                        }
                    }
                    .frame(maxWidth: 600)
                } else if let msg = online?.errorMessage {
                    Text(msg).appText(.bodySm, color: AppColor.primaryContainer).multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
            .frame(maxWidth: .infinity)
        }
        .background(AmbientBackground())
        .navigationTitle("Uzun nərd")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { sync() }
        .onChange(of: online?.syncKey) { _, _ in sync() }
        .alert(game.winner.map { online == nil ? L("%@ wins!", $0.playerName) : ($0 == mySide ? L("You win!") : L("%@ wins!", online!.partnerName)) } ?? "", isPresented: $showWin) {
            if online == nil { Button("New game") { game = LongNardGame(); selected = nil } }
            Button("Close", role: .cancel) {}
        } message: {
            Text("All 15 checkers borne off. Well played, both of you.")
        }
    }

    private var legend: some View {
        Text("H marks each head point. White starts at 24 and goes home to 6–1; Black starts at 12 and goes home to 18–13. Both travel counter-clockwise.")
            .appText(.bodySm, color: AppColor.onSurfaceVariant)
            .frame(maxWidth: 600, alignment: .leading)
            .accessibilityLabel("White head is point 24, home points 6 to 1. Black head is point 12, home points 18 to 13. Both travel counter-clockwise.")
    }

    // MARK: Dice

    private var diceRow: some View {
        let faces: [Int] = isRolling ? rollingFaces : (game.hasRolled ? game.dice : game.lastRoll)
        let isDouble = faces.count == 2 && faces[0] == faces[1] && !isRolling
        let shown = isDouble ? Array(repeating: faces[0], count: 4) : faces
        let usedCount = isDouble ? 4 - game.remainingMoves.count : 0
        return HStack(spacing: AppSpacing.sm) {
            ForEach(Array(shown.enumerated()), id: \.offset) { i, v in
                let used: Bool = {
                    if isRolling { return false }
                    if isDouble { return i < usedCount }
                    return !game.hasRolled || !game.remainingMoves.contains(v)
                }()
                NardDieView(value: v, used: used)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .accessibilityElement(children: .contain)
    }

    private func roll() {
        guard canAct, !game.hasRolled, game.winner == nil, !isRolling else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        selected = nil
        if reduceMotion { finishRoll(); return }
        isRolling = true
        Task {
            for _ in 0..<7 {
                rollingFaces = [Int.random(in: 1...6), Int.random(in: 1...6)]
                try? await Task.sleep(for: .milliseconds(70))
            }
            isRolling = false
            finishRoll()
        }
    }

    private func finishRoll() {
        game.rollDice()
        var msg = L("%@.", describe(game.lastRoll))
        if let e = eventMessage { msg += " " + e }
        announce(L("Rolled %@", msg))
        submitOnline(GameMoveInfo(kind: "roll"))
    }

    // MARK: Taps

    private func tapPoint(_ p: Int) {
        guard canAct, game.hasRolled, game.winner == nil, !isRolling else { return }
        if let sel = selected, let m = game.legalMoves(from: .point(sel)).filter({ $0.to == .point(p) }).min(by: { $0.die < $1.die }) {
            perform(m); return
        }
        selected = game.legalMoves(from: .point(p)).isEmpty || selected == p ? nil : p
        if selected != nil { announce(L("Point %lld selected", p)) }
    }

    private func tapTray(_ side: NardSide) {
        guard canAct, side == game.turn, let sel = selected,
              let m = game.legalMoves(from: .point(sel)).filter({ $0.to == .off }).min(by: { $0.die < $1.die }) else { return }
        perform(m)
    }

    private func perform(_ m: LongNardMove) {
        let mover = game.turn
        guard game.apply(m) else { return }
        selected = nil
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        var msg = L("%@ moved from %@ to %@", who(mover), displayName(m.from), displayName(m.to))
        if let e = eventMessage { msg += ". " + e }
        if let w = game.winner { msg += ". " + (online != nil && w == mySide ? L("%@ win", who(w)) : L("%@ wins", who(w))); showWin = true }
        announce(msg)
        submitOnline(GameMoveInfo(kind: "move", from: name(m.from), to: name(m.to), die: m.die))
    }

    // MARK: Online

    private func sync() {
        guard let online else { return }
        if let st = online.state(as: LongNardGameState.self), let g = LongNardGame(state: st) { game = g; selected = nil }
    }

    /// Sends the already-validated local result. The turn stays with me while my side is still on turn (partial moves, doubles).
    private func submitOnline(_ info: GameMoveInfo) {
        guard let online, let mySide else { return }
        let snapshot = game
        let winner = snapshot.winner
        Task {
            let ok = await online.submit(move: info, newState: snapshot.state, finished: winner != nil,
                                         winnerIsFirstPlayer: winner.map { $0 == .white },
                                         keepTurn: winner == nil && snapshot.turn == mySide)
            if !ok { sync() }
        }
    }

    private func name(_ l: NardLocation) -> String {
        switch l {
        case .bar: "the bar"
        case .point(let p): "point \(p)"
        case .off: "off the board"
        }
    }

    private func displayName(_ l: NardLocation) -> String {
        switch l {
        case .bar: L("the bar")
        case .point(let p): L("point %lld", p)
        case .off: L("off the board")
        }
    }

    private func announce(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}

#Preview { NavigationStack { LongNardView() } }
