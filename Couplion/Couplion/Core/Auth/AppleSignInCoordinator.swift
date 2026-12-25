import AuthenticationServices
import CryptoKit
import Foundation
import Security

/// What Apple handed back, ready to exchange with Supabase Auth.
/// Never log or persist these values: they are bearer-style secrets.
struct AppleCredential {
    let idToken: String
    let rawNonce: String
    /// Only provided by Apple on the very first authorization for this app.
    let fullName: String?
}

enum AppleSignInOutcome {
    case credential(AppleCredential)
    /// The user dismissed the Apple sheet. Not an error; show nothing.
    case cancelled
}

enum AppleSignInError: Error, Equatable {
    case failed
    case missingToken
    case nonceUnavailable

    var message: String {
        switch self {
        case .failed: L("Sign in with Apple didn't complete. Please try again, or continue with email.")
        case .missingToken: L("Apple didn't return a sign-in token. Please try again, or continue with email.")
        case .nonceUnavailable: L("We couldn't start Sign in with Apple securely. Please try again.")
        }
    }
}

/// Drives the nonce lifecycle for `SignInWithAppleButton`:
/// `configure(_:)` in `onRequest`, `outcome(from:)` in `onCompletion`.
/// Apple receives SHA256(nonce); Supabase receives the raw nonce.
final class AppleSignInCoordinator {
    private var rawNonce: String?

    func configure(_ request: ASAuthorizationAppleIDRequest) {
        request.requestedScopes = [.fullName, .email]
        if let nonce = Self.randomNonce() {
            rawNonce = nonce
            request.nonce = Self.sha256Hex(nonce)
        } else {
            // No nonce => no safe exchange. Leave rawNonce nil; outcome() reports it.
            rawNonce = nil
        }
    }

    func outcome(from result: Result<ASAuthorization, Error>) throws -> AppleSignInOutcome {
        defer { rawNonce = nil } // single use
        switch result {
        case .failure(let error):
            if let e = error as? ASAuthorizationError, e.code == .canceled { return .cancelled }
            throw AppleSignInError.failed
        case .success(let auth):
            guard let apple = auth.credential as? ASAuthorizationAppleIDCredential else { throw AppleSignInError.failed }
            guard let nonce = rawNonce else { throw AppleSignInError.nonceUnavailable }
            guard let data = apple.identityToken, let token = String(data: data, encoding: .utf8), !token.isEmpty else {
                throw AppleSignInError.missingToken
            }
            var name: String?
            if let comps = apple.fullName {
                let formatted = PersonNameComponentsFormatter().string(from: comps).trimmingCharacters(in: .whitespacesAndNewlines)
                if !formatted.isEmpty { name = formatted }
            }
            return .credential(AppleCredential(idToken: token, rawNonce: nonce, fullName: name))
        }
    }

    // MARK: Nonce helpers

    static func randomNonce(byteCount: Int = 32) -> String? {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        guard SecRandomCopyBytes(kSecRandomDefault, byteCount, &bytes) == errSecSuccess else { return nil }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    static func sha256Hex(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
