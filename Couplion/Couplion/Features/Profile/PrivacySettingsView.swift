import SwiftUI

struct PrivacySettingsView: View {
    @Environment(PrivacySettings.self) private var settings
    @Environment(SessionStore.self) private var session
    @State private var exportURL: URL?
    @State private var exportError: String?
    @State private var isExporting = false

    var body: some View {
        @Bindable var settings = settings
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                if let message = settings.errorMessage {
                    Text(message).appText(.bodySm, color: AppColor.error).accessibilityLabel("Error: \(message)")
                }
                CouplionCard(padding: AppSpacing.md) {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Toggle("Show when I'm online", isOn: $settings.showOnlinePresence)
                            .appText(.labelLg).frame(minHeight: 44)
                        Text("Off by default. Your partner sees you as online only if you both turn this on.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }
                }
                CouplionCard(padding: AppSpacing.md) {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Toggle("Read receipts", isOn: $settings.sendReadReceipts)
                            .appText(.labelLg).frame(minHeight: 44)
                        Text("Off by default. \"Read\" appears under messages only if you both turn this on.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }
                }
                CouplionCard(padding: AppSpacing.md) {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Toggle("Share my mood", isOn: $settings.shareMood)
                            .appText(.labelLg).frame(minHeight: 44)
                        Text("Off by default. Your daily mood stays private unless you both turn this on.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }
                }
                CouplionCard(padding: AppSpacing.md) {
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text("Your data").appText(.labelLg)
                        Text("Download a copy of what you wrote in Couplion as a JSON file. It doesn't include your partner's content.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                        if let exportError { Text(exportError).appText(.bodySm, color: AppColor.error) }
                        if let exportURL {
                            ShareLink(item: exportURL) { Label("Share or save my data", systemImage: "square.and.arrow.up") }
                                .frame(minHeight: 44)
                        } else {
                            CouplionButton(title: "Prepare my data", variant: .secondary, systemImage: "arrow.down.doc") {
                                guard !isExporting else { return }
                                isExporting = true; exportError = nil
                                Task {
                                    defer { isExporting = false }
                                    do { exportURL = try await session.dataExport.exportFile() }
                                    catch let e as AppError { exportError = e.message }
                                    catch { exportError = AppError.generic.message }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
        }
        .background(AmbientBackground())
        .navigationTitle("Privacy & security")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: session.coupleID) { await settings.load(session: session) }
        .refreshable { await settings.load(session: session) }
    }
}

#Preview { NavigationStack { PrivacySettingsView() }.environment(PrivacySettings()).environment(SessionStore()) }
