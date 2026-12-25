import SwiftUI

/// Truth or Dare (Doğruluq / Cəsarət): played together on one device or on a call.
/// Each device draws its own cards; nothing is stored, tracked or sent. Premium gating is client-side (content ships in the app).
struct TruthOrDareView: View {
    @Environment(CoupleEntitlement.self) private var entitlement
    @AppStorage("tod.spicy18OptIn") private var spicyOptIn = false
    @State private var selected: TODCategory?
    @State private var upsellFor: TODCategory?
    @State private var showAdultSheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Play on one device or while on a call. Each of you draws your own cards. Nothing is saved or sent anywhere.")
                    .appText(.bodyMd, color: AppColor.onSurfaceVariant)
                ForEach(TODCategory.allCases) { category in
                    categoryRow(category)
                }
                if spicyOptIn {
                    CouplionCard(background: AppColor.surfaceLow, padding: AppSpacing.md) {
                        VStack(alignment: .leading, spacing: AppSpacing.sm) {
                            Text("Spicy 18+ is on").appText(.labelLg)
                            Text("You confirmed this category is for adults who both want to play. You can turn it off any time.")
                                .appText(.bodySm, color: AppColor.onSurfaceVariant)
                            CouplionButton(title: "Turn off Spicy 18+", variant: .secondary, height: 44) { spicyOptIn = false }
                        }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Truth or Dare")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $selected) { TruthOrDarePlayView(category: $0) }
        .sheet(item: $upsellFor) { TODPremiumSheet(category: $0) }
        .sheet(isPresented: $showAdultSheet) {
            TODAdultSheet {
                spicyOptIn = true
                showAdultSheet = false
                selected = .spicy
            } onCancel: { showAdultSheet = false }
        }
    }

    private func categoryRow(_ category: TODCategory) -> some View {
        let locked = category.isPremium && !entitlement.isPremium
        return Button {
            if locked { upsellFor = category }
            else if category.requiresAdultOptIn && !spicyOptIn { showAdultSheet = true }
            else { selected = category }
        } label: {
            CouplionCard(padding: AppSpacing.md) {
                HStack(spacing: AppSpacing.md) {
                    Image(systemName: category.systemImage).font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                        .frame(width: 44, height: 44)
                        .background(AppColor.softBlush, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(category.title).appText(.labelLg)
                        Text(category.blurb).appText(.bodySm, color: AppColor.onSurfaceVariant)
                        Text(category.isPremium ? L("Premium") : L("Free")).appText(.labelMd, color: AppColor.warmGray)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: locked ? "lock.fill" : "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(locked ? L("Requires Premium. Opens details") : L("Opens %@", category.title))
    }
}

// MARK: - Play

struct TruthOrDarePlayView: View {
    let category: TODCategory
    @Environment(SessionStore.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var remoteOnly = false
    @State private var truthDeck = TODDeck(pool: [], rng: SystemRandomNumberGenerator())
    @State private var dareDeck = TODDeck(pool: [], rng: SystemRandomNumberGenerator())
    @State private var current: TODPrompt?
    @State private var myTurn = true
    @State private var flip: Double = 0

    private var partner: String { session.partnerName ?? L("Your partner") }
    private var turnName: String { myTurn ? L("You") : partner }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.md) {
                Button { myTurn.toggle() } label: {
                    HStack(spacing: AppSpacing.sm) {
                        Image(systemName: "arrow.left.arrow.right").accessibilityHidden(true)
                        Text(myTurn ? L("Your turn") : L("%@'s turn", partner)).appText(.labelLg)
                    }
                    .padding(.horizontal, AppSpacing.md).frame(minHeight: 44)
                    .background(AppColor.softBlush, in: Capsule())
                }
                .buttonStyle(PressableScaleStyle())
                .accessibilityLabel(L("Turn: %@", turnName))
                .accessibilityHint("Double tap to switch turns")

                card

                if current == nil {
                    HStack(spacing: AppSpacing.sm) {
                        CouplionButton(title: "Truth", variant: .primary) { draw(.truth) }
                        CouplionButton(title: "Dare", variant: .primary) { draw(.dare) }
                    }
                    CouplionButton(title: "Random", variant: .secondary, systemImage: "shuffle") { draw(nil) }
                } else {
                    HStack(spacing: AppSpacing.sm) {
                        CouplionButton(title: "Skip", variant: .secondary) { draw(current?.kind) }
                            .accessibilityHint("Draws another card. No penalty")
                        CouplionButton(title: "Next", variant: .primary, trailingSystemImage: "arrow.right") { next() }
                            .accessibilityHint("Passes the turn")
                    }
                }

                Toggle(isOn: $remoteOnly) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Long-distance friendly").appText(.labelLg)
                        Text("Only dares you can do on a video call.").appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }
                }
                .tint(AppColor.primaryContainer)
                .frame(minHeight: 44)

                Text("You can skip any card, any time. No points, no streaks.")
                    .appText(.bodySm, color: AppColor.onSurfaceVariant).multilineTextAlignment(.center)
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { rebuildDecks() }
        .onChange(of: remoteOnly) { _, _ in
            rebuildDecks()
            if current?.kind == .dare { current = nil }
        }
    }

    private var card: some View {
        CouplionCard(background: AppColor.surfaceLowest, padding: AppSpacing.lg, elevated: true) {
            VStack(spacing: AppSpacing.md) {
                if let p = current {
                    Text(p.kind == .truth ? L("TRUTH") : L("DARE")).appText(.labelMd, color: AppColor.secondary)
                    Text(verbatim: p.text).appText(.headlineSm).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    Text(L("%@, it's you.", turnName)).appText(.bodySm, color: AppColor.onSurfaceVariant)
                } else {
                    Image(systemName: category.systemImage).font(.system(size: 32)).foregroundStyle(AppColor.mutedRose).accessibilityHidden(true)
                    Text(L("%@: truth or dare?", turnName)).appText(.headlineSm).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 180)
        }
        .rotation3DEffect(.degrees(flip), axis: (x: 0, y: 1, z: 0))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(current.map { L("%@: %@. %@", $0.kind == .truth ? L("Truth") : L("Dare"), $0.text, turnName) } ?? L("%@: choose truth or dare", turnName))
    }

    private func rebuildDecks() {
        truthDeck = TODDeck(pool: TODCatalog.pool(category, kind: .truth, remoteOnly: false), rng: SystemRandomNumberGenerator())
        dareDeck = TODDeck(pool: TODCatalog.pool(category, kind: .dare, remoteOnly: remoteOnly), rng: SystemRandomNumberGenerator())
    }

    private func draw(_ kind: TODKind?) {
        let k = kind ?? (Bool.random() ? .truth : .dare)
        let prompt = k == .truth ? truthDeck.draw() : dareDeck.draw()
        guard let prompt else { return }
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.25)) { current = prompt }
        } else {
            withAnimation(.easeIn(duration: 0.18)) { flip = 90 }
            Task {
                try? await Task.sleep(for: .milliseconds(180))
                current = prompt
                flip = -90
                withAnimation(.easeOut(duration: 0.2)) { flip = 0 }
            }
        }
    }

    private func next() {
        myTurn.toggle()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { current = nil }
    }
}

// MARK: - Sheets

private struct TODPremiumSheet: View {
    let category: TODCategory
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Image(systemName: "lock.fill").font(.system(size: 28)).foregroundStyle(AppColor.primaryContainer).accessibilityHidden(true)
            Text(L("%@ is part of Premium", category.title)).appText(.headlineMd).accessibilityAddTraits(.isHeader)
            Text("One Premium plan unlocks it for both of you. Subscriptions are not available yet; we will let you know when they are. Sweet & Simple stays free.")
                .appText(.bodyMd, color: AppColor.onSurfaceVariant)
            Spacer(minLength: 0)
            CouplionButton(title: "Not now", variant: .secondary) { dismiss() }
        }
        .padding(AppSpacing.margin).padding(.top, AppSpacing.md)
        .background(AppColor.surface)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

private struct TODAdultSheet: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Image(systemName: "flame").font(.system(size: 28)).foregroundStyle(AppColor.primaryContainer).accessibilityHidden(true)
            Text("Spicy 18+").appText(.headlineMd).accessibilityAddTraits(.isHeader)
            Text("This category is for adults who both want to play. You can skip any card, any time.")
                .appText(.bodyMd, color: AppColor.onSurfaceVariant)
            Text("Cards are suggestive and intimate, never explicit. You can turn this off again from the category list.")
                .appText(.bodySm, color: AppColor.onSurfaceVariant)
            Spacer(minLength: 0)
            CouplionButton(title: "We are both adults and want to play", variant: .primary, height: 52, action: onConfirm)
            CouplionButton(title: "Not now", variant: .secondary, action: onCancel)
        }
        .padding(AppSpacing.margin).padding(.top, AppSpacing.md)
        .background(AppColor.surface)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

#Preview {
    NavigationStack { TruthOrDareView() }.environment(CoupleEntitlement()).environment(SessionStore())
}
