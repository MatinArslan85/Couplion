import Foundation

nonisolated enum MediaKind: String, Sendable { case image, video, voice }

/// Server-enforced limits (migration 0004_chat_media.sql), mirrored client-side for early, calm errors.
nonisolated enum MediaLimits {
    static let imageMaxBytes: Int64 = 10 * 1024 * 1024
    static let voiceMaxBytes: Int64 = 10 * 1024 * 1024
    static let videoMaxBytes: Int64 = 50 * 1024 * 1024
    static let voiceMaxSeconds: TimeInterval = 300
    static let videoMaxSeconds: TimeInterval = 120
    static let minSeconds: TimeInterval = 0.5
    static let imageLongestSide: CGFloat = 2048
    static let thumbnailLongestSide: CGFloat = 400
    static let maxAttachmentsPerPick = 5
}

/// A file that has been processed (metadata stripped, size-checked) and is ready to upload.
nonisolated struct PreparedMedia: Equatable, Sendable {
    let kind: MediaKind
    let fileURL: URL
    let mime: String
    let fileExtension: String
    let size: Int64
    let durationMs: Int?
    let width: Int?
    let height: Int?
    let thumbnailURL: URL?

    /// Removes the temporary files (call when the message is discarded or the chat is reset).
    func deleteFiles() {
        try? FileManager.default.removeItem(at: fileURL)
        if let thumbnailURL { try? FileManager.default.removeItem(at: thumbnailURL) }
    }
}

extension AppError {
    nonisolated static var mediaUnreadable: AppError { AppError(code: "MEDIA_UNREADABLE", message: L("We couldn't read that file. Try choosing a different one.")) }
    nonisolated static var imageTooLarge: AppError { AppError(code: "MEDIA_TOO_LARGE", message: L("That photo is too large to send. Try a different one.")) }
    nonisolated static var videoTooLarge: AppError { AppError(code: "MEDIA_TOO_LARGE", message: L("Video is too large — try a shorter clip")) }
    nonisolated static var videoTooLong: AppError { AppError(code: "MEDIA_TOO_LONG", message: L("Videos can be up to 2 minutes. Try a shorter clip.")) }
    nonisolated static var mediaTooShort: AppError { AppError(code: "MEDIA_TOO_SHORT", message: L("That was too short to send. Try again.")) }
    nonisolated static var voiceTooLarge: AppError { AppError(code: "MEDIA_TOO_LARGE", message: L("That voice message is too large to send. Try a shorter one.")) }
    nonisolated static var mediaFailed: AppError { AppError(code: "MEDIA_FAILED", message: L("We couldn't prepare that file. Please try again.")) }
    nonisolated static var uploadFailed: AppError { AppError(code: "UPLOAD_FAILED", message: L("The upload didn't go through. Check your connection and retry.")) }
    nonisolated static var mediaForbidden: AppError { AppError(code: "MEDIA_FORBIDDEN", message: L("You can't send files right now. Check that you're still paired.")) }
}
