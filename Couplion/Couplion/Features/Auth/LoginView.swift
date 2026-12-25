import SwiftUI

struct LoginView: View {
    @Environment(SessionStore.self) private var session
    @State private var email = ""
    @State private var password = ""
    @State private var emailError: String?
    @State private var passwordError: String?
    @State private var formError: String?
    @State private var showReset = false
    @State private var resetEmail = ""
    @State private var resetError: String?
    @State private var resetSent = false
    @State private var isLoading = false
    @State private var isResetting = false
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
                        Text("Welcome back.").appText(.headlineLg, color: AppColor.deepBurgundy)
                        Text("Return to your private space.").appText(.bodyLg, color: AppColor.onSurfaceVariant)
                    }

                    if let formError {
                        Text(formError)
                            .appText(.bodyMd, color: AppColor.error)
                            .padding(AppSpacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppColor.errorContainer, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
                            .accessibilityAddTraits(.isStaticText)
                    }

                    CouplionTextField(title: "Email address", placeholder: "you@example.com", text: $email,
                                      systemImage: "envelope", errorMessage: emailError,
                                      keyboard: .emailAddress, contentType: .username)
                    VStack(alignment: .trailing, spacing: 0) {
                        CouplionTextField(title: "Password", placeholder: "Your password", text: $password,
                                          systemImage: "lock", isSecure: true, errorMessage: passwordError,
                                          contentType: .password)
                        Button("Forgot password?") {
                            resetEmail = email; resetError = nil; resetSent = false; showReset = true
                        }
                        .appText(.labelLg, color: AppColor.secondary)
                        .frame(minHeight: 44)
                    }

                    CouplionButton(title: "Log In", trailingSystemImage: "arrow.right", isLoading: isLoading, action: submit)
                        .disabled(isLoading || appleBusy)

                    HStack(spacing: AppSpacing.md) {
                        Rectangle().fill(AppColor.outlineVariant).frame(height: 1)
                        Text("or continue with").appText(.labelMd, color: AppColor.warmGray)
                        Rectangle().fill(AppColor.outlineVariant).frame(height: 1)
                    }
                    .accessibilityElement(children: .combine)

                    VStack(spacing: AppSpacing.sm) {
                        AppleSignInControl(mode: .signIn, isBusy: $appleBusy, errorMessage: $appleError)
                            .disabled(isLoading)
                        // Google is not set up yet; show an honest message instead of faking success.
                        CouplionButton(title: "Continue with Google", variant: .light, systemImage: "g.circle") {
                            providerNotice = L("Sign in with Google isn't available yet. Please log in with email.")
                        }
                        .disabled(appleBusy || isLoading)
                    }
                    if let appleError {
                        Text(appleError).appText(.bodySm, color: AppColor.error)
                    }
                    if let providerNotice {
                        Text(providerNotice).appText(.bodySm, color: AppColor.onSurfaceVariant)
                    }

                    HStack(spacing: AppSpacing.xs) {
                        Text("New to Couplion?").appText(.bodyMd, color: AppColor.onSurfaceVariant)
                        Button("Create account") { session.go(.signUp) }
                            .appText(.labelLg, color: AppColor.deepBurgundy)
                            .frame(minHeight: 44)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, AppSpacing.margin)
                .padding(.bottom, AppSpacing.lg)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $showReset) { resetSheet }
    }

    private var resetSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Reset your password").appText(.headlineMd, color: AppColor.deepBurgundy)
                Text("Enter your registered email and we will send you a reset link.")
                    .appText(.bodyMd, color: AppColor.onSurfaceVariant)
                CouplionTextField(title: "Your registered email", placeholder: "you@example.com", text: $resetEmail,
                                  systemImage: "envelope", errorMessage: resetError,
                                  keyboard: .emailAddress, contentType: .emailAddress)
                if resetSent {
                    Text("If an account exists for that email, a reset link is on its way.")
                        .appText(.bodyMd, color: AppColor.onSurfaceVariant)
                }
                CouplionButton(title: "Send Reset Link", systemImage: "paperplane", isLoading: isResetting) {
                    resetError = AuthValidation.email(resetEmail)
                    guard resetError == nil else { return }
                    Task {
                        isResetting = true; defer { isResetting = false }
                        do { try await session.authService.sendPasswordReset(email: resetEmail) }
                        catch let e as AppError where e.code == "OFFLINE" || e.code == "TIMEOUT" {
                            resetError = e.message; return
                        } catch {}
                        // Generic confirmation regardless of whether the account exists.
                        resetSent = true
                    }
                }
                .disabled(isResetting)
                CouplionButton(title: "Close", variant: .ghost) { showReset = false }
            }
            .padding(AppSpacing.margin)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppColor.surface)
        .presentationDetents([.medium, .large])
    }

    private func submit() {
        formError = nil
        emailError = AuthValidation.email(email)
        passwordError = password.isEmpty ? L("Enter your password.") : nil
        guard emailError == nil, passwordError == nil else { return }
        Task {
            isLoading = true; defer { isLoading = false }
            do {
                try await session.authService.signIn(email: email, password: password)
                password = ""
                try await session.signedIn()
            } catch let e as AppError { formError = e.message }
            catch { formError = AppError.generic.message }
        }
    }
}

#Preview { LoginView().environment(SessionStore()) }
