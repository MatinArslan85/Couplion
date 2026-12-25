import Foundation

nonisolated struct ServerMoodEntry: Decodable, Equatable {
    let id: UUID
    let day: String        // "yyyy-MM-dd"
    let mood: String
    let note: String
    let updatedAt: Date
}

nonisolated struct ServerPartnerMood: Decodable, Equatable {
    let ok: Bool
    let code: String?
    let visible: Bool?
    let mood: String?
}

/// Mood check-ins. Own rows are readable via RLS; the partner's mood ONLY via `get_partner_mood`
/// (server returns it only when both partners enabled share_mood; the note is never returned).
///
/// Requests:
///  - GET  /rest/v1/mood_entries?select=id,day,mood,note,updated_at&user_id=eq.<me>&order=day.desc&limit=30
///  - POST /rest/v1/rpc/check_in_mood   {p_day: "yyyy-MM-dd", p_mood, p_note}  (day within +-1 of couple's today)
///  - POST /rest/v1/rpc/get_partner_mood {}  -> {ok, visible, mood}
final class MoodRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private struct CheckInParams: Encodable { let pDay: String; let pMood: String; let pNote: String }
    private struct Result: Decodable { let ok: Bool; let code: String? }

    func fetchMine(userID: String) async throws -> [ServerMoodEntry] {
        try await client.send("GET", "/rest/v1/mood_entries",
                              query: [.init(name: "select", value: "id,day,mood,note,updated_at"),
                                      .init(name: "user_id", value: "eq.\(userID)"),
                                      .init(name: "order", value: "day.desc"),
                                      .init(name: "limit", value: "30")],
                              as: [ServerMoodEntry].self)
    }

    func checkIn(day: Date, mood: String, note: String) async throws {
        let r = try await client.rpc("check_in_mood",
                                     params: CheckInParams(pDay: ServerDate.dayString(day), pMood: mood, pNote: note),
                                     as: Result.self)
        if !r.ok { throw AppError.fromRPC(code: r.code) }
    }

    /// Partner's mood for today, or nil when not visible / not checked in.
    func partnerMood() async throws -> String? {
        let r = try await client.rpc("get_partner_mood", as: ServerPartnerMood.self)
        if !r.ok { throw AppError.fromRPC(code: r.code) }
        return r.visible == true ? r.mood : nil
    }
}

extension AppError {
    /// Maps jsonb `{ok:false, code}` RPC results to calm user-facing copy. Never shows server text.
    nonisolated static func fromRPC(code: String?) -> AppError {
        switch code {
        case "AUTH_REQUIRED": return .unauthorized
        case "NOT_COUPLE_MEMBER": return AppError(code: "NOT_COUPLE_MEMBER", message: L("This is available once you are paired with your partner."))
        case "VALIDATION_FAILED": return AppError(code: "VALIDATION_FAILED", message: L("Please check what you entered and try again."))
        case "NOT_FOUND": return AppError(code: "NOT_FOUND", message: L("That item is no longer available."))
        case "LOCKED": return AppError(code: "LOCKED", message: L("You have both answered, so this answer can no longer be changed."))
        default: return .generic
        }
    }
}
