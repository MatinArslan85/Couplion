import SwiftUI

/// Choose which pack feeds the Daily Question. All packs are available (no gating yet).
struct QuestionPacksView: View {
    @Environment(QuestionPackStore.self) private var store
    @Environment(CoupleEntitlement.self) private var entitlement
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Pick the kind of questions you’d like to answer together. A new choice applies from the next daily question; today’s question keeps its pack.")
                    .appText(.bodyMd, color: AppColor.onSurfaceVariant)
                if let message = store.errorMessage {
                    Text(message).appText(.bodySm, color: AppColor.error).accessibilityLabel("Error: \(message)")
                }
                ForEach(QuestionPack.all) { pack in
                    let active = pack.id == store.activePackID
                    let locked = store.isLocked(pack, entitlement: entitlement)
                    Button { if !locked { Task { await store.select(pack.id) } } } label: {
                        CouplionCard(background: active ? AppColor.softBlush : AppColor.surfaceLowest, padding: AppSpacing.md) {
                            HStack(spacing: AppSpacing.md) {
                                Image(systemName: pack.systemImage).font(.system(size: 22)).foregroundStyle(AppColor.primaryContainer)
                                    .frame(width: 44, height: 44)
                                    .background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(pack.title).appText(.labelLg)
                                    Text(pack.blurb).appText(.bodySm, color: AppColor.onSurfaceVariant)
                                    Text(locked ? L("Premium") : L("%lld questions", pack.questions.count)).appText(.labelMd, color: AppColor.warmGray)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: locked ? "lock.fill" : (active ? "checkmark.circle.fill" : "circle"))
                                    .foregroundStyle(active ? AppColor.primaryContainer : AppColor.warmGray).accessibilityHidden(true)
                            }
                        }
                    }
                    .buttonStyle(PressableScaleStyle())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityHint(locked ? L("Requires Premium") : (active ? L("Current pack") : L("Use this pack")))
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Question packs")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: session.coupleID) { await store.load(session: session) }
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.frame(minHeight: 44) } }
    }
}

#Preview { NavigationStack { QuestionPacksView() }.environment(QuestionPackStore()).environment(CoupleEntitlement()).environment(SessionStore()) }
