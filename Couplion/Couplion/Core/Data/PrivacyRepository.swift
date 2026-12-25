import Foundation

nonisolated struct ServerUserSettings: Decodable, Equatable {
    let shareMood: Bool
    let sendReadReceipts: Bool
    let showOnlinePresence: Bool
}

nonisolated struct ServerPartnerPrivacy: Decodable, Equatable {
    let ok: Bool
    let code: String?
    let partnerShowsPresence: Bool?
    let partnerSendsReadReceipts: Bool?
    let partnerSharesMood: Bool?
    let canShowPresence: Bool?
    let canShowReadReceipts: Bool?
    let canShowMood: Bool?
}

/// My privacy toggles (user_settings, RLS: own row) and the derived, reciprocal partner view (RPC).
///
/// Requests:
///  - GET  /rest/v1/user_settings?select=share_mood,send_read_receipts,show_online_presence&user_id=eq.<me>
///  - POST /rest/v1/user_settings?on_conflict=user_id  Prefer: resolution=merge-duplicates,return=minimal
///         body {user_id, <only the changed column>}   (other columns keep their value / default false)
///  - POST /rest/v1/rpc/get_partner_privacy {}  -> {ok, partner_*, can_show_*}
final class PrivacyRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    /// Optional fields are omitted when nil, so only the changed column is sent.
    private struct Upsert: Encodable {
        let userId: String
        var shareMood: Bool?
        var sendReadReceipts: Bool?
        var showOnlinePresence: Bool?
    }

    func fetchMine(userID: String) async throws -> ServerUserSettings? {
        let rows = try await client.send("GET", "/rest/v1/user_settings",
                                         query: [.init(name: "select", value: "share_mood,send_read_receipts,show_online_presence"),
                                                 .init(name: "user_id", value: "eq.\(userID)")],
                                         as: [ServerUserSettings].self)
        return rows.first
    }

    func setShareMood(_ v: Bool, userID: String) async throws { try await upsert(Upsert(userId: userID, shareMood: v)) }
    func setSendReadReceipts(_ v: Bool, userID: String) async throws { try await upsert(Upsert(userId: userID, sendReadReceipts: v)) }
    func setShowOnlinePresence(_ v: Bool, userID: String) async throws { try await upsert(Upsert(userId: userID, showOnlinePresence: v)) }

    private func upsert(_ body: Upsert) async throws {
        _ = try await client.send("POST", "/rest/v1/user_settings",
                                  query: [.init(name: "on_conflict", value: "user_id")],
                                  body: body,
                                  headers: ["Prefer": "resolution=merge-duplicates,return=minimal"])
    }

    func fetchPartner() async throws -> ServerPartnerPrivacy {
        let r = try await client.rpc("get_partner_privacy", as: ServerPartnerPrivacy.self)
        if !r.ok { throw AppError.fromRPC(code: r.code) }
        return r
    }
}
