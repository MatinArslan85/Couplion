import SwiftUI

/// Chooser between the two nardy variants.
struct NardChooserView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                option("Qısa nərd", "Short nardy: checkers can be hit and enter from the bar.", "die.face.5") { GameModeView(type: .shortNardy) }
                option("Uzun nərd", "Long nardy: no hitting, 15 checkers start on one point.", "die.face.6") { GameModeView(type: .longNardy) }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Nərd")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func option<D: View>(_ title: LocalizedStringKey, _ blurb: LocalizedStringKey, _ icon: String, @ViewBuilder destination: @escaping () -> D) -> some View {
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
}
