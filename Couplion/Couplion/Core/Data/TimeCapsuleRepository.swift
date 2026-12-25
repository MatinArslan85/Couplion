import Foundation

/// One capsule from `list_time_capsules()`. `entryCount` is always available; contents are not.
nonisolated struct ServerCapsule: Decodable, Equatable {
    let id: UUID
    let title: String
    let openAt: Date
    let createdAt: Date
    let isOpen: Bool
    let entryCount: Int
}

nonisolated struct CapsulesEnvelope: Decodable {
    let ok: Bool
    let code: String?
    let capsules: [ServerCapsule]?
}

nonisolated struct ServerCapsuleEntry: Decodable, Equatable {
    let id: UUID
    let authorId: UUID
    let body: String
    let mediaPath: String?
    let createdAt: Date
}

nonisolated enum CapsuleError {
    static func map(_ code: String?) -> AppError {
        switch code {
        case "AUTH_REQUIRED": return .unauthorized
        case "NOT_COUPLE_MEMBER": return AppError(code: "NOT_COUPLE_MEMBER", message: L("Time capsules are available once you and your partner are paired."))
        case "NOT_FOUND": return AppError(code: "NOT_FOUND", message: L("That item no longer exists. Pull to refresh."))
        case "LOCKED": return AppError(code: "LOCKED", message: L("This capsule has already opened, so it can't be changed anymore."))
        default: return .generic
        }
    }
}

/// Time capsules.
/// - List:   POST /rest/v1/rpc/list_time_capsules {} -> {ok, capsules:[{id,title,open_at,created_at,is_open,entry_count}]}
/// - Create: POST /rest/v1/time_capsules {couple_id,title,open_at(ISO8601)}  (open_at must be >= ~7 days ahead; trigger enforces)
/// - Entries (only fetched for OPEN capsules): GET /rest/v1/capsule_entries?capsule_id=eq.<id>&deleted_at=is.null
///           RLS hides the partner's entries until open_at.
/// - Add entry: POST /rest/v1/capsule_entries {capsule_id,couple_id,body,media_path?,media_mime?,media_size?}
///           media object must already exist in bucket `capsule-media` at `<couple_id>/<uuid>.jpg` (uploaded first).
/// - Delete own entry (before open): POST /rest/v1/rpc/delete_capsule_entry {p_id} -> {ok, code?}
final class TimeCapsuleRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let returning = ["Prefer": "return=representation"]
    private static let entryColumns = "id,author_id,body,media_path,created_at"
    private static let capsuleColumns = "id,title,open_at,created_at"

    func fetchCapsules() async throws -> [ServerCapsule] {
        let env = try await client.rpc("list_time_capsules", as: CapsulesEnvelope.self)
        guard env.ok else { throw CapsuleError.map(env.code) }
        return env.capsules ?? []
    }

    nonisolated struct CreatedCapsule: Decodable { let id: UUID; let title: String; let openAt: Date; let createdAt: Date }
    private struct NewCapsule: Encodable { let coupleId: UUID; let title: String; let openAt: String }

    func create(coupleID: UUID, title: String, openAt: Date) async throws -> CreatedCapsule {
        let rows = try await client.send("POST", "/rest/v1/time_capsules",
                                         query: [.init(name: "select", value: Self.capsuleColumns)],
                                         body: NewCapsule(coupleId: coupleID, title: title, openAt: ISO8601DateFormatter().string(from: openAt)),
                                         headers: Self.returning, as: [CreatedCapsule].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    func fetchEntries(capsuleID: UUID) async throws -> [ServerCapsuleEntry] {
        try await client.send("GET", "/rest/v1/capsule_entries", query: [
            .init(name: "select", value: Self.entryColumns),
            .init(name: "capsule_id", value: "eq.\(capsuleID.uuidString.lowercased())"),
            .init(name: "deleted_at", value: "is.null"),
            .init(name: "order", value: "created_at.asc"),
            .init(name: "limit", value: "500")
        ], as: [ServerCapsuleEntry].self)
    }

    private struct NewEntry: Encodable {
        let capsuleId: UUID; let coupleId: UUID; let body: String
        let mediaPath: String?; let mediaMime: String?; let mediaSize: Int64?
    }

    func addEntry(capsuleID: UUID, coupleID: UUID, body: String, media: (path: String, mime: String, size: Int64)?) async throws {
        _ = try await client.send("POST", "/rest/v1/capsule_entries", body:
            NewEntry(capsuleId: capsuleID, coupleId: coupleID, body: body,
                     mediaPath: media?.path, mediaMime: media?.mime, mediaSize: media?.size))
    }

    private struct DeleteParams: Encodable { let pId: UUID }

    func deleteEntry(id: UUID) async throws {
        let env = try await client.rpc("delete_capsule_entry", params: DeleteParams(pId: id), as: SharedDeleteEnvelope.self)
        guard env.ok else { throw CapsuleError.map(env.code) }
    }
}
