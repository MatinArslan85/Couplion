import AVFoundation
import CoreTransferable
import Foundation
import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Prepares picked/recorded media for upload. Everything here runs off the main actor.
///
/// Privacy: images are re-encoded from decoded pixels WITHOUT copying source properties, so EXIF, GPS,
/// TIFF, IPTC and maker-note data never leave the device. Videos are exported with the
/// "for sharing" metadata filter (drops location and other privacy-sensitive items).
nonisolated enum MediaProcessing {

    private static func tempURL(_ ext: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("chatmedia-\(UUID().uuidString).\(ext)")
    }

    // MARK: Images

    static func prepareImage(data: Data) throws -> PreparedMedia {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(src) > 0 else {
            throw AppError.mediaUnreadable
        }
        guard let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue, w > 0, h > 0 else {
            throw AppError.mediaUnreadable
        }
        let longest = CGFloat(max(w, h))
        guard let main = thumbnail(src, maxPixel: min(longest, MediaLimits.imageLongestSide)) else { throw AppError.mediaUnreadable }

        let fileURL = tempURL("jpg")
        try writeJPEG(main, to: fileURL, quality: 0.8)
        let size = fileSize(fileURL)
        guard size > 0, size <= MediaLimits.imageMaxBytes else {
            try? FileManager.default.removeItem(at: fileURL)
            throw AppError.imageTooLarge
        }
        var thumbURL: URL?
        if let thumb = thumbnail(src, maxPixel: min(longest, MediaLimits.thumbnailLongestSide)) {
            let t = tempURL("jpg")
            if (try? writeJPEG(thumb, to: t, quality: 0.7)) != nil { thumbURL = t }
        }
        return PreparedMedia(kind: .image, fileURL: fileURL, mime: "image/jpeg", fileExtension: "jpg", size: size,
                             durationMs: nil, width: main.width, height: main.height, thumbnailURL: thumbURL)
    }

    /// Decodes with the EXIF orientation applied and downscales so the longest side is `maxPixel`.
    private static func thumbnail(_ src: CGImageSource, maxPixel: CGFloat) -> CGImage? {
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    /// Writes ONLY the pixels and a compression quality: no source properties are passed on.
    private static func writeJPEG(_ image: CGImage, to url: URL, quality: CGFloat) throws {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw AppError.mediaFailed
        }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw AppError.mediaFailed }
    }

    // MARK: Video

    static func prepareVideo(at sourceURL: URL) async throws -> PreparedMedia {
        let asset = AVURLAsset(url: sourceURL)
        let seconds: Double
        do { seconds = try await asset.load(.duration).seconds } catch { throw AppError.mediaUnreadable }
        guard seconds.isFinite, seconds >= MediaLimits.minSeconds else { throw AppError.mediaTooShort }
        guard seconds <= MediaLimits.videoMaxSeconds + 0.25 else { throw AppError.videoTooLong }

        guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1280x720) else {
            throw AppError.mediaFailed
        }
        let out = tempURL("mp4")
        exporter.shouldOptimizeForNetworkUse = true
        exporter.metadataItemFilter = AVMetadataItemFilter.forSharing()
        do { try await exporter.export(to: out, as: .mp4) }
        catch is CancellationError { try? FileManager.default.removeItem(at: out); throw CancellationError() }
        catch { try? FileManager.default.removeItem(at: out); throw AppError.mediaFailed }

        let size = fileSize(out)
        guard size > 0 else { throw AppError.mediaFailed }
        guard size <= MediaLimits.videoMaxBytes else {
            try? FileManager.default.removeItem(at: out)
            throw AppError.videoTooLarge
        }

        let outAsset = AVURLAsset(url: out)
        var width: Int?, height: Int?
        if let track = try? await outAsset.loadTracks(withMediaType: .video).first,
           let props = try? await track.load(.naturalSize, .preferredTransform) {
            let s = props.0.applying(props.1)
            width = Int(abs(s.width).rounded()); height = Int(abs(s.height).rounded())
        }
        var thumbURL: URL?
        let gen = AVAssetImageGenerator(asset: outAsset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: MediaLimits.thumbnailLongestSide, height: MediaLimits.thumbnailLongestSide)
        if let result = try? await gen.image(at: CMTime(seconds: min(0.5, seconds / 2), preferredTimescale: 600)) {
            let cg = result.image
            let t = tempURL("jpg")
            if (try? writeJPEG(cg, to: t, quality: 0.7)) != nil { thumbURL = t }
        }
        return PreparedMedia(kind: .video, fileURL: out, mime: "video/mp4", fileExtension: "mp4", size: size,
                             durationMs: Int((seconds * 1000).rounded()), width: width, height: height, thumbnailURL: thumbURL)
    }

    // MARK: Voice

    static func prepareVoice(at url: URL, duration: TimeInterval) throws -> PreparedMedia {
        guard duration >= MediaLimits.minSeconds else {
            try? FileManager.default.removeItem(at: url)
            throw AppError.mediaTooShort
        }
        let size = fileSize(url)
        guard size > 0 else { throw AppError.mediaFailed }
        guard size <= MediaLimits.voiceMaxBytes else { throw AppError.voiceTooLarge }
        let ms = min(Int((duration * 1000).rounded()), Int(MediaLimits.voiceMaxSeconds * 1000))
        return PreparedMedia(kind: .voice, fileURL: url, mime: "audio/mp4", fileExtension: "m4a", size: size,
                             durationMs: ms, width: nil, height: nil, thumbnailURL: nil)
    }

    static func fileSize(_ url: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: url.path)[.size]) as? NSNumber)?.int64Value ?? 0
    }
}

// MARK: - Photos picker loading

/// Copies a picked movie into our temp folder (the picker's file is deleted after the closure returns).
nonisolated struct PickedMovie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent("picked-\(UUID().uuidString).\(ext)")
            try FileManager.default.copyItem(at: received.file, to: dest)
            return PickedMovie(url: dest)
        }
    }
}

enum PickedMediaLoader {
    static func isVideo(_ item: PhotosPickerItem) -> Bool {
        item.supportedContentTypes.contains { $0.conforms(to: .movie) }
    }

    /// Loads and processes a picked item. Throws a calm `AppError`.
    static func prepare(_ item: PhotosPickerItem) async throws -> PreparedMedia {
        if isVideo(item) {
            guard let movie = try? await item.loadTransferable(type: PickedMovie.self) else { throw AppError.mediaUnreadable }
            defer { try? FileManager.default.removeItem(at: movie.url) }
            return try await MediaProcessing.prepareVideo(at: movie.url)
        }
        guard let data = try? await item.loadTransferable(type: Data.self) else { throw AppError.mediaUnreadable }
        // Decoding/re-encoding is CPU heavy: keep it off the main actor.
        return try await Task.detached(priority: .userInitiated) { try MediaProcessing.prepareImage(data: data) }.value
    }
}
