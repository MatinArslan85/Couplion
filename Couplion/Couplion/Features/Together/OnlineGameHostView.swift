import SwiftUI

/// Entry for one game type: practice on this device, or play with the partner online.
struct GameModeView: View {
    let type: GameType
    @Environment(SessionStore.self) private var session

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                NavigationLink { OnlineGameHostView(type: type) } label: {
                    card(LocalizedStringKey(L("Play with %@", session.partnerName ?? L("your partner"))),
                         session.coupleID == nil ? "Pair up first to play together." : "Take turns on your own phones. Moves sync every few seconds.",
                         "person.2")
                }
                .buttonStyle(.plain)
                .disabled(session.coupleID == nil)
                NavigationLink { local } label: {
                    card("Practice on this device", "Pass the phone back and forth. Nothing is saved.", "iphone")
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle(type.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var local: some View {
        switch type {
        case .ticTacToe: TicTacToeView()
        case .shortNardy: NardView()
        case .longNardy: LongNardView()
        }
    }

    private func card(_ title: LocalizedStringKey, _ blurb: LocalizedStringKey, _ icon: String) -> some View {
        CouplionCard(padding: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: icon).font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                    .frame(width: 44, height: 44)
                    .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).appText(.labelLg).multilineTextAlignment(.leading)
                    Text(blurb).appText(.bodySm, color: AppColor.onSurfaceVariant).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Online game lifecycle for one game type: start, wait for the partner, join, play, resign. Polls while visible.
struct OnlineGameHostView: View {
    let type: GameType
    @Environment(SessionStore.self) private var session
    @State private var ctl: OnlineGameController
    @State private var confirmResign = false

    init(type: GameType) {
        self.type = type
        _ctl = State(initialValue: OnlineGameController(type: type))
    }

    private func start() async {
        switch type {
        case .ticTacToe: await ctl.create(initial: TicTacToeGame().state)
        case .shortNardy: await ctl.create(initial: NardGame().state)
        case .longNardy: await ctl.create(initial: LongNardGame().state)
        }
    }

    var body: some View {
        Group {
            if session.coupleID == nil {
                centered { StateMessageView(systemImage: "person.2", title: "Pair up first",
                                            message: "Online games need you and your partner to be paired.") }
            } else if !ctl.hasLoaded {
                if let msg = ctl.errorMessage {
                    centered { StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn't load the game", message: LocalizedStringKey(msg),
                                                actionTitle: "Try again", action: { Task { await ctl.refresh() } }) }
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).accessibilityLabel("Loading game")
                }
            } else if let g = ctl.game, g.status == "waiting" {
                centered { waiting(g) }
            } else if let g = ctl.game {
                gameScreen(g)
            } else {
                centered { idle }
            }
        }
        .background(AmbientBackground())
        .navigationTitle(type.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if ctl.game?.status == "active" {
                ToolbarItem(placement: .primaryAction) {
                    Button("Resign") { confirmResign = true }.frame(minHeight: 44)
                        .accessibilityHint("Ends the game and your partner wins")
                }
            }
        }
        .confirmationDialog("Resign this game?", isPresented: $confirmResign, titleVisibility: .visible) {
            Button("Resign", role: .destructive) { Task { await ctl.resign() } }
            Button("Keep playing", role: .cancel) {}
        } message: { Text(L("%@ will be the winner.", ctl.partnerName)) }
        // Polling lives in this task: it is cancelled automatically when the screen goes away.
        .task(id: session.coupleID) {
            ctl.bind(session: session)
            await ctl.refresh()
            await ctl.poll()
        }
        .refreshable { await ctl.refresh() }
    }

    private func centered<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        ScrollView {
            VStack(spacing: AppSpacing.md) {
                content()
                if let msg = ctl.errorMessage, ctl.hasLoaded {
                    Text(msg).appText(.bodySm, color: AppColor.primaryContainer).multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.lg)
            .frame(maxWidth: .infinity)
        }
    }

    private var idle: some View {
        VStack(spacing: AppSpacing.md) {
            StateMessageView(systemImage: "gamecontroller", title: "No game in progress",
                             message: LocalizedStringKey(L("Start a game and %@ will get an invitation to join.", ctl.partnerName)))
            CouplionButton(title: ctl.isBusy ? "Starting..." : "Start a game", systemImage: "play.fill") { Task { await start() } }
                .disabled(ctl.isBusy)
        }
    }

    @ViewBuilder private func waiting(_ g: ServerGame) -> some View {
        if ctl.isPlayer2 {
            VStack(spacing: AppSpacing.md) {
                StateMessageView(systemImage: "envelope.open", title: LocalizedStringKey(L("%@ invited you", ctl.partnerName)),
                                 message: LocalizedStringKey(L("Join to start playing %@.", type.title)))
                CouplionButton(title: ctl.isBusy ? "Joining..." : "Join game", systemImage: "checkmark") { Task { await ctl.join() } }
                    .disabled(ctl.isBusy)
            }
        } else {
            VStack(spacing: AppSpacing.md) {
                StateMessageView(systemImage: "hourglass", title: LocalizedStringKey(L("Waiting for %@", ctl.partnerName)),
                                 message: "They'll see an invitation in Together. This screen updates when they join.")
                CouplionButton(title: "Cancel invitation", variant: .secondary) { Task { await ctl.resign() } }
                    .disabled(ctl.isBusy)
            }
        }
    }

    @ViewBuilder private func gameScreen(_ g: ServerGame) -> some View {
        VStack(spacing: 0) {
            if ctl.isOffline {
                Label("Reconnecting...", systemImage: "wifi.slash").appText(.labelMd, color: AppColor.secondary)
                    .frame(maxWidth: .infinity, minHeight: 32).background(AppColor.softBlush)
            }
            switch type {
            case .ticTacToe: TicTacToeView(online: ctl)
            case .shortNardy: NardView(online: ctl)
            case .longNardy: LongNardView(online: ctl)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !g.isOpen {
                CouplionButton(title: ctl.isBusy ? "Starting..." : "Start a new game", systemImage: "arrow.counterclockwise") { Task { await start() } }
                    .disabled(ctl.isBusy)
                    .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.sm)
                    .background(.ultraThinMaterial)
            }
        }
    }
}
