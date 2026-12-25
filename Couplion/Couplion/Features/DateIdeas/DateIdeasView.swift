import SwiftUI

/// Swipe-style date ideas. Passes are private: the partner's vote is only ever surfaced as a match
/// (both voted, both liked).
struct DateIdeasView: View {
    @Environment(DateIdeasStore.self) private var store
    @Environment(BucketListStore.self) private var bucket
    @Environment(SessionStore.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var budget: DateBudget?
    @State private var mood: DateMood?
    @State private var showMatches = false
    @State private var drag: CGSize = .zero

    private var deck: [DateIdea] { store.deck(budget: budget, mood: mood) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Picker("View", selection: $showMatches) {
                    Text("Discover").tag(false)
                    Text("Matches (\(store.matches.count))").tag(true)
                }
                .pickerStyle(.segmented)

                if let message = store.errorMessage {
                    CouplionCard(background: AppColor.softBlush, padding: AppSpacing.md) {
                        HStack(spacing: AppSpacing.sm) {
                            Image(systemName: "exclamationmark.triangle").foregroundStyle(AppColor.primaryContainer).accessibilityHidden(true)
                            Text(message).appText(.bodySm).frame(maxWidth: .infinity, alignment: .leading)
                            Button("Retry") { Task { await store.load(session: session) } }.appText(.labelMd).frame(minHeight: 44)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }

                if showMatches { matches } else { discover }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Date ideas")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: session.coupleID) { await store.load(session: session) }
        .refreshable { await store.load(session: session) }
    }

    // MARK: Discover

    private var discover: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            filters
            if let idea = deck.first {
                card(idea)
                HStack(spacing: AppSpacing.md) {
                    CouplionButton(title: "Pass", variant: .secondary, systemImage: "xmark") { decide(idea, like: false) }
                        .accessibilityHint("Skips this idea. Your partner never sees your passes.")
                    CouplionButton(title: "Like", systemImage: "heart.fill") { decide(idea, like: true) }
                        .accessibilityHint("You will only see it as a match if your partner likes it too.")
                }
                Text("Your partner's votes stay private unless you both like the same idea.")
                    .appText(.bodySm, color: AppColor.onSurfaceVariant)
            } else {
                StateMessageView(
                    systemImage: "sparkles",
                    title: store.myVotes.isEmpty ? "No ideas for these filters" : "You are all caught up",
                    message: "Try different filters, or start over to see ideas again.",
                    actionTitle: "Start over") { store.resetMyVotes(); budget = nil; mood = nil }
            }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            chipRow(L("Budget"), any: L("Any budget"), all: DateBudget.allCases, selection: $budget) { $0.displayName }
            chipRow(L("Mood"), any: L("Any mood"), all: DateMood.allCases, selection: $mood) { $0.displayName }
        }
    }

    private func chipRow<T: Identifiable & Equatable>(_ label: String, any: String, all: [T], selection: Binding<T?>, title: @escaping (T) -> String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                chip(any, selected: selection.wrappedValue == nil) { selection.wrappedValue = nil }
                ForEach(all) { v in
                    chip(title(v), selected: selection.wrappedValue == v) { selection.wrappedValue = v }
                }
            }
        }
        .accessibilityLabel(label)
    }

    private func chip(_ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).appText(.labelMd, color: selected ? .white : AppColor.primaryContainer)
                .padding(.horizontal, 14).frame(minHeight: 44)
                .background(selected ? AppColor.primaryContainer : AppColor.softBlush, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func card(_ idea: DateIdea) -> some View {
        CouplionCard(elevated: true) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Image(systemName: idea.icon).font(.system(size: 40)).foregroundStyle(AppColor.primaryContainer)
                    .frame(maxWidth: .infinity, minHeight: 90)
                    .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    .accessibilityHidden(true)
                Text(idea.title).appText(.headlineMd)
                Text(idea.detail).appText(.bodyMd, color: AppColor.onSurfaceVariant)
                Text(verbatim: "\(idea.budget.displayName) · \(idea.mood.displayName)").appText(.labelMd, color: AppColor.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .offset(x: drag.width)
        .rotationEffect(.degrees(reduceMotion ? 0 : Double(drag.width) / 20))
        .gesture(
            DragGesture()
                .onChanged { drag = reduceMotion ? .zero : $0.translation }
                .onEnded { value in
                    let dx = value.translation.width
                    drag = .zero
                    if dx > 110 { decide(idea, like: true) } else if dx < -110 { decide(idea, like: false) }
                }
        )
        .animation(reduceMotion ? nil : .spring(duration: 0.3), value: drag)
        .accessibilityAction(named: "Like") { decide(idea, like: true) }
        .accessibilityAction(named: "Pass") { decide(idea, like: false) }
    }

    private func decide(_ idea: DateIdea, like: Bool) {
        store.vote(idea, like: like)
    }

    // MARK: Matches

    @ViewBuilder private var matches: some View {
        if store.matches.isEmpty {
            StateMessageView(systemImage: "heart", title: "No matches yet",
                             message: "When you both like the same idea, it shows up here.")
        } else {
            ForEach(store.matches) { idea in
                CouplionCard(padding: AppSpacing.md) {
                    HStack(spacing: AppSpacing.md) {
                        Image(systemName: idea.icon).font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                            .frame(width: 44, height: 44)
                            .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(idea.title).appText(.labelLg)
                            Text(store.isDone(idea) ? L("You both liked this · Done") : L("You both liked this"))
                                .appText(.bodySm, color: AppColor.onSurfaceVariant)
                        }
                        Spacer(minLength: 8)
                        Button { store.setFavorite(idea, !store.isFavorite(idea)) } label: {
                            Image(systemName: store.isFavorite(idea) ? "heart.fill" : "heart")
                                .foregroundStyle(AppColor.primaryContainer).frame(width: 44, height: 44)
                        }
                        .accessibilityLabel(store.isFavorite(idea) ? L("Remove %@ from favorites", idea.title) : L("Favorite %@", idea.title))
                        if bucket.contains(title: idea.title) {
                            Label("Saved", systemImage: "checkmark").appText(.labelMd, color: AppColor.mutedSage)
                        } else {
                            Button { bucket.add(title: idea.title, note: idea.detail); store.setSaved(idea, true) } label: {
                                Image(systemName: "list.star").frame(width: 44, height: 44)
                            }
                            .accessibilityLabel(L("Save %@ to bucket list", idea.title))
                        }
                    }
                }
                .contextMenu {
                    Button(store.isDone(idea) ? L("Mark as not done") : L("Mark as done"),
                           systemImage: store.isDone(idea) ? "arrow.uturn.backward" : "checkmark.circle") {
                        store.setDone(idea, !store.isDone(idea))
                    }
                }
                .accessibilityAction(named: store.isDone(idea) ? L("Mark as not done") : L("Mark as done")) {
                    store.setDone(idea, !store.isDone(idea))
                }
            }
        }
    }
}

#Preview {
    NavigationStack { DateIdeasView() }
        .environment(DateIdeasStore())
        .environment(BucketListStore())
        .environment(SessionStore())
}
