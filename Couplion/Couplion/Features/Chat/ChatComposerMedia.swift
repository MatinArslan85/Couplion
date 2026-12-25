import SwiftUI

/// Replaces the text field while a voice note is being recorded: cancel, pulsing dot, timer, live level bars, send.
struct RecordingBar: View {
    let recorder: VoiceRecorder
    let onCancel: () -> Void
    let onSend: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            Button(action: onCancel) {
                Image(systemName: "trash").font(.system(size: 17, weight: .medium)).foregroundStyle(AppColor.error)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Cancel recording")

            HStack(spacing: AppSpacing.sm) {
                Circle().fill(AppColor.error).frame(width: 10, height: 10)
                    .opacity(reduceMotion ? 1 : (pulse ? 0.3 : 1))
                    .accessibilityHidden(true)
                Text(MediaFormat.duration(recorder.elapsed))
                    .appText(.labelLg, color: AppColor.charcoal).monospacedDigit()
                levelBars
                    .frame(maxWidth: .infinity)
                    .frame(height: 28)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppColor.inputBorder))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Recording voice message, %@", MediaFormat.spokenDuration(recorder.elapsed)))

            Button(action: onSend) {
                Image(systemName: "arrow.up").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(AppColor.primaryContainer, in: Circle())
            }
            .accessibilityLabel("Stop and send voice message")
        }
        .onAppear { if !reduceMotion { withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true } } }
    }

    private var levelBars: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(Array(recorder.levels.enumerated()), id: \.offset) { _, level in
                Capsule().fill(AppColor.mutedRose)
                    .frame(width: 3, height: 4 + CGFloat(level) * 22)
            }
            Spacer(minLength: 0)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: recorder.levels)
    }
}

/// Shown when the microphone permission has been refused.
struct MicrophoneDeniedBanner: View {
    @Environment(\.openURL) private var openURL
    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            Image(systemName: "mic.slash").foregroundStyle(AppColor.error).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Microphone access is off. Turn it on in Settings to send voice messages.")
                    .appText(.labelMd, color: AppColor.onSurface)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .appText(.labelLg, color: AppColor.primaryContainer)
                .frame(minHeight: 44, alignment: .leading)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

#Preview("Recording bar") {
    RecordingBar(recorder: VoiceRecorder(), onCancel: {}, onSend: {}).padding()
}
