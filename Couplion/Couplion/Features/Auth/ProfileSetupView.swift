import SwiftUI
import PhotosUI

struct ProfileSetupView: View {
    @Environment(SessionStore.self) private var session
    @State private var name = ""
    @State private var nameError: String?
    @State private var pickerItem: PhotosPickerItem?
    @State private var photo: Image?
    @State private var username = ""
    @State private var usernameError: String?
    @State private var hasDOB = false
    @State private var dob = Calendar.current.date(byAdding: .year, value: -25, to: .now) ?? .now
    @State private var ageConfirmed = false
    @State private var ageError: String?
    @State private var formError: String?
    @State private var isSaving = false

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    Text("Step 1 of 2").appText(.labelMd, color: AppColor.secondary).padding(.top, AppSpacing.md)
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text("Set up your profile.").appText(.headlineLg, color: AppColor.deepBurgundy)
                        Text("Your partner will see your photo and name in your shared space.")
                            .appText(.bodyLg, color: AppColor.onSurfaceVariant)
                    }

                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        VStack(spacing: AppSpacing.sm) {
                            ZStack {
                                Circle().fill(AppColor.softBlush)
                                if let photo {
                                    photo.resizable().scaledToFill().clipShape(Circle())
                                } else if !initials.isEmpty {
                                    Text(initials).appText(.headlineLg, color: AppColor.primary)
                                } else {
                                    Image(systemName: "camera").font(.system(size: 32)).foregroundStyle(AppColor.mutedRose)
                                }
                            }
                            .frame(width: 112, height: 112)
                            .overlay(Circle().stroke(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: photo == nil ? [4, 4] : [])))
                            Text(photo == nil ? L("Add photo (optional)") : L("Change photo"))
                                .appText(.labelLg, color: AppColor.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .accessibilityLabel(photo == nil ? L("Add profile photo, optional") : L("Change profile photo"))
                    .onChange(of: pickerItem) { _, item in
                        Task {
                            // TODO(backend): upload to private storage once the profile exists.
                            if let data = try? await item?.loadTransferable(type: Data.self),
                               let ui = UIImage(data: data) {
                                photo = Image(uiImage: ui)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        CouplionTextField(title: "Display name", placeholder: "What should your partner call you?",
                                          text: $name, systemImage: "person", errorMessage: nameError,
                                          contentType: .nickname)
                        Text("Visible to your partner only.").appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        CouplionTextField(title: "Username (optional)", placeholder: "e.g. elena.k",
                                          text: $username, systemImage: "at", errorMessage: usernameError,
                                          contentType: .username)
                        Text("3-20 characters: lowercase letters, numbers, _ and . Only your partner can see it.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Toggle("Add my date of birth (optional)", isOn: $hasDOB.animation())
                            .appText(.labelLg)
                            .frame(minHeight: 44)
                        if hasDOB {
                            DatePicker("Date of birth", selection: $dob, in: ...Date.now, displayedComponents: .date)
                                .appText(.bodyMd)
                        }
                        Text("Used only to confirm you are 18 or older. Only your partner can see it, and only if you choose to add it.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Toggle("I confirm I am 18 or older", isOn: $ageConfirmed)
                            .appText(.labelLg)
                            .frame(minHeight: 44)
                        if let ageError {
                            Text(ageError).appText(.bodySm, color: AppColor.error)
                        }
                    }

                    if let formError {
                        Text(formError).appText(.bodyMd, color: AppColor.error)
                            .padding(AppSpacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppColor.errorContainer, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    }
                    CouplionButton(title: "Continue", trailingSystemImage: "arrow.right", isLoading: isSaving, action: submit)
                        .disabled(isSaving)
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.bottom, AppSpacing.lg)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            if name.isEmpty, let suggested = session.suggestedDisplayName { name = String(suggested.prefix(40)) }
        }
    }

    static func isValidUsername(_ s: String) -> Bool {
        guard (3...20).contains(s.count) else { return false }
        return s.allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber || $0 == "_" || $0 == ".") }
    }

    static func age(from dob: Date, now: Date = .now) -> Int {
        Calendar.current.dateComponents([.year], from: dob, to: now).year ?? 0
    }

    private func submit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { nameError = L("Enter a display name."); return }
        guard trimmed.count <= 40 else { nameError = L("Use 40 characters or fewer."); return }
        nameError = nil
        let handle = username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !handle.isEmpty && !Self.isValidUsername(handle) {
            usernameError = L("Use 3-20 characters: a-z, 0-9, _ or .")
            return
        }
        usernameError = nil
        guard ageConfirmed else { ageError = L("Please confirm you are 18 or older to continue."); return }
        if hasDOB && Self.age(from: dob) < 18 {
            ageError = L("Couplion is for adults aged 18 and over.")
            return
        }
        ageError = nil; formError = nil
        guard let uid = session.userID else { session.go(.login); return }
        Task {
            isSaving = true; defer { isSaving = false }
            do {
                try await session.profiles.saveProfile(userID: uid, displayName: trimmed, username: handle.isEmpty ? nil : handle,
                                                       dateOfBirth: hasDOB ? dob : nil, ageConfirmedAt: .now)
                session.displayName = trimmed
                session.username = handle
                try await session.loadPairing()
                if case .active = session.pairingStatus { session.go(.main) } else { session.go(.invitePartner) }
            } catch let e as AppError where e.code == "USERNAME_TAKEN" {
                usernameError = e.message
            } catch let e as AppError { formError = e.message }
            catch { formError = AppError.generic.message }
        }
    }
}

#Preview { ProfileSetupView().environment(SessionStore()) }
