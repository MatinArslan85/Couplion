import ImageIO
import SwiftUI
import UIKit

// MARK: - Helpers

enum MediaFormat {
    /// m:ss
    static func duration(_ t: TimeInterval) -> String {
        let s = max(0, Int(t.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
    /// Spoken form for VoiceOver, e.g. "12 seconds".
    static func spokenDuration(_ t: TimeInterval) -> String {
        let s = max(0, Int(t.rounded()))
        if s < 60 { return L("%lld seconds", s) }
        return L("%lld minutes %lld seconds", s / 60, s % 60)
    }
}

/// Decodes a downsampled image so large photos never sit fully decoded in memory.
nonisolated enum ImageDownsampler {
    static func load(url: URL, maxPixel: CGFloat) async -> UIImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }
}

private enum ImageMemoryCache {
    static let cache: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.countLimit = 120; return c }()
}

/// Loads an image from a local file or from the private bucket (lazily, with a placeholder and a retry on failure).
struct MediaImageView: View {
    enum Source: Hashable { case file(URL), stored(String) }

    let source: Source?
    var maxPixel: CGFloat = 800
    var contentMode: ContentMode = .fill

    @Environment(SessionStore.self) private var session
    @State private var image: UIImage?
    @State private var failed = false
    @State private var attempt = 0

    private struct LoadKey: Hashable { let source: Source?; let attempt: Int }

    var body: some View {
        ZStack {
            AppColor.softBeige
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode)
            } else if failed {
                Button { failed = false; attempt += 1 } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                        Text("Tap to retry").appText(.labelMd, color: AppColor.onSurfaceVariant)
                    }
                    .foregroundStyle(AppColor.onSurfaceVariant)
                    .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Couldn't load. Retry")
            } else if source != nil {
                ProgressView().tint(AppColor.mutedRose)
            } else {
                Image(systemName: "photo").foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
            }
        }
        .task(id: LoadKey(source: source, attempt: attempt)) { await load() }
    }

    private func load() async {
        guard let source else { return }
        let key: String
        switch source {
        case .file(let u): key = "f:\(u.lastPathComponent):\(Int(maxPixel))"
        case .stored(let p): key = "s:\(p):\(Int(maxPixel))"
        }
        if let hit = ImageMemoryCache.cache.object(forKey: key as NSString) { image = hit; return }
        do {
            let url: URL
            switch source {
            case .file(let u): url = u
            case .stored(let p): url = try await session.media.localFile(for: p)
            }
            guard let img = await ImageDownsampler.load(url: url, maxPixel: maxPixel) else { throw AppError.mediaUnreadable }
            ImageMemoryCache.cache.setObject(img, forKey: key as NSString)
            image = img
        } catch is CancellationError {
        } catch {
            failed = true
        }
    }
}

// MARK: - Photo / video bubble

struct VisualMediaBubble: View {
    let message: ChatMessage
    let senderName: String
    let timeText: String
    let onOpen: () -> Void

    private static let maxWidth: CGFloat = 260

    private var media: ChatMedia { message.media ?? ChatMedia() }
    private var isVideo: Bool { message.kind == .video }
    private var canOpen: Bool { message.state == .sent && !message.isPreparing }

    private var source: MediaImageView.Source? {
        if let t = media.localThumbnail { return .file(t) }
        if let f = media.localFile, !isVideo { return .file(f) }
        if let t = media.thumbnailPath { return .stored(t) }
        if !isVideo, let p = media.path { return .stored(p) }
        return nil
    }

    private var label: String {
        if isVideo { return L("Video from %@, %@, %@, play", senderName, timeText, MediaFormat.spokenDuration(media.duration)) }
        return L("Photo from %@, %@", senderName, timeText)
    }

    var body: some View {
        Color.clear
            .aspectRatio(media.aspectRatio, contentMode: .fit)
            .overlay {
                MediaImageView(source: source, maxPixel: 800)
                    .accessibilityHidden(true)
            }
            .overlay { Button(action: onOpen) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain).disabled(!canOpen)
                .accessibilityLabel(label)
                .accessibilityHint(canOpen ? (isVideo ? L("Opens the video") : L("Opens the photo full screen")) : "") }
            .overlay { stateOverlay.allowsHitTesting(false) }
            .overlay(alignment: .bottomTrailing) {
                if isVideo && media.durationMs != nil {
                    Text(MediaFormat.duration(media.duration))
                        .appText(.labelMd, color: .white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.black.opacity(0.55), in: Capsule())
                        .padding(8)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: Self.maxWidth)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).stroke(AppColor.ghostBorder)
                if message.state == .failed {
                    RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
                        .stroke(AppColor.error, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
            .shadowLevel1()
    }

    @ViewBuilder private var stateOverlay: some View {
        if message.isPreparing {
            VStack(spacing: 6) {
                ProgressView().tint(.white)
                Text("Preparing…").appText(.labelMd, color: .white)
            }
            .padding(12).background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else if message.state == .sending {
            ZStack {
                Circle().stroke(.white.opacity(0.35), lineWidth: 4)
                Circle().trim(from: 0, to: max(0.03, message.uploadProgress))
                    .stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
            }
            .frame(width: 44, height: 44)
            .padding(10).background(.black.opacity(0.35), in: Circle())
        } else if message.state == .failed {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 26)).foregroundStyle(.white)
                .padding(12).background(.black.opacity(0.45), in: Circle())
        } else if isVideo {
            Image(systemName: "play.fill").font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 52, height: 52).background(.black.opacity(0.5), in: Circle())
        }
    }
}

// MARK: - Voice bubble

struct VoiceMessageView: View {
    let message: ChatMessage
    let audio: AudioPlaybackCoordinator

    @Environment(SessionStore.self) private var session

    private var media: ChatMedia { message.media ?? ChatMedia() }
    private var isCurrent: Bool { audio.isCurrent(message.id) }
    private var isPlaying: Bool { isCurrent && audio.isPlaying }
    private var isLoading: Bool { audio.loadingID == message.id }
    private var tint: Color { message.isOwn ? .white : AppColor.primaryContainer }
    private var canPlay: Bool { message.state == .sent && !message.isPreparing }

    private var bars: [CGFloat] {
        // Decorative pseudo-waveform derived from the message id (the real waveform is not stored).
        var seed = Int(message.id.uuid.0) &+ Int(message.id.uuid.5) &* 31 &+ Int(message.id.uuid.11)
        return (0..<26).map { _ in
            seed = (seed &* 1103515245 &+ 12345) & 0x7fffffff
            return 0.25 + CGFloat(seed % 100) / 100 * 0.75
        }
    }

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            Button(action: toggle) {
                ZStack {
                    Circle().fill(tint.opacity(message.isOwn ? 0.22 : 0.12))
                    if isLoading { ProgressView().tint(tint) }
                    else { Image(systemName: isPlaying ? "pause.fill" : "play.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(tint) }
                }
                .frame(width: 44, height: 44)
            }
            .disabled(!canPlay)
            .accessibilityLabel(isPlaying ? L("Voice message, %@, pause", MediaFormat.duration(media.duration)) : L("Voice message, %@, play", MediaFormat.duration(media.duration)))

            HStack(spacing: 2) {
                let progress = isCurrent ? audio.progress : 0
                ForEach(Array(bars.enumerated()), id: \.offset) { i, h in
                    Capsule()
                        .fill(tint.opacity(Double(i) / Double(bars.count) < progress ? 1 : 0.35))
                        .frame(width: 3, height: 26 * h)
                }
            }
            .frame(height: 28)
            .accessibilityHidden(true)

            Text(MediaFormat.duration(media.duration))
                .appText(.labelMd, color: tint)
                .monospacedDigit()
                .accessibilityHidden(true)

            Button { audio.cycleRate() } label: {
                Text(audio.rate == 1 ? "1x" : (audio.rate == 1.5 ? "1.5x" : "2x"))
                    .appText(.labelMd, color: tint)
                    .frame(minWidth: 36, minHeight: 44)
            }
            .accessibilityLabel(L("Playback speed %@", audio.rate == 1 ? "1x" : (audio.rate == 1.5 ? "1.5x" : "2x")))
            .accessibilityHint("Changes the speed of voice messages")
        }
    }

    private func toggle() {
        let m = media
        let service = session.media
        audio.toggle(id: message.id) {
            if let f = m.localFile, FileManager.default.fileExists(atPath: f.path) { return f }
            guard let p = m.path else { throw AppError.mediaUnreadable }
            return try await service.localFile(for: p)
        }
    }
}

// MARK: - Previews (generated demo data, no bundled media)

#Preview("Media bubbles") {
    let s = SessionStore()
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("preview-photo.jpg")
    let img = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 300)).image { ctx in
        UIColor(red: 0.73, green: 0.47, blue: 0.53, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
    }
    try? img.jpegData(compressionQuality: 0.7)?.write(to: tmp)
    let photo = ChatMessage(text: "Look at this sunset", isOwn: false, kind: .image,
                            media: ChatMedia(width: 400, height: 300, localFile: tmp))
    let video = ChatMessage(text: "", isOwn: true, state: .sending, kind: .video,
                            media: ChatMedia(durationMs: 14_000, width: 300, height: 400, localThumbnail: tmp), uploadProgress: 0.4)
    let voice = ChatMessage(text: "", isOwn: false, kind: .voice, media: ChatMedia(durationMs: 12_000))
    return VStack(spacing: 12) {
        VisualMediaBubble(message: photo, senderName: "Liam", timeText: "9:41 AM") {}
        VisualMediaBubble(message: video, senderName: "You", timeText: "9:42 AM") {}
        VoiceMessageView(message: voice, audio: AudioPlaybackCoordinator())
            .padding(10).background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: AppRadius.card))
    }
    .padding().environment(s)
}
