import SwiftUI

struct SplashView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(spacing: AppSpacing.lg) {
                CouplionMark(size: 96)
                    .scaleEffect(appeared || reduceMotion ? 1 : 0.92)
                VStack(spacing: AppSpacing.sm) {
                    Text("Couplion").appText(.displayLg, color: AppColor.deepBurgundy)
                    Text("A Private World for Two")
                        .appText(.bodyLg, color: AppColor.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                }
                .accessibilityElement(children: .combine)
            }
            .padding(AppSpacing.margin)
            .opacity(appeared || reduceMotion ? 1 : 0)
            if let error = session.bootstrapError {
                VStack {
                    Spacer()
                    StateMessageView(systemImage: "wifi.exclamationmark", title: "Couldn’t open your space", message: LocalizedStringKey(error), actionTitle: "Try again") {
                        Task { await session.bootstrap() }
                    }
                }
            }
        }
        .task {
            if !reduceMotion { withAnimation(.easeOut(duration: 0.5)) { appeared = true } }
            try? await Task.sleep(for: .seconds(1.0))
            guard !Task.isCancelled else { return }
            await session.bootstrap()
        }
    }
}

#Preview { SplashView().environment(SessionStore()) }
