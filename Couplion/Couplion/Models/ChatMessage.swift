import Foundation

enum ChatDeliveryState: Equatable { case sending, sent, failed }

enum ChatMessageKind: Equatable { case text, image, video, voice, unsupported }

/// Media attached to a message: server object paths plus (for messages sent from this device) local files.
struct ChatMedia: Equatable {
    var path: String?
    var mime: String?
    var size: Int64?
    var durationMs: Int?
    var width: Int?
    var height: Int?
    var thumbnailPath: String?
    /// Processed local copy (own messages) so the sender never has to re-download.
    var localFile: URL?
    var localThumbnail: URL?

    var duration: TimeInterval { Double(durationMs ?? 0) / 1000 }
    /// width / height, clamped so extreme panoramas or tall screenshots stay readable.
    var aspectRatio: CGFloat {
        guard let w = width, let h = height, w > 0, h > 0 else { return 4.0 / 3.0 }
        return min(max(CGFloat(w) / CGFloat(h), 0.6), 1.8)
    }
}

/// A chat message as shown in the UI. `id` is the client_message_id, which stays stable from the
/// optimistic local bubble through the server echo, so a message can never appear twice.
/// Chat is couple-scoped and protected by RLS; it is NOT end-to-end encrypted.
struct ChatMessage: Identifiable, Equatable {
    let id: UUID                 // == client_message_id
    var serverID: UUID?
    /// Text body, or the caption for media ("" when there is none).
    var text: String
    var date: Date
    /// Server `created_at` cursor; nil while the message is only local.
    var cursor: String?
    let isOwn: Bool
    var state: ChatDeliveryState
    var kind: ChatMessageKind
    var media: ChatMedia?
    /// 0...1 while an own media message uploads.
    var uploadProgress: Double
    /// Own media message still being processed (resized / exported) before upload.
    var isPreparing: Bool

    init(id: UUID = UUID(), serverID: UUID? = nil, text: String, date: Date = .now, cursor: String? = nil,
         isOwn: Bool, state: ChatDeliveryState = .sent, kind: ChatMessageKind = .text, media: ChatMedia? = nil,
         uploadProgress: Double = 0, isPreparing: Bool = false) {
        self.id = id; self.serverID = serverID; self.text = text; self.date = date
        self.cursor = cursor; self.isOwn = isOwn; self.state = state
        self.kind = kind; self.media = media; self.uploadProgress = uploadProgress; self.isPreparing = isPreparing
    }

    init(server m: ServerMessage, myUserID: String?) {
        let kind: ChatMessageKind
        switch m.kind {
        case "text": kind = .text
        case "image": kind = m.mediaPath == nil ? .unsupported : .image
        case "video": kind = m.mediaPath == nil ? .unsupported : .video
        case "voice": kind = m.mediaPath == nil ? .unsupported : .voice
        default: kind = .unsupported
        }
        let media: ChatMedia? = (kind == .text || kind == .unsupported) ? nil : ChatMedia(
            path: m.mediaPath, mime: m.mediaMime, size: m.mediaSize, durationMs: m.mediaDurationMs,
            width: m.mediaWidth, height: m.mediaHeight, thumbnailPath: m.thumbnailPath)
        self.init(id: m.clientMessageID, serverID: m.id, text: m.body ?? "", date: m.createdAt, cursor: m.createdAtCursor,
                  isOwn: m.senderID.uuidString.lowercased() == myUserID?.lowercased(), state: .sent, kind: kind, media: media)
    }

    /// Short description used for VoiceOver and notifications-free summaries.
    var isMedia: Bool { kind == .image || kind == .video || kind == .voice }
}
