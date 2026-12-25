import Foundation
import Observation
import PhotosUI
import SwiftUI

@Observable
final class ChatViewModel {
    enum LoadState: Equatable { case idle, loading, loaded, failed(String) }

    var messages: [ChatMessage] = []
    var loadState: LoadState = .idle
    var connection: RealtimeConnectionState = .offline
    var hasOlder = false
    var isLoadingOlder = false
    var draft = ""
    /// Transient, calm error shown above the composer (e.g. rate limit). Cleared on next send.
    var sendError: String?
    /// Set to the id of the previous first message after older rows are prepended, so the view can keep its place.
    var prependAnchor: UUID?
    /// The server says we're no longer paired; the view refreshes pairing state.
    var coupleEnded = false

    @ObservationIgnored private var repo: ChatRepository?
    @ObservationIgnored private var realtime: RealtimeClient?
    @ObservationIgnored private var myID: String?
    @ObservationIgnored private var active = false
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var mediaService: ChatMediaService?
    /// Processed media waiting to upload (or to retry), keyed by client_message_id.
    @ObservationIgnored private var prepared: [UUID: PreparedMedia] = [:]
    @ObservationIgnored private var mediaTasks: [UUID: Task<Void, Never>] = [:]
    private static let pageSize = 30

    /// One voice note plays at a time; recording state lives here so the composer can observe it.
    let audio = AudioPlaybackCoordinator()
    let recorder = VoiceRecorder()

    init() { wireRecorder() }
    /// Preview / test seed (demo data only).
    init(preview: [ChatMessage], loadState: LoadState = .loaded, connection: RealtimeConnectionState = .connected) {
        messages = preview; self.loadState = loadState; self.connection = connection
        wireRecorder()
    }

    private func wireRecorder() {
        recorder.onAutoStop = { [weak self] voice in self?.sendVoice(voice) }
    }

    static let maxLength = ChatRepository.maxBodyLength
    var trimmedDraft: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isTooLong: Bool { trimmedDraft.unicodeScalars.count > Self.maxLength }
    var canSend: Bool { !trimmedDraft.isEmpty && !isTooLong && repo != nil }

    // MARK: Lifecycle

    /// Runs for as long as the chat is visible and the app is in the foreground; cancel to stop realtime.
    func run(session: SessionStore) async {
        guard case .active(let cid, _, _) = session.pairingStatus else { return }
        // Anything cached from another couple/user must go.
        if coupleID != cid || myID != session.userID?.lowercased() { reset() }
        repo = session.chat; realtime = session.realtime; mediaService = session.media
        myID = session.userID?.lowercased(); coupleID = cid
        active = true
        session.realtime.start(coupleID: cid)
        defer { session.realtime.stop(); active = false; connection = .offline; stopMedia() }

        if messages.isEmpty { await loadLatest() }
        else { await fillGap() }

        for await event in session.realtime.events {
            if Task.isCancelled { break }
            switch event {
            case .inserted(let m):
                guard m.coupleID == cid else { continue }
                apply(m)
            case .connectionState(let s):
                let was = connection
                connection = s
                if s == .connected, was != .connected, loadState == .loaded { await fillGap() }
            }
        }
    }

    /// Wipe everything (sign-out / unpair).
    func reset() {
        stopMedia()
        mediaTasks.values.forEach { $0.cancel() }; mediaTasks = [:]
        prepared.values.forEach { $0.deleteFiles() }; prepared = [:]
        mediaService?.clearCache()
        messages = []; loadState = .idle; hasOlder = false; draft = ""; sendError = nil; connection = .offline
    }

    /// Leaving the chat: stop playback and discard any unfinished recording.
    func stopMedia() {
        audio.stop()
        if recorder.state != .idle { recorder.cancel() }
    }

    // MARK: Loading

    func loadLatest() async {
        guard let repo else { return }
        loadState = .loading
        do {
            let rows = try await repo.fetchMessages(before: nil, limit: Self.pageSize)
            rows.forEach { apply($0) }
            hasOlder = rows.count >= Self.pageSize
            loadState = .loaded
        } catch {
            loadState = .failed((error as? AppError)?.message ?? AppError.generic.message)
        }
    }

    func loadOlder() async {
        guard let repo, hasOlder, !isLoadingOlder, loadState == .loaded,
              let oldest = messages.first(where: { $0.cursor != nil }), let cursor = oldest.cursor else { return }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        do {
            let rows = try await repo.fetchMessages(before: cursor, limit: Self.pageSize)
            let anchor = messages.first?.id
            rows.forEach { apply($0) }
            hasOlder = rows.count >= Self.pageSize
            prependAnchor = anchor
        } catch { /* keep hasOlder so scrolling up retries */ }
    }

    /// Fetch rows newer than the newest confirmed message (after a reconnect or returning to the tab).
    func fillGap() async {
        guard let repo else { return }
        guard let last = messages.last(where: { $0.cursor != nil })?.cursor else {
            if loadState != .loading { await loadLatest() }
            return
        }
        var cursor = last
        for _ in 0..<5 {
            guard let rows = try? await repo.fetchMessages(after: cursor, limit: 100) else { return }
            rows.forEach { apply($0) }
            guard rows.count >= 100, let next = rows.last?.createdAtCursor else { return }
            cursor = next
        }
    }

    // MARK: Merge (the only place rows enter `messages`)

    private func apply(_ m: ServerMessage) {
        if let i = messages.firstIndex(where: { $0.id == m.clientMessageID || ($0.serverID != nil && $0.serverID == m.id) }) {
            messages[i].serverID = m.id
            messages[i].date = m.createdAt
            messages[i].cursor = m.createdAtCursor
            messages[i].state = .sent
        } else {
            messages.append(ChatMessage(server: m, myUserID: myID))
        }
        messages.sort { $0.date != $1.date ? $0.date < $1.date : $0.id.uuidString < $1.id.uuidString }
    }

    // MARK: Sending

    func send() {
        guard canSend else { return }
        let text = trimmedDraft
        sendError = nil
        let m = ChatMessage(text: text, isOwn: true, state: .sending)
        messages.append(m)
        draft = ""
        Task { await deliver(m.id) }
    }

    /// Retry reuses the SAME client_message_id, so the server dedupes if the first attempt actually landed.
    func retry(_ id: UUID) {
        guard let i = messages.firstIndex(where: { $0.id == id }), messages[i].state == .failed else { return }
        messages[i].state = .sending
        sendError = nil
        if messages[i].isMedia {
            messages[i].uploadProgress = 0
            mediaTasks[id] = Task { await deliverMedia(id) }
        } else {
            Task { await deliver(id) }
        }
    }

    private func deliver(_ id: UUID) async {
        guard let repo, let text = messages.first(where: { $0.id == id })?.text else { return }
        do {
            let sent = try await repo.sendMessage(clientMessageId: id, body: text)
            guard let i = messages.firstIndex(where: { $0.id == id }) else { return }
            messages[i].serverID = sent.id
            messages[i].date = sent.createdAt
            messages[i].state = .sent
            messages.sort { $0.date != $1.date ? $0.date < $1.date : $0.id.uuidString < $1.id.uuidString }
        } catch {
            guard let i = messages.firstIndex(where: { $0.id == id }), messages[i].state == .sending else { return }
            messages[i].state = .failed
            let e = error as? AppError ?? .generic
            sendError = e.message
            if e.code == "NOT_COUPLE_MEMBER" { coupleEnded = true }
        }
    }

    // MARK: Media

    private func index(of id: UUID) -> Int? { messages.firstIndex { $0.id == id } }

    private func sortMessages() {
        messages.sort { $0.date != $1.date ? $0.date < $1.date : $0.id.uuidString < $1.id.uuidString }
    }

    /// Photos and videos chosen in the picker (the picker enforces the 5 item limit).
    func sendPicked(_ items: [PhotosPickerItem]) {
        guard repo != nil, coupleID != nil, mediaService != nil else { return }
        sendError = nil
        for item in items.prefix(MediaLimits.maxAttachmentsPerPick) {
            let id = UUID()
            let isVideo = PickedMediaLoader.isVideo(item)
            messages.append(ChatMessage(id: id, text: "", isOwn: true, state: .sending, kind: isVideo ? .video : .image,
                                        media: ChatMedia(), isPreparing: true))
            mediaTasks[id] = Task { await prepareAndSend(id, item) }
        }
    }

    private func prepareAndSend(_ id: UUID, _ item: PhotosPickerItem) async {
        do {
            let p = try await PickedMediaLoader.prepare(item)
            guard !Task.isCancelled, let i = index(of: id) else { p.deleteFiles(); return }
            attach(p, to: i, id: id)
            await deliverMedia(id)
        } catch {
            removeMessage(id)
            if !(error is CancellationError) { sendError = (error as? AppError)?.message ?? AppError.mediaFailed.message }
        }
    }

    private func attach(_ p: PreparedMedia, to i: Int, id: UUID) {
        prepared[id] = p
        messages[i].media = ChatMedia(path: nil, mime: p.mime, size: p.size, durationMs: p.durationMs, width: p.width,
                                      height: p.height, thumbnailPath: nil, localFile: p.fileURL, localThumbnail: p.thumbnailURL)
        messages[i].isPreparing = false
        messages[i].uploadProgress = 0
    }

    // Recording

    func toggleRecording() async {
        if recorder.isRecording { finishRecording() }
        else { audio.stop(); await recorder.start() }
    }

    func finishRecording() {
        guard let voice = recorder.stop() else { return }
        sendVoice(voice)
    }

    func cancelRecording() { recorder.cancel() }

    func sendVoice(_ voice: RecordedVoice) {
        guard repo != nil, coupleID != nil, mediaService != nil else {
            try? FileManager.default.removeItem(at: voice.url); return
        }
        let p: PreparedMedia
        do { p = try MediaProcessing.prepareVoice(at: voice.url, duration: voice.duration) }
        catch { sendError = (error as? AppError)?.message ?? AppError.mediaFailed.message; return }
        sendError = nil
        let id = UUID()
        messages.append(ChatMessage(id: id, text: "", isOwn: true, state: .sending, kind: .voice, media: ChatMedia()))
        attach(p, to: messages.count - 1, id: id)
        mediaTasks[id] = Task { await deliverMedia(id) }
    }

    // Upload + register

    /// Uploads (retry-safe: the object path derives from the client_message_id) and then registers the message.
    private func deliverMedia(_ id: UUID) async {
        guard let repo, let service = mediaService, let coupleID, let p = prepared[id] else {
            markFailed(id, error: .generic); return
        }
        let path = ChatMediaService.objectPath(coupleID: coupleID, clientMessageID: id, fileExtension: p.fileExtension)
        do {
            var thumbPath: String?
            if let thumb = p.thumbnailURL {
                let tp = ChatMediaService.thumbnailPath(coupleID: coupleID, clientMessageID: id)
                do { try await service.upload(fileURL: thumb, path: tp, mime: "image/jpeg") { _ in }; thumbPath = tp }
                catch is CancellationError { throw CancellationError() }
                catch { thumbPath = nil }   // thumbnail is optional; the main upload decides success
            }
            try await service.upload(fileURL: p.fileURL, path: path, mime: p.mime) { [weak self] fraction in
                Task { @MainActor [weak self] in self?.setProgress(id, fraction) }
            }
            try Task.checkCancellation()
            let sent = try await repo.sendMediaMessage(clientMessageId: id, kind: p.kind, mediaPath: path, mime: p.mime, size: p.size,
                                                       durationMs: p.durationMs, width: p.width, height: p.height,
                                                       thumbnailPath: thumbPath, caption: nil)
            mediaTasks[id] = nil
            guard let i = index(of: id) else { return }
            messages[i].serverID = sent.id
            messages[i].date = sent.createdAt
            messages[i].state = .sent
            messages[i].uploadProgress = 1
            messages[i].media?.path = path
            messages[i].media?.thumbnailPath = thumbPath
            sortMessages()
        } catch is CancellationError {
            mediaTasks[id] = nil
        } catch {
            mediaTasks[id] = nil
            markFailed(id, error: error as? AppError ?? .generic)
        }
    }

    private func markFailed(_ id: UUID, error e: AppError) {
        guard let i = index(of: id), messages[i].state == .sending else { return }
        messages[i].state = .failed
        sendError = e.message
        if e.code == "NOT_COUPLE_MEMBER" { coupleEnded = true }
    }

    private func setProgress(_ id: UUID, _ fraction: Double) {
        guard let i = index(of: id), messages[i].state == .sending else { return }
        if fraction >= 1 || fraction - messages[i].uploadProgress >= 0.02 { messages[i].uploadProgress = fraction }
    }

    /// Cancel an upload in progress (the bubble disappears; nothing was sent yet).
    func cancelUpload(_ id: UUID) {
        guard let i = index(of: id), messages[i].state == .sending, messages[i].isMedia else { return }
        mediaTasks[id]?.cancel()
        removeMessage(id)
    }

    /// Remove a failed media message the sender no longer wants to send.
    func discard(_ id: UUID) {
        guard let i = index(of: id), messages[i].state == .failed, messages[i].isMedia else { return }
        removeMessage(id)
    }

    private func removeMessage(_ id: UUID) {
        mediaTasks[id]?.cancel(); mediaTasks[id] = nil
        prepared.removeValue(forKey: id)?.deleteFiles()
        messages.removeAll { $0.id == id }
    }
}
