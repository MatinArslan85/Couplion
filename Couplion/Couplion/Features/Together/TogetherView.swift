import SwiftUI

/// PD-01 decided: Tic-Tac-Toe and Nərd (short and long nardy, via a chooser) are playable (local pass-and-play); other cards are honest 'coming soon' placeholders (Domino deferred).
struct TogetherView: View {
    private struct Placeholder: Identifiable { let id = UUID(); let icon: String; let title: LocalizedStringKey; let blurb: LocalizedStringKey }
    private let available: [Placeholder] = [
        .init(icon: "dice", title: "Domino", blurb: "Classic tiles, played together."),
        .init(icon: "questionmark.bubble", title: "Question games", blurb: "Light, get-to-know-you prompts for two."),
        .init(icon: "square.grid.2x2", title: "Quick puzzles", blurb: "Short games to play side by side.")
    ]
    @Environment(SessionStore.self) private var session
    @State private var games = OpenGamesStore()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    section("Plan together") {
                        planLink("Bucket list", "Things to do, together.", "list.star") { BucketListView() }
                        planLink("Date ideas", "Swipe and find what you both like.", "heart.circle") { DateIdeasView() }
                        planLink("Calendar", "Dates, trips and anniversaries.", "calendar") { SharedCalendarView() }
                        planLink("Long distance", "Two clocks and a shared plan.", "clock") { LongDistanceView() }
                        planLink("Savings Journey", "Save towards something, together.", "map") { SavingsGoalsView() }
                        planLink("Date Budget", "A monthly amount for fun and dates.", "road.lanes") { DateBudgetView() }
                        planLink("Wishlist", "Things you want, mine, theirs and ours.", "gift") { WishlistView() }
                    }
                    section("Closer") {
                        planLink("Love notes", "Write something for later, or for now.", "envelope") { LoveNotesView() }
                        planLink("Time capsule", "Add memories now, open them together.", "shippingbox") { TimeCapsuleListView() }
                    }
                    section("Available games") {
                        NavigationLink {
                            GameModeView(type: .ticTacToe)
                        } label: {
                            CouplionCard(padding: AppSpacing.md) {
                                HStack(spacing: AppSpacing.md) {
                                    Image(systemName: "number").font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                                        .frame(width: 44, height: 44)
                                        .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Tic-Tac-Toe").appText(.labelLg)
                                        Text("A quick classic for two.").appText(.bodySm, color: AppColor.onSurfaceVariant)
                                    }
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Opens the game")
                        planLink("Nərd", "Short or long nardy for two", "die.face.5") { NardChooserView() }
                        planLink("Truth or Dare", "Doğruluq / Cəsarət, on one device or a call.", "bubble.left.and.bubble.right") { TruthOrDareView() }
                        ForEach(available) { g in
                            CouplionCard(padding: AppSpacing.md) {
                                HStack(spacing: AppSpacing.md) {
                                    Image(systemName: g.icon).font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                                        .frame(width: 44, height: 44)
                                        .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(g.title).appText(.labelLg)
                                        Text(g.blurb).appText(.bodySm, color: AppColor.onSurfaceVariant)
                                    }
                                    Spacer(minLength: 8)
                                    Text("Coming soon").appText(.labelSm, color: AppColor.secondary)
                                        .padding(.horizontal, 8).padding(.vertical, 4)
                                        .background(AppColor.softBlush, in: Capsule())
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityHint("Not available yet")
                        }
                    }
                    section("Active games") {
                        if games.active.isEmpty {
                            emptyCard("No active games", "Games you start together will appear here.")
                        }
                        ForEach(games.active) { gameRow($0) }
                    }
                    section("Invitations") {
                        if games.invitations.isEmpty {
                            emptyCard("No invitations", "When your partner invites you to play, it will show up here.")
                        }
                        ForEach(games.invitations) { gameRow($0) }
                    }
                }
                .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
            }
            .background(AmbientBackground())
            .navigationTitle("Together")
            .task(id: session.coupleID) { await games.load(session: session) }
            .onAppear { Task { await games.load(session: session) } }
            .refreshable { await games.load(session: session) }
        }
    }

    private func gameRow(_ g: ServerGame) -> some View {
        let title = g.type?.title ?? L("Game")
        let me = games.myID
        let detail: String = {
            if g.status == "waiting" { return g.player2Id == me ? L("%@ invited you", session.partnerName ?? L("Your partner")) : L("Waiting for %@ to join", session.partnerName ?? L("your partner")) }
            return g.turnUserId == me ? L("Your turn") : L("%@'s turn", session.partnerName ?? L("Your partner"))
        }()
        return planLink(LocalizedStringKey(title), LocalizedStringKey(detail), "gamecontroller") { OnlineGameHostView(type: g.type ?? .ticTacToe) }
    }

    private func planLink<D: View>(_ title: LocalizedStringKey, _ blurb: LocalizedStringKey, _ icon: String, @ViewBuilder destination: @escaping () -> D) -> some View {
        NavigationLink {
            destination()
        } label: {
            CouplionCard(padding: AppSpacing.md) {
                HStack(spacing: AppSpacing.md) {
                    Image(systemName: icon).font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                        .frame(width: 44, height: 44)
                        .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).appText(.labelLg)
                        Text(blurb).appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this screen")
    }

    private func section<C: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(title).appText(.headlineSm).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func emptyCard(_ title: LocalizedStringKey, _ message: LocalizedStringKey) -> some View {
        CouplionCard(background: AppColor.surfaceLow, padding: AppSpacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).appText(.labelLg)
                Text(message).appText(.bodySm, color: AppColor.onSurfaceVariant)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    TogetherView()
        .environment(BucketListStore())
        .environment(DateIdeasStore())
        .environment(CoupleEventStore())
        .environment(SessionStore())
        .environment(LoveNoteStore())
        .environment(TimeCapsuleStore())
        .environment(SavingsStore())
        .environment(BudgetStore())
        .environment(WishlistStore())
}
