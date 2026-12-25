import Foundation

/// One entry of the `list_love_notes()` RPC. `body` is null for the partner's note until `unlock_at`
/// (the server withholds it). `unlocked` is computed by the server clock.
nonisolated struct ServerLoveNote: Decodable, Equatable {
    let id: UUID
    let title: String
    let authorId: UUID
    let createdAt: Date
    let unlockAt: Date?
    let isMine: Bool
    let unlocked: Bool
    let body: String?
}

nonisolated struct LoveNotesEnvelope: Decodable {
    let ok: Bool
    let code: String?
    let notes: [ServerLoveNote]?
}

nonisolated enum LoveNoteError {
    static func map(_ code: String?) -> AppError {
        switch code {
        case "AUTH_REQUIRED": return .unauthorized
        case "NOT_COUPLE_MEMBER": return AppError(code: "NOT_COUPLE_MEMBER", message: L("Love notes are available once you and your partner are paired."))
        case "NOT_FOUND": return AppError(code: "NOT_FOUND", message: L("That note no longer exists. Pull to refresh."))
        case "LOCKED": return AppError(code: "LOCKED", message: L("That note has already unlocked, so it can't be changed anymore."))
        default: return .generic
        }
    }
}

/// Love notes.
/// - Read:   POST /rest/v1/rpc/list_love_notes {} -> {ok, notes:[{id,title,author_id,created_at,unlock_at,is_mine,unlocked,body|null}]}
/// - Create: POST /rest/v1/love_notes  {couple_id,title,body,unlock_at?}  (Prefer: return=representation, select=columns)
/// - Edit:   PATCH /rest/v1/love_notes?id=eq.<id>  {title,body,unlock_at|null}; RLS only allows it while unlock_at > now()
///           (a rejected PATCH returns 200 + [] -> LOCKED).
/// - Delete: POST /rest/v1/rpc/delete_love_note {p_id}  -> {ok, code?}  (only while locked in the future)
final class LoveNoteRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let columns = "id,title,body,author_id,unlock_at,created_at"
    private static let returning = ["Prefer": "return=representation"]

    /// Own-note row as returned by direct table access (author-only RLS).
    nonisolated struct OwnRow: Decodable, Equatable {
        let id: UUID
        let title: String
        let body: String
        let authorId: UUID
        let unlockAt: Date?
        let createdAt: Date
    }

    func fetch() async throws -> [ServerLoveNote] {
        let env = try await client.rpc("list_love_notes", as: LoveNotesEnvelope.self)
        guard env.ok else { throw LoveNoteError.map(env.code) }
        return env.notes ?? []
    }

    private static func iso(_ d: Date) -> String { ISO8601DateFormatter().string(from: d) }

    private struct NewNote: Encodable { let coupleId: UUID; let title: String; let body: String; let unlockAt: String? }

    func add(coupleID: UUID, title: String, body: String, unlockAt: Date?) async throws -> OwnRow {
        let rows = try await client.send("POST", "/rest/v1/love_notes",
                                         query: [.init(name: "select", value: Self.columns)],
                                         body: NewNote(coupleId: coupleID, title: title, body: body, unlockAt: unlockAt.map(Self.iso)),
                                         headers: Self.returning, as: [OwnRow].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    /// Always sends unlock_at (explicit null when sending now).
    private struct Edit: Encodable {
        let title: String; let body: String; let unlockAt: String?
        enum CodingKeys: String, CodingKey { case title, body, unlockAt }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(title, forKey: .title)
            try c.encode(body, forKey: .body)
            if let unlockAt { try c.encode(unlockAt, forKey: .unlockAt) } else { try c.encodeNil(forKey: .unlockAt) }
        }
    }

    func update(id: UUID, title: String, body: String, unlockAt: Date?) async throws -> OwnRow {
        let rows = try await client.send("PATCH", "/rest/v1/love_notes",
                                         query: [.init(name: "id", value: "eq.\(id.uuidString.lowercased())"),
                                                 .init(name: "select", value: Self.columns)],
                                         body: Edit(title: title, body: body, unlockAt: unlockAt.map(Self.iso)),
                                         headers: Self.returning, as: [OwnRow].self)
        guard let row = rows.first else { throw LoveNoteError.map("LOCKED") }
        return row
    }

    private struct DeleteParams: Encodable { let pId: UUID }

    func delete(id: UUID) async throws {
        let env = try await client.rpc("delete_love_note", params: DeleteParams(pId: id), as: SharedDeleteEnvelope.self)
        guard env.ok else { throw LoveNoteError.map(env.code) }
    }
}
