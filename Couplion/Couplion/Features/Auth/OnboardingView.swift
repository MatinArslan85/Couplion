import SwiftUI

struct OnboardingView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    private struct Slide: Identifiable {
        let id: Int
        let icon: String
        let title: String
        let body: String
    }

    private var slides: [Slide] { [
        Slide(id: 0, icon: "heart.circle", title: L("Your own little world."), body: L("A private space where your relationship lives and grows.")),
        Slide(id: 1, icon: "sparkles", title: L("Closer, every day."), body: L("Share moments, play together, and discover something new about each other.")),
        Slide(id: 2, icon: "lock.heart", title: L("Just the two of you."), body: L("Everything that matters to your relationship, in one place."))
    ] }

    private var isLast: Bool { page == slides.count - 1 }

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(spacing: 0) {
                HStack {
                    CouplionWordmark()
                    Spacer()
                    if !isLast {
                        Button("Skip") { session.go(.signUp) }
                            .appText(.labelLg, color: AppColor.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
                .padding(.horizontal, AppSpacing.margin)

                TabView(selection: $page) {
                    ForEach(slides) { slide in
                        ScrollView {
                            VStack(spacing: AppSpacing.lg) {
                                ZStack {
                                    Circle().fill(AppColor.softBlush).frame(width: 180, height: 180)
                                    Image(systemName: slide.icon)
                                        .font(.system(size: 72, weight: .light))
                                        .foregroundStyle(AppColor.deepBurgundy)
                                }
                                .accessibilityHidden(true)
                                .padding(.top, AppSpacing.xl)
                                Text(slide.title).appText(.headlineLg, color: AppColor.deepBurgundy)
                                    .multilineTextAlignment(.center)
                                Text(slide.body).appText(.bodyLg, color: AppColor.onSurfaceVariant)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(.horizontal, AppSpacing.margin)
                            .frame(maxWidth: .infinity)
                        }
                        .tag(slide.id)
                        .accessibilityElement(children: .contain)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                VStack(spacing: AppSpacing.lg) {
                    HStack(spacing: AppSpacing.sm) {
                        ForEach(slides) { slide in
                            Capsule()
                                .fill(slide.id == page ? AppColor.deepBurgundy : AppColor.outlineVariant)
                                .frame(width: slide.id == page ? 24 : 8, height: 8)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Page \(page + 1) of \(slides.count)")

                    CouplionButton(title: isLast ? "Get Started" : "Continue", trailingSystemImage: "arrow.right") {
                        if isLast {
                            session.go(.signUp)
                        } else if reduceMotion {
                            page += 1
                        } else {
                            withAnimation(.easeInOut(duration: 0.3)) { page += 1 }
                        }
                    }
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.bottom, AppSpacing.md)
            }
        }
    }
}

#Preview { OnboardingView().environment(SessionStore()) }
