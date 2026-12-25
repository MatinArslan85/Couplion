import Foundation

/// A bucket item row as stored on the server.
nonisolated struct ServerBucketItem: Decodable, Equatable, Sendable {
    let id: UUID
    let title: String
    let note: String
    let addedBy: UUID
    let isDone: Bool
    let completedBy: UUID?
    let completedAt: Date?
    let createdAt: Date
}

/// Result of the `delete_shared_item` RPC (shared by every soft-deleted list kind).
nonisolated struct SharedDeleteEnvelope: Decodable, Sendable {
    let ok: Bool
    let code: String?
}

nonisolated enum SharedListError {
    static func map(_ code: String?) -> AppError {
        switch code {
        case "AUTH_REQUIRED": return .unauthorized
        case "NOT_FOUND": return AppError(code: "NOT_FOUND", message: L("That item no longer exists. Pull to refresh."))
        case "VALIDATION_FAILED": return AppError(code: "VALIDATION_FAILED", message: L("That can't be saved. Check the text and try again."))
        default: return .generic
        }
    }
}

final class BucketListRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let columns = "id,title,note,added_by,is_done,completed_by,completed_at,created_at"
    private static let returning = ["Prefer": "return=representation"]

    func fetch() async throws -> [ServerBucketItem] {
        try await client.send("GET", "/rest/v1/bucket_items", query: [
            .init(name: "select", value: Self.columns),
            .init(name: "deleted_at", value: "is.null"),
            .init(name: "order", value: "created_at.desc"),
            .init(name: "limit", value: "500")
        ], as: [ServerBucketItem].self)
    }

    private struct NewItem: Encodable { let coupleId: UUID; let title: String; let note: String }

    func add(coupleID: UUID, title: String, note: String) async throws -> ServerBucketItem {
        let rows = try await client.send("POST", "/rest/v1/bucket_items",
                                         query: [.init(name: "select", value: Self.columns)],
                                         body: NewItem(coupleId: coupleID, title: title, note: note),
                                         headers: Self.returning, as: [ServerBucketItem].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    private struct Edit: Encodable { let title: String; let note: String }
    private struct Done: Encodable { let isDone: Bool }

    func update(id: UUID, title: String, note: String) async throws -> ServerBucketItem {
        try await patch(id: id, body: Edit(title: title, note: note))
    }

    func setDone(id: UUID, isDone: Bool) async throws -> ServerBucketItem {
        try await patch(id: id, body: Done(isDone: isDone))
    }

    private func patch(id: UUID, body: any Encodable) async throws -> ServerBucketItem {
        let rows = try await client.send("PATCH", "/rest/v1/bucket_items",
                                         query: [.init(name: "id", value: "eq.\(id.uuidString.lowercased())"),
                                                 .init(name: "select", value: Self.columns)],
                                         body: body, headers: Self.returning, as: [ServerBucketItem].self)
        guard let row = rows.first else { throw SharedListError.map("NOT_FOUND") }
        return row
    }

    private struct DeleteParams: Encodable { let pKind: String; let pId: UUID }

    func delete(id: UUID) async throws {
        let env = try await client.rpc("delete_shared_item", params: DeleteParams(pKind: "bucket", pId: id), as: SharedDeleteEnvelope.self)
        guard env.ok || env.code == "NOT_FOUND" else { throw SharedListError.map(env.code) }
    }
}
