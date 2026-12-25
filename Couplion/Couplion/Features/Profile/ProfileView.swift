import SwiftUI

struct ProfileView: View {
    @Environment(SessionStore.self) private var session
    @State private var confirmUnpair = false
    @State private var confirmLogout = false
    @State private var confirmDelete = false
    @State private var actionError: String?

    private var name: String { session.displayName.isEmpty ? L("You") : session.displayName }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    header
                    group(L("Your account"), [
                        ("person.crop.circle", L("Profile & account"), L("Name, email, password")),
                        ("bell", L("Notifications"), L("Optional; you choose what and when")),
                        ("lock", L("Privacy & security"), L("App lock, data controls")),
                        ("globe", L("Language"), ""),
                        ("creditcard", L("Subscription"), L("Free plan"))
                    ])
                    group(L("Couple Space"), [
                        ("calendar", L("Important dates"), L("Anniversaries and reminders")),
                        ("person.2", L("Shared space settings"), L("Applies to both partners"))
                    ])
                    group(L("Support"), [
                        ("questionmark.circle", L("Help"), ""),
                        ("doc.text", L("Terms & Privacy Policy"), "")
                    ])
                    VStack(spacing: AppSpacing.sm) {
                        if let actionError {
                            Text(actionError).appText(.bodyMd, color: AppColor.error)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if session.partnerName != nil {
                        CouplionButton(title: "Unpair from \(session.partnerName ?? "partner")", variant: .secondary, systemImage: "person.2.slash") { confirmUnpair = true }
                        }
                        CouplionButton(title: "Log out", variant: .light, systemImage: "rectangle.portrait.and.arrow.right") { confirmLogout = true }
                        if let date = session.deletionScheduledFor {
                            CouplionCard {
                                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                                    Text(L("Your account is scheduled for deletion on %@. Until then you can change your mind.", date.formatted(date: .long, time: .omitted)))
                                        .appText(.bodyMd)
                                    CouplionButton(title: "Cancel deletion", variant: .secondary) {
                                        Task {
                                            do { try await session.cancelAccountDeletion() }
                                            catch let e as AppError { actionError = e.message }
                                            catch { actionError = AppError.generic.message }
                                        }
                                    }
                                }
                            }
                        } else {
                            Button(role: .destructive) { confirmDelete = true } label: {
                                Text("Delete account").appText(.labelLg, color: AppColor.error).frame(maxWidth: .infinity, minHeight: 44)
                            }
                        }
                    }
                }
                .padding(.horizontal, AppSpacing.margin).padding(.vertical, AppSpacing.md)
            }
            .background(AmbientBackground())
            .navigationTitle("Profile")
            .confirmationDialog("Unpair from your partner?", isPresented: $confirmUnpair, titleVisibility: .visible) {
                Button("Unpair", role: .destructive) {
                    Task {
                        do { try await session.unpair() }
                        catch let e as AppError { actionError = e.message }
                        catch { actionError = AppError.generic.message }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your Couple Space will no longer be shared, and you will both lose access to it. This can't be undone. What happens to shared messages and memories follows the retention rules, which are still being finalized.")
            }
            .confirmationDialog("Log out of Couplion?", isPresented: $confirmLogout, titleVisibility: .visible) {
                Button("Log out", role: .destructive) { Task { await session.signOut() } }
                Button("Cancel", role: .cancel) {}
            }
            .task { await session.refreshDeletionStatus() }
            .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete account", role: .destructive) {
                    Task {
                        do { try await session.requestAccountDeletion() }
                        catch let e as AppError { actionError = e.message }
                        catch { actionError = AppError.generic.message }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your account and personal data will be deleted after 30 days. You can cancel any time before then. Messages and memories you shared stay with your partner under \"Deleted user\".")
            }
        }
    }

    private var header: some View {
        CouplionCard(elevated: true) {
            HStack(spacing: AppSpacing.md) {
                AvatarView(initials: String(name.prefix(1)), size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).appText(.headlineSm)
                    Text(session.partnerName.map { L("Paired with %@", $0) } ?? L("Not paired yet"))
                        .appText(.bodySm, color: AppColor.onSurfaceVariant)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func group(_ title: String, _ rows: [(String, String, String)]) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(title).appText(.labelMd, color: AppColor.secondary).accessibilityAddTraits(.isHeader)
            CouplionCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(rows.indices, id: \.self) { i in
                        // TODO: navigate to remaining settings destinations
                        if rows[i].0 == "lock" || rows[i].0 == "globe" {
                            NavigationLink { if rows[i].0 == "globe" { LanguageSettingsView() } else { PrivacySettingsView() } } label: {
                            HStack(spacing: AppSpacing.md) {
                                Image(systemName: rows[i].0).foregroundStyle(AppColor.primaryContainer).frame(width: 28)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rows[i].1).appText(.labelLg)
                                    if !rows[i].2.isEmpty { Text(rows[i].2).appText(.bodySm, color: AppColor.onSurfaceVariant) }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
                            }
                            .padding(.horizontal, AppSpacing.md).padding(.vertical, 10)
                            .frame(minHeight: 48)
                            .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button {} label: {
                            HStack(spacing: AppSpacing.md) {
                                Image(systemName: rows[i].0).foregroundStyle(AppColor.primaryContainer).frame(width: 28)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rows[i].1).appText(.labelLg)
                                    if !rows[i].2.isEmpty { Text(rows[i].2).appText(.bodySm, color: AppColor.onSurfaceVariant) }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
                            }
                            .padding(.horizontal, AppSpacing.md).padding(.vertical, 10)
                            .frame(minHeight: 48)
                            .contentShape(Rectangle())
                            }
                        }
                        if i < rows.count - 1 { Divider().padding(.leading, 60) }
                    }
                }
            }
        }
    }
}

#Preview {
    let s = SessionStore(); s.displayName = "Elena"; s.partnerName = "Liam"
    return ProfileView().environment(s)
}
