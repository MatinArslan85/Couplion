import SwiftUI

struct PartnerInvitationView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = InviteViewModel()
    @State private var copied = false
    @State private var confirmRevoke = false

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    CouplionMark(size: 56)
                    VStack(spacing: AppSpacing.sm) {
                        Text("Every world is better together.").appText(.headlineLg).multilineTextAlignment(.center)
                        Text("Invite your special person to create your private space together. One invitation links exactly two accounts.")
                            .appText(.bodyMd, color: AppColor.onSurfaceVariant).multilineTextAlignment(.center)
                    }
                    Picker("Pairing method", selection: $model.tab) {
                        ForEach(InviteViewModel.Tab.allCases, id: \.self) { Text(verbatim: $0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if let msg = model.errorMessage, model.tab == .invite { errorBanner(msg) }

                    switch model.tab {
                    case .invite:
                        pairRow
                        inviteContent
                    case .haveCode:
                        haveCodeContent
                    }

                    Label("Private & direct. Only one partner can join this space.", systemImage: "lock.fill")
                        .appText(.bodySm, color: AppColor.onSurfaceVariant).multilineTextAlignment(.center)
                    CouplionButton(title: "Skip for now", variant: .ghost) { session.go(.main) }
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.vertical, AppSpacing.lg)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await session.refreshPairing() }
        }
        .confirmationDialog("Revoke this invitation?", isPresented: $confirmRevoke, titleVisibility: .visible) {
            Button("Revoke", role: .destructive) { Task { await model.revoke(session: session) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The code will stop working immediately.")
        }
        .onChange(of: scenePhase) { _, new in
            if new == .active { Task { await session.refreshPairing() } }
        }
        // Light poll while this screen is visible; cancelled automatically when it disappears.
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                if Task.isCancelled { break }
                await session.refreshPairing()
            }
        }
    }

    private func errorBanner(_ msg: String) -> some View {
        Text(msg)
            .appText(.bodyMd, color: AppColor.error)
            .padding(AppSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.errorContainer, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
            .accessibilityLabel("Error: \(msg)")
    }

    private var hasPendingOnServer: Bool {
        if case .pending(let id, _) = session.pairingStatus { return id != nil }
        return false
    }

    private var pairRow: some View {
        let waiting = model.created != nil || hasPendingOnServer
        return HStack(spacing: AppSpacing.md) {
            VStack(spacing: 6) {
                AvatarView(initials: String(session.displayName.prefix(1)).uppercased(), size: 64)
                Text("You").appText(.labelMd, color: AppColor.onSurfaceVariant)
            }
            Image(systemName: "heart.fill").foregroundStyle(AppColor.mutedRose).accessibilityHidden(true)
            VStack(spacing: 6) {
                ZStack {
                    Circle().strokeBorder(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    Image(systemName: "person.badge.plus").foregroundStyle(AppColor.warmGray)
                }
                .frame(width: 64, height: 64)
                Text(waiting ? L("Waiting…") : L("Partner")).appText(.labelMd, color: AppColor.onSurfaceVariant)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? L("You and your partner. Waiting for your partner to join.") : L("You and your partner. No active invitation."))
    }

    @ViewBuilder private var inviteContent: some View {
        if let inv = model.created {
            TimelineView(.periodic(from: .now, by: 15)) { ctx in
                if inv.expiresAt > ctx.date { codeCard(inv) } else { expiredContent }
            }
        } else if hasPendingOnServer {
            VStack(spacing: AppSpacing.md) {
                StateMessageView(systemImage: "hourglass", title: "Invitation pending",
                                 message: "For your privacy a code is shown only once, so it can't be displayed again. Create a new code to replace it.")
                CouplionButton(title: "Create new code", isLoading: model.isWorking) { Task { await model.createInvitation(session: session) } }
                    .disabled(model.isWorking)
                CouplionButton(title: "Revoke invitation", variant: .ghost) { confirmRevoke = true }.disabled(model.isWorking)
            }
        } else {
            VStack(spacing: AppSpacing.md) {
                StateMessageView(systemImage: "key", title: "Create an invite code",
                                 message: "We'll make a one-time code you can send to your partner. It expires in 48 hours.")
                CouplionButton(title: "Create invite code", systemImage: "plus", isLoading: model.isWorking) {
                    Task { await model.createInvitation(session: session) }
                }
                .disabled(model.isWorking)
            }
        }
    }

    private var expiredContent: some View {
        VStack(spacing: AppSpacing.md) {
            StateMessageView(systemImage: "clock.badge.xmark", title: "Invitation expired", message: "That code no longer works. Create a new one whenever you’re ready.")
            CouplionButton(title: "Create new invite code", isLoading: model.isWorking) { Task { await model.createInvitation(session: session) } }
                .disabled(model.isWorking)
        }
    }

    private func codeCard(_ inv: CreatedInvitation) -> some View {
        let shareText = L("Join me on Couplion. Invite code: %@", inv.token)
        return VStack(spacing: AppSpacing.md) {
            CouplionCard(elevated: true) {
                VStack(spacing: AppSpacing.sm) {
                    Label("Your private pairing code", systemImage: "key").appText(.labelMd, color: AppColor.secondary)
                    Text(inv.token)
                        .font(.system(.body, design: .monospaced).weight(.semibold))
                        .foregroundStyle(AppColor.deepBurgundy)
                        .multilineTextAlignment(.center)
                        .textSelection(.enabled)
                        .accessibilityLabel("Pairing code \(inv.token.map(String.init).joined(separator: " "))")
                    Label {
                        Text("Expires in \(Text(inv.expiresAt, style: .relative))")
                    } icon: { Image(systemName: "clock") }
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    Label("Pending: waiting for your partner to accept", systemImage: "hourglass")
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    Text("This code is shown once and works only once. Share it privately.")
                        .appText(.bodySm, color: AppColor.onSurfaceVariant).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            ShareLink(item: shareText, subject: Text("Join me on Couplion")) {
                Label("Share invite code", systemImage: "square.and.arrow.up")
                    .appText(.labelLg, color: .white)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(AppColor.primaryContainer, in: RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous))
                    .primaryGlow()
            }
            CouplionButton(title: copied ? "Code Copied" : "Copy Code", variant: .secondary, systemImage: copied ? "checkmark" : "doc.on.doc") {
                UIPasteboard.general.setItems([[UIPasteboard.typeAutomatic: inv.token]],
                                              options: [.expirationDate: Date().addingTimeInterval(120), .localOnly: true])
                copied = true
                Task { try? await Task.sleep(for: .seconds(2)); copied = false }
            }
            CouplionButton(title: "Revoke invitation", variant: .ghost) { confirmRevoke = true }
                .disabled(model.isWorking)
        }
    }

    private var haveCodeContent: some View {
        VStack(spacing: AppSpacing.md) {
            Text("Enter the code your partner shared. You'll see who invited you before anything is linked.")
                .appText(.bodyMd, color: AppColor.onSurfaceVariant).multilineTextAlignment(.center)
            CouplionTextField(title: "Invite code", placeholder: "Paste or type the code", text: $model.codeInput,
                              systemImage: "key", errorMessage: model.codeError)
            HStack(spacing: AppSpacing.sm) {
                PasteButton(payloadType: String.self) { strings in
                    if let s = strings.first { model.codeInput = s }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.roundedRectangle(radius: AppRadius.button))
                .frame(minHeight: 44)
            }
            CouplionButton(title: "Continue", trailingSystemImage: "arrow.right", isLoading: model.isWorking) {
                Task { await model.previewCode(session: session) }
            }
            .disabled(model.isWorking || model.normalizedCode.isEmpty)
        }
    }
}

#Preview {
    PartnerInvitationView().environment({ let s = SessionStore(); s.displayName = "Elena"; return s }())
}
