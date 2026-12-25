import Foundation

/// A message row as stored on the server (couple-scoped, RLS-protected).
nonisolated struct ServerMessage: Equatable, Sendable, Identifiable {
    let id: UUID
    let coupleID: UUID
    let senderID: UUID
    /// Text body, or the caption for media (may be nil for media).
    let body: String?
    let clientMessageID: UUID
    let createdAt: Date
    /// Full-precision timestamp, normalised for use as a PostgREST filter value (Postgres has microseconds).
    let createdAtCursor: String
    /// 'text' | 'image' | 'video' | 'voice'. Unknown values are kept verbatim and shown as unsupported.
    let kind: String
    let mediaPath: String?
    let mediaMime: String?
    let mediaSize: Int64?
    let mediaDurationMs: Int?
    let mediaWidth: Int?
    let mediaHeight: Int?
    let thumbnailPath: String?

    /// Parses a PostgREST row or a Realtime `record` object. Returns nil for malformed rows.
    init?(json: [String: Any]) {
        guard let id = (json["id"] as? String).flatMap(UUID.init(uuidString:)),
              let couple = (json["couple_id"] as? String).flatMap(UUID.init(uuidString:)),
              let sender = (json["sender_id"] as? String).flatMap(UUID.init(uuidString:)),
              let cid = (json["client_message_id"] as? String).flatMap(UUID.init(uuidString:)),
              let raw = json["created_at"] as? String else { return nil }
        // Rows from before migration 0004 have no `kind`; they are text.
        let kind = (json["kind"] as? String) ?? "text"
        let body = json["body"] as? String
        if kind == "text" && body == nil { return nil }
        let cursor = Self.normalizedCursor(raw)
        guard let date = ServerDate.parse(cursor) else { return nil }
        self.id = id; coupleID = couple; senderID = sender; self.body = body; self.kind = kind
        clientMessageID = cid; createdAt = date; createdAtCursor = cursor
        mediaPath = json["media_path"] as? String
        mediaMime = json["media_mime"] as? String
        mediaSize = Self.int64(json["media_size"])
        mediaDurationMs = Self.int64(json["media_duration_ms"]).map(Int.init)
        mediaWidth = Self.int64(json["media_width"]).map(Int.init)
        mediaHeight = Self.int64(json["media_height"]).map(Int.init)
        thumbnailPath = json["thumbnail_path"] as? String
    }

    init(id: UUID, coupleID: UUID, senderID: UUID, body: String?, clientMessageID: UUID, createdAt: Date,
         kind: String = "text", mediaPath: String? = nil, mediaMime: String? = nil, mediaSize: Int64? = nil,
         mediaDurationMs: Int? = nil, mediaWidth: Int? = nil, mediaHeight: Int? = nil, thumbnailPath: String? = nil) {
        self.id = id; self.coupleID = coupleID; self.senderID = senderID; self.body = body
        self.clientMessageID = clientMessageID; self.createdAt = createdAt
        self.kind = kind; self.mediaPath = mediaPath; self.mediaMime = mediaMime; self.mediaSize = mediaSize
        self.mediaDurationMs = mediaDurationMs; self.mediaWidth = mediaWidth; self.mediaHeight = mediaHeight
        self.thumbnailPath = thumbnailPath
        createdAtCursor = ServerMessage.format(createdAt)
    }

    /// JSON numbers may arrive as Int, Double or (from some Realtime paths) String.
    private static func int64(_ v: Any?) -> Int64? {
        if let n = v as? NSNumber { return n.int64Value }
        if let s = v as? String { return Int64(s) }
        return nil
    }

    static func normalizedCursor(_ raw: String) -> String {
        var s = raw
        if let sp = s.firstIndex(of: " ") { s.replaceSubrange(sp...sp, with: "T") }
        if s.hasSuffix("+00:00") { s = String(s.dropLast(6)) + "Z" }
        if s.contains("+") , let d = ServerDate.parse(s) { return format(d) }   // a "+" would be misread in a query string
        return s
    }

    static func format(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: date)
    }
}

nonisolated struct SentMessage: Equatable, Sendable {
    let id: UUID
    let createdAt: Date
}

final class ChatRepository {
    static let maxBodyLength = 4000
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let columns = "id,couple_id,sender_id,body,client_message_id,created_at,kind,media_path,media_mime,media_size,media_duration_ms,media_width,media_height,thumbnail_path"

    /// Newest-first page. `before` is a `created_at` cursor (use `ServerMessage.createdAtCursor` of the oldest known row).
    func fetchMessages(before cursor: String?, limit: Int = 30) async throws -> [ServerMessage] {
        var q: [URLQueryItem] = [
            .init(name: "select", value: Self.columns),
            .init(name: "order", value: "created_at.desc"),
            .init(name: "limit", value: String(min(max(limit, 1), 100)))
        ]
        if let cursor { q.append(.init(name: "created_at", value: "lt.\(cursor)")) }
        return try await load(q)
    }

    /// Oldest-first rows strictly newer than `cursor` (gap fill after a reconnect).
    func fetchMessages(after cursor: String, limit: Int = 100) async throws -> [ServerMessage] {
        try await load([
            .init(name: "select", value: Self.columns),
            .init(name: "order", value: "created_at.asc"),
            .init(name: "limit", value: String(min(max(limit, 1), 200))),
            .init(name: "created_at", value: "gt.\(cursor)")
        ])
    }

    private func load(_ query: [URLQueryItem]) async throws -> [ServerMessage] {
        let data = try await client.send("GET", "/rest/v1/messages", query: query)
        guard let rows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { throw AppError.decoding }
        return rows.compactMap(ServerMessage.init(json:))
    }

    private struct SendParams: Encodable { let pClientMessageId: UUID; let pBody: String }
    private struct SendEnvelope: Decodable {
        let ok: Bool
        let code: String?
        let id: UUID?
        let createdAt: Date?
        let duplicate: Bool?
    }

    /// Idempotent: re-sending the same `clientMessageId` returns the original row (server dedupes).
    func sendMessage(clientMessageId: UUID, body: String) async throws -> SentMessage {
        let text = try Self.validated(body)
        let env = try await client.rpc("send_message", params: SendParams(pClientMessageId: clientMessageId, pBody: text),
                                       as: SendEnvelope.self)
        guard env.ok else { throw Self.error(for: env.code) }
        guard let id = env.id, let at = env.createdAt else { throw AppError.decoding }
        return SentMessage(id: id, createdAt: at)
    }

    private struct MediaParams: Encodable {
        let pClientMessageId: UUID
        let pKind: String
        let pMediaPath: String
        let pMime: String
        let pSize: Int64
        let pDurationMs: Int?
        let pWidth: Int?
        let pHeight: Int?
        let pThumbnailPath: String?
        let pCaption: String?
    }

    /// Registers an already-uploaded object as a chat message. Idempotent on `clientMessageId`.
    func sendMediaMessage(clientMessageId: UUID, kind: MediaKind, mediaPath: String, mime: String, size: Int64,
                          durationMs: Int?, width: Int?, height: Int?, thumbnailPath: String?, caption: String?) async throws -> SentMessage {
        let params = MediaParams(pClientMessageId: clientMessageId, pKind: kind.rawValue, pMediaPath: mediaPath, pMime: mime,
                                 pSize: size, pDurationMs: durationMs, pWidth: width, pHeight: height,
                                 pThumbnailPath: thumbnailPath, pCaption: caption)
        let env = try await client.rpc("send_media_message", params: params, as: SendEnvelope.self)
        guard env.ok else { throw Self.mediaError(for: env.code) }
        guard let id = env.id, let at = env.createdAt else { throw AppError.decoding }
        return SentMessage(id: id, createdAt: at)
    }

    nonisolated static func mediaError(for code: String?) -> AppError {
        if code == "VALIDATION_FAILED" {
            return AppError(code: "VALIDATION_FAILED",
                            message: L("That file can't be sent. Photos and voice messages can be up to 10 MB; videos up to 50 MB and 2 minutes."))
        }
        return error(for: code)
    }

    nonisolated static func validated(_ body: String) throws -> String {
        let t = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw error(for: "VALIDATION_FAILED") }
        guard t.unicodeScalars.count <= maxBodyLength else { throw tooLong }
        return t
    }

    nonisolated static var tooLong: AppError { AppError(code: "VALIDATION_FAILED", message: L("Messages can be up to 4,000 characters. Please shorten it.")) }

    nonisolated static func error(for code: String?) -> AppError {
        let c = code ?? "UNKNOWN"
        let msg: String
        switch c {
        case "AUTH_REQUIRED": msg = L("Please log in to continue.")
        case "VALIDATION_FAILED": msg = L("That message can't be sent. Write something up to 4,000 characters.")
        case "NOT_COUPLE_MEMBER": msg = L("You're not currently paired with anyone.")
        case "RATE_LIMITED": msg = L("You're sending messages very quickly. Try again in a moment.")
        default: return .generic
        }
        return AppError(code: c, message: msg)
    }
}
