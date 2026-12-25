import AuthenticationServices
import SwiftUI

/// Native "Sign in with Apple" button wired to Supabase. Used by SignUpView and LoginView.
struct AppleSignInControl: View {
    enum Mode { case signUp, signIn }

    @Environment(SessionStore.self) private var session
    let mode: Mode
    /// Shared with the host screen so every other button is disabled while a request is running.
    @Binding var isBusy: Bool
    /// Inline error text for the host to display; nil clears it.
    @Binding var errorMessage: String?

    @State private var coordinator = AppleSignInCoordinator()

    var body: some View {
        SignInWithAppleButton(mode == .signUp ? .signUp : .signIn) { request in
            errorMessage = nil
            coordinator.configure(request)
        } onCompletion: { result in
            handle(result)
        }
        .signInWithAppleButtonStyle(.black)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous))
        .overlay {
            if isBusy {
                ZStack {
                    RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous).fill(.black.opacity(0.55))
                    ProgressView().tint(.white)
                }
            }
        }
        .disabled(isBusy)
        .accessibilityLabel(mode == .signUp ? L("Sign up with Apple") : L("Sign in with Apple"))
        .accessibilityHint("Uses your Apple Account to continue")
    }

    private func handle(_ result: Result<ASAuthorization, Error>) {
        let outcome: AppleSignInOutcome
        do { outcome = try coordinator.outcome(from: result) }
        catch let e as AppleSignInError { errorMessage = e.message; return }
        catch { errorMessage = AppleSignInError.failed.message; return }

        guard case .credential(let cred) = outcome else { return } // cancelled: silent
        Task {
            isBusy = true; defer { isBusy = false }
            do {
                let name = try await session.authService.signInWithApple(idToken: cred.idToken, nonce: cred.rawNonce, fullName: cred.fullName)
                if let name, session.displayName.isEmpty { session.suggestedDisplayName = name }
                try await session.signedIn()
            } catch let e as AppError {
                errorMessage = Self.message(for: e)
            } catch {
                errorMessage = AppError.generic.message
            }
        }
    }

    /// Network-level problems keep their own text; anything else most likely means the provider
    /// isn't enabled in Supabase yet, so stay calm and point to email.
    private static func message(for e: AppError) -> String {
        switch e.code {
        case "OFFLINE", "TIMEOUT", "RATE_LIMITED", "SERVER_ERROR": return e.message
        default: return L("Sign in with Apple isn't set up yet. Please continue with email for now.")
        }
    }
}
