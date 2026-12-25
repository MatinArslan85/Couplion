import AVFoundation
import Foundation
import Observation

/// Plays one voice note at a time. Starting another stops the first; `stop()` is called when the chat is left.
@Observable
final class AudioPlaybackCoordinator {
    /// The message currently loaded (playing or paused).
    private(set) var currentID: UUID?
    private(set) var isPlaying = false
    /// Message whose file is being fetched.
    private(set) var loadingID: UUID?
    /// 0...1 for `currentID`.
    private(set) var progress: Double = 0
    private(set) var rate: Float = 1
    private(set) var errorMessage: String?

    static let rates: [Float] = [1, 1.5, 2]

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?

    func isCurrent(_ id: UUID) -> Bool { currentID == id }

    /// Tap on a voice note: play, pause or resume. `load` supplies the local file (downloading if needed).
    func toggle(id: UUID, load: @escaping () async throws -> URL) {
        errorMessage = nil
        if currentID == id, let player {
            if isPlaying { player.pause(); isPlaying = false; ticker?.cancel() }
            else { resume() }
            return
        }
        stop()
        loadingID = id
        loadTask = Task { [weak self] in
            do {
                let url = try await load()
                try Task.checkCancellation()
                self?.begin(id: id, url: url)
            } catch is CancellationError {
            } catch {
                self?.loadingID = nil
                self?.errorMessage = L("Couldn't load that voice message. Tap to try again.")
            }
        }
    }

    func cycleRate() {
        let i = Self.rates.firstIndex(of: rate) ?? 0
        rate = Self.rates[(i + 1) % Self.rates.count]
        if let player, isPlaying { player.rate = rate }
    }

    func stop() {
        loadTask?.cancel(); loadTask = nil
        ticker?.cancel(); ticker = nil
        player?.stop(); player = nil
        if let o = interruptionObserver { NotificationCenter.default.removeObserver(o); interruptionObserver = nil }
        let wasActive = currentID != nil
        currentID = nil; loadingID = nil; isPlaying = false; progress = 0
        if wasActive { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }

    // MARK: Private

    private func begin(id: UUID, url: URL) {
        loadingID = nil
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            let p = try AVAudioPlayer(contentsOf: url)
            p.enableRate = true
            p.rate = rate
            guard p.prepareToPlay(), p.play() else { throw AppError.mediaFailed }
            player = p; currentID = id; isPlaying = true; progress = 0
            observeInterruptions()
            startTicker()
        } catch {
            errorMessage = L("Couldn't play that voice message.")
            stop()
        }
    }

    private func resume() {
        guard let player else { return }
        player.rate = rate
        if player.play() { isPlaying = true; startTicker() }
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, !Task.isCancelled, let p = self.player else { return }
                if p.isPlaying {
                    self.progress = p.duration > 0 ? min(1, p.currentTime / p.duration) : 0
                } else if self.isPlaying {
                    self.stop()      // reached the end
                    return
                }
            }
        }
    }

    private func observeInterruptions() {
        if let o = interruptionObserver { NotificationCenter.default.removeObserver(o) }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self, raw == AVAudioSession.InterruptionType.began.rawValue, self.isPlaying else { return }
                self.player?.pause(); self.isPlaying = false; self.ticker?.cancel()
            }
        }
    }
}
