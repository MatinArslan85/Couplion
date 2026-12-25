import SwiftUI

struct SignUpView: View {
    @Environment(SessionStore.self) private var session
    @State private var email = ""
    @State private var password = ""
    @State private var emailError: String?
    @State private var passwordError: String?
    @State private var formError: String?
    @State private var isLoading = false
    @State private var confirmationEmail: String?
    @State private var resendMessage: String?
    @State private var providerNotice: String?
    @State private var appleBusy = false
    @State private var appleError: String?

    var body: some View {
        ZStack {
            AmbientBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    CouplionWordmark().padding(.top, AppSpacing.md)
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text("Create your account.").appText(.headlineLg, color: AppColor.deepBurgundy)
                        Text("Start building your private space for two.")
                            .appText(.bodyLg, color: AppColor.onSurfaceVariant)
                        Text("Your account keeps your messages and memories yours, and lets you pair with one partner.")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }

                    if let email = confirmationEmail {
                        confirmationCard(email)
                    }

                    VStack(spacing: AppSpacing.sm) {
                        AppleSignInControl(mode: .signUp, isBusy: $appleBusy, errorMessage: $appleError)
                            .disabled(isLoading)
                        // Google is not set up yet; be honest, never fake success.
                        CouplionButton(title: "Continue with Google", variant: .light, systemImage: "g.circle") {
                            providerNotice = L("Sign in with Google isn't available yet. Please continue with email.")
                        }
                        .disabled(appleBusy || isLoading)
                        if let appleError {
                            Text(appleError).appText(.bodySm, color: AppColor.error)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if let providerNotice {
                            Text(providerNotice).appText(.bodySm, color: AppColor.onSurfaceVariant)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    HStack(spacing: AppSpacing.md) {
                        Rectangle().fill(AppColor.outlineVariant).frame(height: 1)
                        Text("or continue with email").appText(.labelMd, color: AppColor.warmGray)
                        Rectangle().fill(AppColor.outlineVariant).frame(height: 1)
                    }
                    .accessibilityElement(children: .combine)

                    CouplionTextField(title: "Email address", placeholder: "you@example.com", text: $email,
                                      systemImage: "envelope", errorMessage: emailError,
                                      keyboard: .emailAddress, contentType: .username)
                    CouplionTextField(title: "Create password", placeholder: "At least 8 characters", text: $password,
                                      systemImage: "lock", isSecure: true, errorMessage: passwordError,
                                      contentType: .newPassword)
                    if let formError {
                        Text(formError)
                            .appText(.bodyMd, color: AppColor.error)
                            .padding(AppSpacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppColor.errorContainer, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                    }
                    CouplionButton(title: "Continue with Email", trailingSystemImage: "arrow.right", isLoading: isLoading, action: submit)
                        .disabled(isLoading || appleBusy)

                    VStack(spacing: AppSpacing.md) {
                        Text("By continuing, you agree to our [Terms of Service](https://couplion.app/terms) and [Privacy Policy](https://couplion.app/privacy).")
                            .appText(.bodySm, color: AppColor.onSurfaceVariant)
                            .tint(AppColor.secondary)
                            .multilineTextAlignment(.center)
                        HStack(spacing: AppSpacing.xs) {
                            Text("Already have an account?").appText(.bodyMd, color: AppColor.onSurfaceVariant)
                            Button("Log in") { session.go(.login) }
                                .appText(.labelLg, color: AppColor.deepBurgundy)
                                .frame(minHeight: 44)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.bottom, AppSpacing.lg)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func confirmationCard(_ email: String) -> some View {
        CouplionCard(elevated: true) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Label("Check your email", systemImage: "envelope.badge").appText(.headlineSm, color: AppColor.deepBurgundy)
                Text("We sent a confirmation link to \(email). Open it, then come back and log in.")
                    .appText(.bodyMd, color: AppColor.onSurfaceVariant)
                if let resendMessage { Text(resendMessage).appText(.bodySm, color: AppColor.onSurfaceVariant) }
                CouplionButton(title: "Resend email", variant: .secondary, systemImage: "arrow.clockwise", isLoading: isLoading) {
                    Task { await resend(email) }
                }
                .disabled(isLoading)
                CouplionButton(title: "Go to log in", variant: .ghost) { session.go(.login) }
            }
        }
    }

    private func resend(_ email: String) async {
        isLoading = true; defer { isLoading = false }
        do {
            try await session.authService.resendConfirmation(email: email)
            resendMessage = L("Sent again. It may take a minute to arrive.")
        } catch let e as AppError { resendMessage = e.message }
        catch { resendMessage = AppError.generic.message }
    }

    private func submit() {
        formError = nil; confirmationEmail = nil; resendMessage = nil
        emailError = AuthValidation.email(email)
        passwordError = password.count < 8 ? L("Use at least 8 characters.") : nil
        guard emailError == nil, passwordError == nil else { return }
        Task {
            isLoading = true; defer { isLoading = false }
            do {
                switch try await session.authService.signUp(email: email, password: password) {
                case .signedIn:
                    password = ""
                    try await session.signedIn()
                case .confirmationRequired(let addr):
                    confirmationEmail = addr
                }
            } catch let e as AppError { formError = e.message }
            catch { formError = AppError.generic.message }
        }
    }
}

enum AuthValidation {
    static func email(_ value: String) -> String? {
        let v = value.trimmingCharacters(in: .whitespaces)
        if v.isEmpty { return L("Enter your email address.") }
        let parts = v.split(separator: "@", omittingEmptySubsequences: false)
        let ok = parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".") && !parts[1].hasSuffix(".") && !parts[1].hasPrefix(".")
        return ok ? nil : L("Enter a valid email address.")
    }
}

#Preview { SignUpView().environment(SessionStore()) }
