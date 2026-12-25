import AVFoundation
import AVKit
import SwiftUI

/// What the full-screen viewer shows.
struct MediaViewerItem: Identifiable {
    let id: UUID
    let kind: ChatMessageKind
    let media: ChatMedia
    let title: String          // e.g. "Photo from Liam, 9:41 AM"
}

struct MediaViewerScreen: View {
    let item: MediaViewerItem
    var body: some View {
        if item.kind == .video { VideoViewerScreen(item: item) } else { ImageViewerScreen(item: item) }
    }
}

private struct CloseButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 44, height: 44).background(.black.opacity(0.5), in: Circle())
        }
        .padding(AppSpacing.md)
        .accessibilityLabel("Close")
    }
}

// MARK: Photo (pinch to zoom, drag when zoomed, double-tap to toggle)

struct ImageViewerScreen: View {
    let item: MediaViewerItem
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @State private var image: UIImage?
    @State private var failed = false
    @State private var attempt = 0
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image {
                Image(uiImage: image)
                    .resizable().scaledToFit()
                    .scaleEffect(scale).offset(offset)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { scale = min(max(lastScale * $0.magnification, 1), 5) }
                            .onEnded { _ in
                                lastScale = scale
                                if scale <= 1 { withAnimation { offset = .zero }; lastOffset = .zero }
                            }
                            .simultaneously(with:
                                DragGesture()
                                    .onChanged { if scale > 1 { offset = CGSize(width: lastOffset.width + $0.translation.width, height: lastOffset.height + $0.translation.height) } }
                                    .onEnded { _ in lastOffset = offset }
                            )
                    )
                    .onTapGesture(count: 2) {
                        withAnimation { if scale > 1 { scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero } else { scale = 2.5; lastScale = 2.5 } }
                    }
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(.isImage)
            } else if failed {
                VStack(spacing: AppSpacing.md) {
                    Text("Couldn't load this photo").appText(.bodyMd, color: .white)
                    Button("Retry") { failed = false; attempt += 1 }
                        .buttonStyle(.borderedProminent).tint(AppColor.primaryContainer)
                }
            } else {
                ProgressView().tint(.white)
            }
        }
        .overlay(alignment: .topTrailing) { CloseButton { dismiss() } }
        .task(id: attempt) { await load() }
        .accessibilityAction(.escape) { dismiss() }
    }

    private func load() async {
        do {
            let url: URL
            if let f = item.media.localFile, FileManager.default.fileExists(atPath: f.path) { url = f }
            else if let p = item.media.path { url = try await session.media.localFile(for: p) }
            else { throw AppError.mediaUnreadable }
            guard let img = await ImageDownsampler.load(url: url, maxPixel: 3000) else { throw AppError.mediaUnreadable }
            image = img
        } catch is CancellationError {
        } catch { failed = true }
    }
}

// MARK: Video

struct VideoViewerScreen: View {
    let item: MediaViewerItem
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @State private var player: AVPlayer?
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let player {
                VideoPlayer(player: player).ignoresSafeArea().accessibilityLabel(item.title)
            } else if failed {
                VStack(spacing: AppSpacing.md) {
                    Text("Couldn't load this video").appText(.bodyMd, color: .white)
                    Button("Retry") { failed = false; attempt += 1 }
                        .buttonStyle(.borderedProminent).tint(AppColor.primaryContainer)
                }
            } else {
                ProgressView().tint(.white)
            }
        }
        .overlay(alignment: .topTrailing) { CloseButton { dismiss() } }
        .task(id: attempt) { await load() }
        .onDisappear {
            player?.pause(); player = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        .accessibilityAction(.escape) { dismiss() }
    }

    private func load() async {
        do {
            let url: URL
            if let f = item.media.localFile, FileManager.default.fileExists(atPath: f.path) { url = f }
            else if let p = item.media.path { url = try await session.media.signedURL(for: p) }
            else { throw AppError.mediaUnreadable }
            let s = AVAudioSession.sharedInstance()
            try? s.setCategory(.playback, mode: .moviePlayback)
            try? s.setActive(true)
            let p = AVPlayer(url: url)
            player = p
            p.play()
        } catch is CancellationError {
        } catch { failed = true }
    }
}
