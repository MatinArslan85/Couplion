import Foundation
import Observation

/// PD-13 / PD-14: privacy-first, per-user settings. All default to OFF.
/// Presence, read receipts and mood are reciprocal: nothing is shown unless BOTH partners opted in.
/// My toggles persist to `user_settings` (optimistic, rolled back on error); the partner's side comes from
/// `get_partner_privacy` (the server's `can_show_*` are authoritative and mirrored here).
@Observable
final class PrivacySettings {
    var showOnlinePresence = false {
        didSet { if !applyingServer, oldValue != showOnlinePresence { persist(.presence, new: showOnlinePresence, old: oldValue) } }
    }
    var sendReadReceipts = false {
        didSet { if !applyingServer, oldValue != sendReadReceipts { persist(.receipts, new: sendReadReceipts, old: oldValue) } }
    }
    /// Opt-in, default OFF. Your mood is private unless you AND your partner both turn this on.
    var shareMood = false {
        didSet { if !applyingServer, oldValue != shareMood { persist(.mood, new: shareMood, old: oldValue) } }
    }

    // Partner's flags, from the server. False until loaded / when unpaired.
    var partnerShowsPresence = false
    var partnerSendsReadReceipts = false
    var partnerSharesMood = false

    var isLoading = false
    var errorMessage: String?
    private(set) var hasLoaded = false

    private enum Field { case presence, receipts, mood }
    @ObservationIgnored private var applyingServer = false
    @ObservationIgnored private var repository: PrivacyRepository?
    @ObservationIgnored private var userID: String?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var loadToken = UUID()

    init() {}

    /// Only true when both partners enabled presence.
    var canShowPartnerPresence: Bool { showOnlinePresence && partnerShowsPresence }
    /// Only true when both partners enabled read receipts.
    var canShowReadReceipts: Bool { sendReadReceipts && partnerSendsReadReceipts }

    /// Loads my toggles and the partner's reciprocal flags. Call on appear and when the couple changes.
    func load(session: SessionStore) async {
        let repo = PrivacyRepository(client: session.supabase)
        repository = repo
        userID = session.userID
        coupleID = session.coupleID
        guard let uid = session.userID else { return }
        let token = UUID(); loadToken = token
        isLoading = true
        defer { if loadToken == token { isLoading = false } }
        do {
            let mine = try await repo.fetchMine(userID: uid)
            var partner: ServerPartnerPrivacy?
            if session.coupleID != nil { partner = try await repo.fetchPartner() }
            guard loadToken == token else { return }
            applyingServer = true
            showOnlinePresence = mine?.showOnlinePresence ?? false
            sendReadReceipts = mine?.sendReadReceipts ?? false
            shareMood = mine?.shareMood ?? false
            applyingServer = false
            apply(partner)
            errorMessage = nil
            hasLoaded = true
        } catch is CancellationError {
        } catch {
            guard loadToken == token else { return }
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    private func apply(_ p: ServerPartnerPrivacy?) {
        partnerShowsPresence = p?.partnerShowsPresence ?? false
        partnerSendsReadReceipts = p?.partnerSendsReadReceipts ?? false
        partnerSharesMood = p?.partnerSharesMood ?? false
    }

    private func persist(_ field: Field, new: Bool, old: Bool) {
        guard let repo = repository, let uid = userID else { return }
        Task {
            do {
                switch field {
                case .presence: try await repo.setShowOnlinePresence(new, userID: uid)
                case .receipts: try await repo.setSendReadReceipts(new, userID: uid)
                case .mood: try await repo.setShareMood(new, userID: uid)
                }
                errorMessage = nil
                if coupleID != nil, let p = try? await repo.fetchPartner() { apply(p) }
            } catch {
                applyingServer = true
                switch field {
                case .presence: showOnlinePresence = old
                case .receipts: sendReadReceipts = old
                case .mood: shareMood = old
                }
                applyingServer = false
                errorMessage = (error as? AppError)?.message ?? AppError.generic.message
            }
        }
    }
}

extension PrivacySettings {
    /// Only true when both partners enabled mood sharing.
    var canShowPartnerMood: Bool { shareMood && partnerSharesMood }
}
