import Foundation

nonisolated struct ServerMemoryMedia: Decodable, Equatable, Sendable {
    let mediaPath: String
    let position: Int
}

/// A `memories` row with its embedded `memory_media` rows.
nonisolated struct ServerMemory: Decodable, Equatable, Sendable {
    let id: UUID
    let title: String
    let note: String
    let memoryDate: String          // yyyy-MM-dd (date column)
    let createdBy: UUID
    let createdAt: Date
    let memoryMedia: [ServerMemoryMedia]?
}

/// Request shapes (all via client.send / client.rpc):
/// - GET   /rest/v1/memories?select=id,title,note,memory_date,created_by,created_at,memory_media(media_path,position)&deleted_at=is.null&order=memory_date.desc,created_at.desc&limit=500
/// - POST  /rest/v1/memories            {couple_id,title,note,memory_date}  (created_by is stamped by the server default; Prefer: return=representation)
/// - POST  /rest/v1/memory_media        {memory_id,couple_id,media_path,media_mime,media_size,width,height,position}
/// - PATCH /rest/v1/memories?id=eq.<id> {title,note,memory_date}  (creator only; an RLS-rejected PATCH returns [] -> FORBIDDEN)
/// - RPC   delete_memory {p_id}         (creator only; {ok, code?})
final class MemoryRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let columns = "id,title,note,memory_date,created_by,created_at,memory_media(media_path,position)"
    private static let returning = ["Prefer": "return=representation"]

    static var forbidden: AppError { AppError(code: "FORBIDDEN", message: L("Only the person who added this memory can change it.")) }
    static var notFound: AppError { AppError(code: "NOT_FOUND", message: L("That memory no longer exists. Pull to refresh.")) }

    func fetch() async throws -> [ServerMemory] {
        try await client.send("GET", "/rest/v1/memories", query: [
            .init(name: "select", value: Self.columns),
            .init(name: "deleted_at", value: "is.null"),
            .init(name: "order", value: "memory_date.desc,created_at.desc"),
            .init(name: "limit", value: "500")
        ], as: [ServerMemory].self)
    }

    private struct NewMemory: Encodable { let coupleId: UUID; let title: String; let note: String; let memoryDate: String }

    func add(coupleID: UUID, title: String, note: String, date: Date) async throws -> ServerMemory {
        let rows = try await client.send("POST", "/rest/v1/memories",
                                         query: [.init(name: "select", value: Self.columns)],
                                         body: NewMemory(coupleId: coupleID, title: title, note: note, memoryDate: ServerDate.dayString(date)),
                                         headers: Self.returning, as: [ServerMemory].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    private struct NewMedia: Encodable {
        let memoryId: UUID; let coupleId: UUID; let mediaPath: String; let mediaMime: String
        let mediaSize: Int64; let width: Int?; let height: Int?; let position: Int
    }

    func attachMedia(memoryID: UUID, coupleID: UUID, path: String, mime: String, size: Int64, width: Int?, height: Int?) async throws {
        _ = try await client.send("POST", "/rest/v1/memory_media", body: NewMedia(
            memoryId: memoryID, coupleId: coupleID, mediaPath: path, mediaMime: mime, mediaSize: size,
            width: width, height: height, position: 0))
    }

    private struct Edit: Encodable { let title: String; let note: String; let memoryDate: String }

    func update(id: UUID, title: String, note: String, date: Date) async throws {
        let rows = try await client.send("PATCH", "/rest/v1/memories",
                                         query: [.init(name: "id", value: "eq.\(id.uuidString.lowercased())"),
                                                 .init(name: "select", value: "id")],
                                         body: Edit(title: title, note: note, memoryDate: ServerDate.dayString(date)),
                                         headers: Self.returning, as: [IDRow].self)
        if rows.isEmpty { throw Self.forbidden }
    }
    private struct IDRow: Decodable { let id: UUID }

    private struct DeleteParams: Encodable { let pId: UUID }
    private struct Envelope: Decodable { let ok: Bool; let code: String? }

    func delete(id: UUID) async throws {
        let env = try await client.rpc("delete_memory", params: DeleteParams(pId: id), as: Envelope.self)
        if env.ok { return }
        switch env.code {
        case "NOT_FOUND": throw Self.notFound
        case "AUTH_REQUIRED": throw AppError.unauthorized
        default: throw AppError.generic
        }
    }
}
