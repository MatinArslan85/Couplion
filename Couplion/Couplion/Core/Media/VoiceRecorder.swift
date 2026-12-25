import AVFoundation
import Foundation
import Observation

/// A finished recording on disk (temporary file).
struct RecordedVoice: Equatable {
    let url: URL
    let duration: TimeInterval
}

/// Records AAC m4a (44.1 kHz, mono, 64 kbps) with live metering. Max 5 minutes.
/// The audio session is activated only while recording and deactivated afterwards.
@Observable
final class VoiceRecorder: NSObject, AVAudioRecorderDelegate {
    enum State: Equatable { case idle, requestingPermission, recording }

    private(set) var state: State = .idle
    private(set) var elapsed: TimeInterval = 0
    /// Most recent normalised input levels (0...1), oldest first.
    private(set) var levels: [Float] = []
    /// Microphone permission was refused; the UI offers an "Open Settings" action.
    private(set) var permissionDenied = false
    private(set) var errorMessage: String?
    /// A recording ended without the user tapping send (max length reached or an interruption). The owner decides what to do.
    @ObservationIgnored var onAutoStop: ((RecordedVoice) -> Void)?

    static let maxDuration = MediaLimits.voiceMaxSeconds
    static let levelCount = 32

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var fileURL: URL?
    @ObservationIgnored private var meterTask: Task<Void, Never>?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?

    var isRecording: Bool { state == .recording }

    // MARK: Control

    func start() async {
        guard state == .idle else { return }
        errorMessage = nil
        state = .requestingPermission
        let granted = await Self.requestPermission()
        guard state == .requestingPermission else { return }
        guard granted else { state = .idle; permissionDenied = true; return }
        permissionDenied = false

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("voice-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 64_000,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.delegate = self
            rec.isMeteringEnabled = true
            guard rec.prepareToRecord(), rec.record(forDuration: Self.maxDuration) else { throw AppError.mediaFailed }
            recorder = rec; fileURL = url
            elapsed = 0; levels = []
            state = .recording
            observeInterruptions()
            startMetering()
        } catch {
            teardown(deleteFile: true)
            errorMessage = L("Couldn't start recording. Please try again.")
        }
    }

    /// Stops and returns the recording (nil if there is none).
    func stop() -> RecordedVoice? {
        guard state == .recording, let rec = recorder, let url = fileURL else { return nil }
        let duration = max(rec.currentTime, elapsed)
        rec.stop()
        teardown(deleteFile: false)
        return RecordedVoice(url: url, duration: duration)
    }

    func cancel() {
        if state == .requestingPermission { state = .idle; return }
        recorder?.stop()
        teardown(deleteFile: true)
    }

    func clearError() { errorMessage = nil }

    private func teardown(deleteFile: Bool) {
        meterTask?.cancel(); meterTask = nil
        if let o = interruptionObserver { NotificationCenter.default.removeObserver(o); interruptionObserver = nil }
        recorder?.delegate = nil
        recorder = nil
        if deleteFile, let url = fileURL { try? FileManager.default.removeItem(at: url) }
        fileURL = nil
        state = .idle
        elapsed = 0; levels = []
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: Metering

    private func startMetering() {
        meterTask?.cancel()
        meterTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(80))
                guard let self, !Task.isCancelled, let rec = self.recorder, self.state == .recording else { return }
                rec.updateMeters()
                self.elapsed = rec.currentTime
                let db = rec.averagePower(forChannel: 0)            // -160...0 dB
                let level = Float(max(0, min(1, (db + 50) / 50)))
                self.levels.append(level)
                if self.levels.count > Self.levelCount { self.levels.removeFirst(self.levels.count - Self.levelCount) }
            }
        }
    }

    // MARK: Interruptions (calls, Siri, another app taking the mic)

    private func observeInterruptions() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self, raw == AVAudioSession.InterruptionType.began.rawValue else { return }
                self.finishAutomatically()
            }
        }
    }

    /// Keep what was recorded so far and hand it to the owner (never silently drop the user's audio).
    private func finishAutomatically() {
        guard let voice = stop() else { return }
        onAutoStop?(voice)
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            // Reached the 5 minute limit while still "recording".
            guard let self, self.state == .recording, self.recorder === recorder else { return }
            if flag { self.finishAutomatically() } else { self.cancel(); self.errorMessage = L("The recording was interrupted.") }
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self, self.recorder === recorder else { return }
            self.cancel(); self.errorMessage = L("Couldn't record audio. Please try again.")
        }
    }

    // MARK: Permission

    private static func requestPermission() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return true
        case .denied: return false
        default: return await AVAudioApplication.requestRecordPermission()
        }
    }
}
