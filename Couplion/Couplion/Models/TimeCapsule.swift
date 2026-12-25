import Foundation
import Observation

struct CapsuleEntry: Identifiable, Equatable {
    let id: UUID
    let author: CoupleMember
    var text: String
    /// Object path in the private `capsule-media` bucket (`<couple_id>/<uuid>.jpg`); load via the store's media service.
    var mediaPath: String?
    let addedAt: Date

    init(id: UUID = UUID(), author: CoupleMember, text: String, mediaPath: String? = nil, addedAt: Date = .now) {
        self.id = id; self.author = author; self.text = text; self.mediaPath = mediaPath; self.addedAt = addedAt
    }
}

struct TimeCapsule: Identifiable, Equatable {
    let id: UUID
    var title: String
    let openAt: Date
    let createdAt: Date
    /// Open state decided by the server clock at load time (nil only for previews / optimistic rows).
    var serverIsOpen: Bool?
    /// Entries are only ever loaded for an open capsule (RLS hides the partner's until then).
    private var entries: [CapsuleEntry]
    /// Always available, even while sealed.
    var entryCount: Int

    init(id: UUID = UUID(), title: String, openAt: Date, createdAt: Date = .now, entries: [CapsuleEntry] = [],
         entryCount: Int? = nil, serverIsOpen: Bool? = nil) {
        self.id = id; self.title = title; self.openAt = openAt; self.createdAt = createdAt; self.entries = entries
        self.entryCount = entryCount ?? entries.count; self.serverIsOpen = serverIsOpen
    }

    static let minimumLeadDays = 7
    static func minimumOpenDate(from now: Date = .now) -> Date {
        Calendar.current.date(byAdding: .day, value: minimumLeadDays, to: now) ?? now
    }
    static func defaultOpenDate(from now: Date = .now) -> Date {
        Calendar.current.date(byAdding: .year, value: 1, to: now) ?? now
    }

    /// The server is the authority; the device clock is only a fallback before the first server answer.
    func isOpen(now: Date = .now) -> Bool { serverIsOpen ?? (openAt <= now) }

    func visibleEntries(now: Date = .now) -> [CapsuleEntry] { isOpen(now: now) ? entries : [] }

    mutating func setEntries(_ new: [CapsuleEntry]) { entries = new; entryCount = new.count }
}

/// Server-backed store (list via `list_time_capsules()`, entries only for open capsules, optional photo in `capsule-media`).
@Observable
final class TimeCapsuleStore {
    var capsules: [TimeCapsule] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var isSaving = false
    var errorMessage: String?

    @ObservationIgnored private var repo: TimeCapsuleRepository?
    @ObservationIgnored private(set) var media: ChatMediaService?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var myID: UUID?

    init(capsules: [TimeCapsule] = []) { self.capsules = capsules }

    func load(session: SessionStore) async {
        guard let couple = session.coupleID else {
            capsules = []; repo = nil; media = nil; coupleID = nil; hasLoaded = false; errorMessage = nil; return
        }
        if coupleID != couple { capsules = []; hasLoaded = false }
        let repo = TimeCapsuleRepository(client: session.supabase)
        self.repo = repo
        if media == nil || coupleID != couple { media = ChatMediaService(client: session.supabase, bucket: "capsule-media") }
        coupleID = couple
        myID = session.userID.flatMap(UUID.init(uuidString:))
        isLoading = true
        defer { isLoading = false }
        do {
            let rows = try await repo.fetchCapsules()
            // Keep entries already loaded for capsules that stay open.
            let previous = Dictionary(uniqueKeysWithValues: capsules.map { ($0.id, $0) })
            capsules = rows.map { r in
                var c = TimeCapsule(id: r.id, title: r.title, openAt: r.openAt, createdAt: r.createdAt,
                                    entryCount: r.entryCount, serverIsOpen: r.isOpen)
                if r.isOpen, let old = previous[r.id], old.isOpen() { c.setEntries(old.visibleEntries()); c.entryCount = r.entryCount }
                return c
            }
            hasLoaded = true
            errorMessage = nil
        } catch is CancellationError {
        } catch {
            fail(error)
        }
    }

    /// Fetches the contents of an OPEN capsule. Sealed capsules never load entries (counts only).
    func loadEntries(capsuleID: UUID) async {
        guard let repo, let i = capsules.firstIndex(where: { $0.id == capsuleID }), capsules[i].isOpen() else { return }
        do {
            let rows = try await repo.fetchEntries(capsuleID: capsuleID)
            guard let j = capsules.firstIndex(where: { $0.id == capsuleID }) else { return }
            capsules[j].setEntries(rows.map { CapsuleEntry(id: $0.id, author: $0.authorId == myID ? .me : .partner,
                                                           text: $0.body, mediaPath: $0.mediaPath, addedAt: $0.createdAt) })
            errorMessage = nil
        } catch is CancellationError {
        } catch { fail(error) }
    }

    /// The server needs the open date at least ~7 days ahead; a picked day's midnight can fall short of that, so clamp.
    @discardableResult
    func create(title: String, openAt: Date, now: Date = .now) async -> Bool {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let minimum = TimeCapsule.minimumOpenDate(from: now)
        guard !t.isEmpty, let repo, let coupleID else { return false }
        let target = max(openAt, minimum.addingTimeInterval(5 * 60))
        isSaving = true
        defer { isSaving = false }
        do {
            let row = try await repo.create(coupleID: coupleID, title: t, openAt: target)
            capsules.insert(TimeCapsule(id: row.id, title: row.title, openAt: row.openAt, createdAt: row.createdAt,
                                        entryCount: 0, serverIsOpen: false), at: 0)
            errorMessage = nil
            return true
        } catch { fail(error); return false }
    }

    /// Uploads the optional photo first (private bucket, EXIF stripped by MediaProcessing), then inserts the entry.
    @discardableResult
    func addEntry(to id: UUID, text: String, imageData: Data?) async -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty || imageData != nil, let repo, let coupleID, let media,
              let i = capsules.firstIndex(where: { $0.id == id }), !capsules[i].isOpen() else { return false }
        isSaving = true
        defer { isSaving = false }
        var prepared: PreparedMedia?
        do {
            var mediaInfo: (path: String, mime: String, size: Int64)?
            if let imageData {
                let p = try await Task.detached { try MediaProcessing.prepareImage(data: imageData) }.value
                prepared = p
                let path = ChatMediaService.objectPath(coupleID: coupleID, clientMessageID: UUID(), fileExtension: "jpg")
                try await media.upload(fileURL: p.fileURL, path: path, mime: p.mime, progress: { _ in })
                mediaInfo = (path, p.mime, p.size)
            }
            try await repo.addEntry(capsuleID: id, coupleID: coupleID, body: t, media: mediaInfo)
            prepared?.deleteFiles()
            if let j = capsules.firstIndex(where: { $0.id == id }) { capsules[j].entryCount += 1 }
            errorMessage = nil
            return true
        } catch {
            prepared?.deleteFiles()
            fail(error)
            return false
        }
    }

    /// Own entry, only before the capsule opens (server enforces). Not surfaced in the UI: sealed capsules show counts only.
    @discardableResult
    func deleteEntry(_ entryID: UUID, in capsuleID: UUID) async -> Bool {
        guard let repo else { return false }
        do {
            try await repo.deleteEntry(id: entryID)
            if let j = capsules.firstIndex(where: { $0.id == capsuleID }) { capsules[j].entryCount = max(0, capsules[j].entryCount - 1) }
            return true
        } catch { fail(error); return false }
    }

    private func fail(_ error: Error) {
        if error is CancellationError { return }
        errorMessage = (error as? AppError)?.message ?? AppError.generic.message
    }
}
