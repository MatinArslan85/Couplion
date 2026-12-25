import SwiftUI
import Observation

/// Top-level app flow (USER_FLOWS.md › Flow 1), driven by the real Supabase session.
enum AppPhase: Equatable {
    case splash, onboarding, signUp, login, profileSetup, invitePartner, pairingConfirmation, main
}

/// A previewed invitation awaiting explicit accept/decline. The token lives in memory only.
struct PendingAcceptance: Equatable {
    let token: String
    let inviterName: String
}

@Observable
final class SessionStore {
    var phase: AppPhase = .splash

    // Services
    let authService: AuthService
    let profiles: ProfileRepository
    let pairing: PairingRepository
    let accountDeletion: AccountDeletionRepository
    let reports: ReportRepository
    let dataExport: DataExportRepository
    let chat: ChatRepository
    let media: ChatMediaService
    let realtime: RealtimeClient

    // Profile / pairing state
    var displayName = ""
    /// Name from Sign in with Apple (first authorization only). Prefills ProfileSetup; editable.
    var suggestedDisplayName: String? = nil
    var partnerName: String? = nil
    /// PD-11: optional, visible to partner only.
    var username = ""
    var userID: String? { authService.userID }
    var pairingStatus: PairingStatus = .none
    /// Active couple id, or nil when not paired. Shared-data repositories are scoped by it (RLS enforces it server-side).
    var coupleID: UUID? { if case .active(let id, _, _) = pairingStatus { id } else { nil } }
    let supabase: SupabaseClient
    var relationshipStartDate: Date? = nil
    var pendingAcceptance: PendingAcceptance? = nil
    /// Partner's time zone (from the server). Never derived from location.
    var partnerTimeZoneID: String? = nil

    /// Set while an account deletion is scheduled (30-day grace); nil otherwise.
    var deletionScheduledFor: Date? = nil

    // Flags
    var isLoading = false
    /// Set when the launch restore failed for a transient reason (e.g. offline); Splash offers a retry.
    var bootstrapError: String? = nil

    @ObservationIgnored private var debugPhaseOverride = false

    init() {
        let client = SupabaseClient()
        supabase = client
        authService = AuthService(client: client)
        profiles = ProfileRepository(client: client)
        pairing = PairingRepository(client: client)
        accountDeletion = AccountDeletionRepository(client: client)
        reports = ReportRepository(client: client)
        dataExport = DataExportRepository(client: client)
        chat = ChatRepository(client: client)
        media = ChatMediaService(client: client)
        realtime = RealtimeClient(tokenSource: authService)
        authService.onSessionInvalidated = { [weak self] in self?.handleSignedOut() }
        #if DEBUG
        let map: [String: AppPhase] = ["onboarding": .onboarding, "signUp": .signUp, "login": .login, "profileSetup": .profileSetup, "invitePartner": .invitePartner, "pairingConfirmation": .pairingConfirmation, "main": .main]
        if let v = ProcessInfo.processInfo.environment["COUPLION_PHASE"], let p = map[v] { phase = p; debugPhaseOverride = true }
        #endif
    }

    func go(_ next: AppPhase) {
        withAnimation(.easeInOut(duration: 0.35)) { phase = next }
    }

    // MARK: Launch

    /// Restores the Keychain session and routes. Called by SplashView.
    func bootstrap() async {
        if debugPhaseOverride { return }
        bootstrapError = nil
        do {
            if try await authService.restoreSession() {
                try await routeAfterAuth()
            } else {
                go(.onboarding)
            }
        } catch let e as AppError {
            if e.code == "SESSION_EXPIRED" || e.code == "AUTH_REQUIRED" { go(.login) }
            else { bootstrapError = e.message }
        } catch {
            bootstrapError = AppError.generic.message
        }
    }

    /// Fetch profile, then pairing state, and move to the matching phase.
    func routeAfterAuth() async throws {
        guard let uid = authService.userID else { go(.login); return }
        guard let profile = try await profiles.fetchOwn(userID: uid) else {
            go(.profileSetup); return
        }
        displayName = profile.displayName
        username = profile.username ?? ""
        try await loadPairing()
        switch pairingStatus {
        case .active: go(.main)
        case .pending, .none: go(.invitePartner)
        }
    }

    /// Called by Login/SignUp after a session exists.
    func signedIn() async throws { try await routeAfterAuth() }

    // MARK: Pairing

    func loadPairing() async throws {
        let status = try await pairing.myPairingState()
        apply(status)
    }

    private func apply(_ status: PairingStatus) {
        pairingStatus = status
        switch status {
        case .active(_, let partner, let start):
            partnerName = partner.displayName
            partnerTimeZoneID = partner.timezone
            relationshipStartDate = start
        case .pending, .none:
            partnerName = nil; partnerTimeZoneID = nil; relationshipStartDate = nil
        }
    }

    /// Refresh used by foreground / pull-to-refresh / polling. Silent on errors.
    /// When the partner has accepted, shows the confirmation screen.
    func refreshPairing() async {
        guard authService.isSignedIn, let status = try? await pairing.myPairingState() else { return }
        let wasActive: Bool = { if case .active = pairingStatus { return true } else { return false } }()
        apply(status)
        if case .active = status, !wasActive, phase == .invitePartner { go(.pairingConfirmation) }
    }

    func accept(_ pending: PendingAcceptance) async throws {
        try await pairing.acceptInvitation(token: pending.token)
        pendingAcceptance = nil
        try await loadPairing()
        go(.main)
    }

    func declinePending() {
        pendingAcceptance = nil
        go(.main)
    }

    func unpair() async throws {
        try await pairing.leaveCouple()
        apply(.none)
        go(.invitePartner)
    }

    // MARK: Account deletion

    func refreshDeletionStatus() async {
        deletionScheduledFor = try? await accountDeletion.status()
    }

    func requestAccountDeletion() async throws {
        deletionScheduledFor = try await accountDeletion.request()
    }

    func cancelAccountDeletion() async throws {
        try await accountDeletion.cancel()
        deletionScheduledFor = nil
    }

    // MARK: Sign out

    func signOut() async {
        await authService.signOut()
        handleSignedOut()
    }

    /// Wipes in-memory user state and routes to login (explicit sign-out or invalidated session).
    func handleSignedOut() {
        displayName = ""; username = ""; suggestedDisplayName = nil; deletionScheduledFor = nil
        pendingAcceptance = nil
        apply(.none)
        go(.onboarding)
    }
}
