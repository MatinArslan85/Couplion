import SwiftUI

struct PairingConfirmationView: View {
    @Environment(SessionStore.self) private var session
    @State private var confirmDecline = false
    @State private var isWorking = false
    @State private var errorMessage: String?

    /// Accept/decline mode when an invitation is being reviewed; otherwise the partner already joined.
    private var pending: PendingAcceptance? { session.pendingAcceptance }

    private var userName: String { session.displayName.isEmpty ? L("You") : session.displayName }
    private var partnerName: String { pending?.inviterName ?? session.partnerName ?? L("Your partner") }

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    Text(pending == nil ? L("You’re connected") : L("Connection request")).appText(.labelMd, color: AppColor.secondary)
                    HStack(spacing: AppSpacing.md) {
                        person(userName)
                        Image(systemName: "heart.fill").foregroundStyle(AppColor.mutedRose).accessibilityHidden(true)
                        person(partnerName)
                    }
                    VStack(spacing: AppSpacing.sm) {
                        Text(pending == nil ? L("You & %@", partnerName) : L("Connect with %@?", partnerName)).appText(.headlineLg).multilineTextAlignment(.center)
                        Text("Accepting links your two accounts in one private space. A space has exactly two members, and either of you can leave at any time.")
                            .appText(.bodyMd, color: AppColor.onSurfaceVariant).multilineTextAlignment(.center)
                    }
                    CouplionCard {
                        VStack(alignment: .leading, spacing: AppSpacing.md) {
                            row("lock.fill", L("Private Sanctuary"), L("Only the two of you can see what you share."))
                            row("sparkles", L("First ritual ready"), L("Your daily question unlocks today."))
                        }
                    }
                    if let errorMessage {
                        Text(errorMessage).appText(.bodyMd, color: AppColor.error)
                            .padding(AppSpacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppColor.errorContainer, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    }
                    VStack(spacing: AppSpacing.sm) {
                        if let pending {
                            CouplionButton(title: "Accept & Enter Your World", trailingSystemImage: "arrow.right", isLoading: isWorking) {
                                Task {
                                    isWorking = true; errorMessage = nil
                                    defer { isWorking = false }
                                    do { try await session.accept(pending) }
                                    catch let e as AppError { errorMessage = e.message }
                                    catch { errorMessage = AppError.generic.message }
                                }
                            }
                            .disabled(isWorking)
                            CouplionButton(title: "Decline", variant: .ghost) { confirmDecline = true }.disabled(isWorking)
                        } else {
                            CouplionButton(title: "Enter Your World", trailingSystemImage: "arrow.right") { session.go(.main) }
                        }
                    }
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.vertical, AppSpacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .confirmationDialog("Decline this invitation?", isPresented: $confirmDecline, titleVisibility: .visible) {
            Button("Decline", role: .destructive) {
                // Declining makes no server call; the invitation simply stays unused.
                session.declinePending()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You won’t be connected. You can pair later from Home.")
        }
    }

    private func person(_ name: String) -> some View {
        VStack(spacing: 6) {
            AvatarView(initials: String(name.prefix(1)).uppercased(), size: 80)
            Text(name).appText(.labelLg)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }

    private func row(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            Image(systemName: icon).foregroundStyle(AppColor.deepBurgundy).frame(width: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).appText(.labelLg)
                Text(detail).appText(.bodySm, color: AppColor.onSurfaceVariant)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    PairingConfirmationView().environment({ let s = SessionStore(); s.displayName = "Elena"; s.partnerName = "Liam"; return s }())
}
