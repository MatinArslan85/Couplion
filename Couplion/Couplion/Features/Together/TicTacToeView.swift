import SwiftUI

/// Local pass-and-play (practice) or, with `online`, a game against the partner stored in `game_sessions`.
/// Online: the mover validates with the local rules engine and submits the new state; the partner's moves arrive by polling.
struct TicTacToeView: View {
    var online: OnlineGameController? = nil
    @State private var game = TicTacToeGame()

    private var myMark: TTTMark? { online.map { $0.isFirstPlayer ? .x : .o } }
    private var canAct: Bool { online == nil || (online!.isMyTurn && game.current == myMark) }

    private var status: String {
        switch game.result {
        case .inProgress:
            if let online {
                if online.game?.status == "abandoned" { return L("Game cancelled") }
                return canAct ? L("Your turn (%@)", game.current.rawValue) : L("%@'s turn (%@)", online.partnerName, game.current.rawValue)
            }
            return L("%@'s turn", game.current.rawValue)
        case .win(let m, _):
            if online != nil { return m == myMark ? L("You win!") : L("%@ wins!", online!.partnerName) }
            return L("%@ wins!", m.rawValue)
        case .draw: return L("It's a draw")
        }
    }

    private func sync() {
        guard let online else { return }
        if let s = online.state(as: TTTState.self), let g = TicTacToeGame(state: s) { game = g }
    }

    private func play(_ i: Int) {
        guard canAct else { return }
        guard let online else {
            if game.play(i) { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            return
        }
        var next = game
        guard next.play(i) else { return }
        game = next
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        var winnerFirst: Bool? = nil
        if case .win(let m, _) = next.result { winnerFirst = (m == .x) }
        Task {
            let ok = await online.submit(move: GameMoveInfo(kind: "play", cell: i), newState: next.state,
                                         finished: next.isOver, winnerIsFirstPlayer: winnerFirst, keepTurn: false)
            if !ok { sync() }
        }
    }

    private var winLine: [Int] { if case .win(_, let l) = game.result { return l } else { return [] } }

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            Text(status).appText(.headlineMd, color: AppColor.deepBurgundy)
                .accessibilityAddTraits(.isHeader)
            Grid(horizontalSpacing: AppSpacing.sm, verticalSpacing: AppSpacing.sm) {
                ForEach(0..<3, id: \.self) { r in
                    GridRow { ForEach(0..<3, id: \.self) { c in cell(r * 3 + c) } }
                }
            }
            .frame(maxWidth: 360)
            if online == nil {
                CouplionButton(title: "New game", variant: .secondary, systemImage: "arrow.counterclockwise") {
                    game.reset()
                }
                .frame(maxWidth: 360)
            } else if let msg = online?.errorMessage {
                Text(msg).appText(.bodySm, color: AppColor.primaryContainer).multilineTextAlignment(.center)
            }
            Spacer()
        }
        .onAppear { sync() }
        .onChange(of: online?.syncKey) { _, _ in sync() }
        .padding(.horizontal, AppSpacing.margin).padding(.top, AppSpacing.lg)
        .background(AmbientBackground())
        .navigationTitle("Tic-Tac-Toe")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func cell(_ i: Int) -> some View {
        let mark = game.board[i]
        let row = i / 3 + 1, col = i % 3 + 1
        return Button {
            play(i)
        } label: {
            Text(mark?.rawValue ?? "")
                .appText(.displayLg, color: mark == .x ? AppColor.deepBurgundy : AppColor.secondary)
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(winLine.contains(i) ? AppColor.secondaryFixed : AppColor.surfaceLowest,
                            in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous).stroke(AppColor.ghostBorder))
        }
        .buttonStyle(.plain)
        .disabled(mark != nil || game.isOver || !canAct)
        .accessibilityLabel(mark.map { L("Row %lld, column %lld, %@", row, col, $0.rawValue) } ?? L("Row %lld, column %lld, empty", row, col))
    }
}

#Preview { NavigationStack { TicTacToeView() } }
