import Foundation
import Observation

/// Outcome of sign-up: either a live session, or the email must be confirmed first.
enum SignUpResult: Equatable {
    case signedIn
    case confirmationRequired(email: String)
}

/// Email/password auth against Supabase Auth REST. Holds the session, refreshes it
/// before expiry and retries once on 401 (via `AccessTokenSource`).
@Observable
final class AuthService: AccessTokenSource {
    private(set) var userID: String?
    private(set) var email: String?
    var isSignedIn: Bool { stored != nil }

    /// Called when the session is gone for a reason other than an explicit sign-out
    /// (refresh token rejected, 401 after failed refresh).
    @ObservationIgnored var onSessionInvalidated: (() -> Void)?

    @ObservationIgnored private let client: SupabaseClient
    @ObservationIgnored private var stored: StoredSession?
    @ObservationIgnored private var refreshTask: Task<Bool, Never>?
    @ObservationIgnored private var scheduledRefresh: Task<Void, Never>?

    private static let refreshLeeway: TimeInterval = 60

    init(client: SupabaseClient) {
        self.client = client
        client.tokenSource = self
    }

    // MARK: Wire types

    private struct TokenResponse: Decodable {
        let accessToken: String
        let refreshToken: String
        let expiresIn: Double?
        let expiresAt: Double?
    }
    private struct Credentials: Encodable { let email: String; let password: String }
    private struct RefreshBody: Encodable { let refreshToken: String }
    private struct EmailBody: Encodable { let email: String }
    private struct ResendBody: Encodable { let type: String; let email: String }

    // MARK: Public API

    func signUp(email: String, password: String) async throws -> SignUpResult {
        let clean = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let data = try await client.send("POST", "/auth/v1/signup", body: Credentials(email: clean, password: password), authenticated: false)
        if let token = try? SupabaseClient.decoder.decode(TokenResponse.self, from: data) {
            try adopt(token, email: clean)
            return .signedIn
        }
        // No session in the response: email confirmation is required.
        return .confirmationRequired(email: clean)
    }

    func resendConfirmation(email: String) async throws {
        try await client.send("POST", "/auth/v1/resend", body: ResendBody(type: "signup", email: email.trimmingCharacters(in: .whitespacesAndNewlines)), authenticated: false)
    }

    func signIn(email: String, password: String) async throws {
        let clean = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = try await client.send("POST", "/auth/v1/token", query: [.init(name: "grant_type", value: "password")],
                                          body: Credentials(email: clean, password: password), authenticated: false, as: TokenResponse.self)
        try adopt(token, email: clean)
    }

    private struct AppleIDTokenBody: Encodable { let provider: String; let idToken: String; let nonce: String }

    /// Exchanges an Apple identity token for a Supabase session (same storage/refresh path as password login).
    /// `nonce` is the RAW nonce; Apple was given its SHA256. Returns the trimmed name Apple supplied (first authorization only).
    /// The token and nonce are never logged.
    @discardableResult
    func signInWithApple(idToken: String, nonce: String, fullName: String?) async throws -> String? {
        let token = try await client.send("POST", "/auth/v1/token", query: [.init(name: "grant_type", value: "id_token")],
                                          body: AppleIDTokenBody(provider: "apple", idToken: idToken, nonce: nonce),
                                          authenticated: false, as: TokenResponse.self)
        try adopt(token, email: nil)
        let name = fullName?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (name?.isEmpty ?? true) ? nil : name
    }

    func sendPasswordReset(email: String) async throws {
        try await client.send("POST", "/auth/v1/recover", body: EmailBody(email: email.trimmingCharacters(in: .whitespacesAndNewlines)), authenticated: false)
    }

    /// Explicit sign-out: revoke server-side (best effort) and wipe local state.
    func signOut() async {
        if let token = stored?.accessToken {
            var req = URLRequest(url: AppConfig.supabaseURL.appendingPathComponent("/auth/v1/logout"), timeoutInterval: 8)
            req.httpMethod = "POST"
            req.setValue(AppConfig.supabasePublishableKey, forHTTPHeaderField: "apikey")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            _ = try? await URLSession.shared.data(for: req)
        }
        clearLocal()
    }

    /// Loads the Keychain session at launch, refreshing if expired.
    /// Returns true when signed in. Throws only for transient errors (offline) so the caller can retry.
    func restoreSession() async throws -> Bool {
        guard let s = KeychainStore.load() else { return false }
        stored = s; userID = s.userID; email = s.email
        if s.expiresAt.timeIntervalSinceNow > Self.refreshLeeway {
            scheduleRefresh()
            return true
        }
        switch await refresh() {
        case .ok: return true
        case .invalid: clearLocal(); return false
        case .transient(let e): throw e
        }
    }

    // MARK: AccessTokenSource

    func currentAccessToken() async -> String? {
        guard let s = stored else { return nil }
        if s.expiresAt.timeIntervalSinceNow <= Self.refreshLeeway {
            _ = await refreshShared()
        }
        return stored?.accessToken
    }

    func refreshAfterUnauthorized() async -> Bool {
        let ok = await refreshShared()
        if !ok, stored == nil { /* invalidation already signalled */ }
        return ok
    }

    // MARK: Refresh

    private enum RefreshOutcome { case ok, invalid, transient(AppError) }

    /// Single-flight refresh shared by concurrent callers.
    private func refreshShared() async -> Bool {
        if let t = refreshTask { return await t.value }
        let t = Task { () -> Bool in
            let outcome = await self.refresh()
            switch outcome {
            case .ok: return true
            case .invalid:
                self.clearLocal()
                self.onSessionInvalidated?()
                return false
            case .transient: return false
            }
        }
        refreshTask = t
        let result = await t.value
        refreshTask = nil
        return result
    }

    private func refresh() async -> RefreshOutcome {
        guard let current = stored else { return .invalid }
        do {
            let token = try await client.send("POST", "/auth/v1/token", query: [.init(name: "grant_type", value: "refresh_token")],
                                              body: RefreshBody(refreshToken: current.refreshToken), authenticated: false, as: TokenResponse.self)
            try adopt(token, email: current.email)
            return .ok
        } catch let e as AppError {
            switch e.code {
            case "REFRESH_INVALID", "HTTP_401", "INVALID_CREDENTIALS", "VALIDATION_FAILED": return .invalid
            default: return .transient(e)
            }
        } catch {
            return .transient(.generic)
        }
    }

    private func scheduleRefresh() {
        scheduledRefresh?.cancel()
        guard let s = stored else { return }
        let delay = max(5, s.expiresAt.timeIntervalSinceNow - Self.refreshLeeway)
        scheduledRefresh = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self, self.stored != nil else { return }
            _ = await self.refreshShared()
        }
    }

    // MARK: Session state

    private func adopt(_ token: TokenResponse, email: String?) throws {
        guard let uid = Self.subject(of: token.accessToken) else { throw AppError.decoding }
        let expiry: Date
        if let at = token.expiresAt { expiry = Date(timeIntervalSince1970: at) }
        else { expiry = Date().addingTimeInterval(token.expiresIn ?? 3600) }
        let s = StoredSession(accessToken: token.accessToken, refreshToken: token.refreshToken, expiresAt: expiry, userID: uid, email: email)
        stored = s; userID = uid; self.email = email
        KeychainStore.save(s)
        scheduleRefresh()
    }

    private func clearLocal() {
        scheduledRefresh?.cancel()
        stored = nil; userID = nil; email = nil
        KeychainStore.delete()
    }

    /// Reads the `sub` claim from a JWT (unverified; only used to identify the local user).
    nonisolated static func subject(of jwt: String) -> String? {
        let parts = jwt.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var b64 = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        guard let data = Data(base64Encoded: b64),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return obj["sub"] as? String
    }
}
