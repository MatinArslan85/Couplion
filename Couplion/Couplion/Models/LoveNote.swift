import Foundation
import Observation

/// Human-friendly countdown ("in 3 days"), shared by Love Notes and Time Capsule.
enum CountdownText {
    static func until(_ date: Date, now: Date = .now) -> String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
        switch days {
        case ...0: return L("later today")
        case 1: return L("tomorrow")
        case 2..<60: return L("in %lld days", days)
        case 60..<365: return L("in %lld months", days / 30)
        default:
            let years = days / 365
            return years == 1 ? L("in about a year") : L("in about %lld years", years)
        }
    }
}

struct LoveNote: Identifiable, Equatable {
    let id: UUID
    var title: String
    /// Empty when the server withheld it (partner's note before unlock). Use `visibleBody(for:now:)`.
    private(set) var body: String
    let author: CoupleMember
    let createdAt: Date
    /// nil means "send now".
    var unlockAt: Date?
    /// Lock state as decided by the server clock at load time. nil only for local previews/fresh optimistic rows.
    var serverUnlocked: Bool?

    init(id: UUID = UUID(), title: String, body: String, author: CoupleMember, createdAt: Date = .now, unlockAt: Date? = nil, serverUnlocked: Bool? = nil) {
        self.id = id; self.title = title; self.body = body; self.author = author
        self.createdAt = createdAt; self.unlockAt = unlockAt; self.serverUnlocked = serverUnlocked
    }

    /// The server is the authority: when it said "locked" the note stays locked here even if the device clock is
    /// ahead (the body was withheld anyway). The device clock is only a fallback before the first server answer.
    func isUnlocked(now: Date = .now) -> Bool {
        if let serverUnlocked { return serverUnlocked }
        return unlockAt.map { $0 <= now } ?? true
    }

    /// The body is only returned to the author, or to the recipient once unlocked. Enforced server-side
    /// (`list_love_notes` returns a null body until unlock_at); this is presentation only.
    func visibleBody(for viewer: CoupleMember, now: Date = .now) -> String? {
        if viewer == author { return body }
        return isUnlocked(now: now) && !body.isEmpty ? body : nil
    }

    /// Author may edit or delete until the note unlocks (server enforces the same rule).
    func canModify(by member: CoupleMember, now: Date = .now) -> Bool { member == author && !isUnlocked(now: now) }

    mutating func updateBody(_ newBody: String) { body = newBody }
}

/// Server-backed store (list via `list_love_notes()`, writes via RLS-protected table + `delete_love_note`).
@Observable
final class LoveNoteStore {
    var notes: [LoveNote] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    var errorMessage: String?

    @ObservationIgnored private var repo: LoveNoteRepository?
    @ObservationIgnored private var coupleID: UUID?

    /// Previews / tests can seed notes without a backend.
    init(notes: [LoveNote] = []) { self.notes = notes }

    /// Binds to the session and refreshes. Call on appear and when the couple changes.
    func load(session: SessionStore) async {
        guard let couple = session.coupleID else {
            notes = []; repo = nil; coupleID = nil; hasLoaded = false; errorMessage = nil; return
        }
        if coupleID != couple { notes = []; hasLoaded = false }
        let repo = LoveNoteRepository(client: session.supabase)
        self.repo = repo
        coupleID = couple
        isLoading = true
        defer { isLoading = false }
        do {
            let rows = try await repo.fetch()
            notes = rows.map(map)
            hasLoaded = true
            errorMessage = nil
        } catch is CancellationError {
        } catch {
            fail(error)
        }
    }

    private func map(_ r: ServerLoveNote) -> LoveNote {
        LoveNote(id: r.id, title: r.title, body: r.body ?? "", author: r.isMine ? .me : .partner,
                 createdAt: r.createdAt, unlockAt: r.unlockAt, serverUnlocked: r.unlocked)
    }

    private func mapOwn(_ r: LoveNoteRepository.OwnRow) -> LoveNote {
        // Own row: unlocked state is estimated from the device clock until the next server load corrects it.
        LoveNote(id: r.id, title: r.title, body: r.body, author: .me, createdAt: r.createdAt, unlockAt: r.unlockAt,
                 serverUnlocked: r.unlockAt.map { $0 <= Date() } ?? true)
    }

    /// Optimistic add; the row is replaced by the server's copy (or removed on failure).
    func add(title: String, body: String, unlockAt: Date?, by member: CoupleMember = .me) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !b.isEmpty, let repo, let coupleID else { return }
        let local = LoveNote(title: t, body: b, author: .me, unlockAt: unlockAt)
        notes.insert(local, at: 0)
        Task {
            do {
                let row = try await repo.add(coupleID: coupleID, title: t, body: b, unlockAt: unlockAt)
                if let i = notes.firstIndex(where: { $0.id == local.id }) { notes[i] = mapOwn(row) }
                errorMessage = nil
            } catch {
                notes.removeAll { $0.id == local.id }
                fail(error)
                await reloadAfterFailure()
            }
        }
    }

    @discardableResult
    func update(_ id: UUID, title: String, body: String, unlockAt: Date?, by member: CoupleMember = .me, now: Date = .now) -> Bool {
        guard let i = notes.firstIndex(where: { $0.id == id }), notes[i].canModify(by: member, now: now), let repo else { return false }
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !b.isEmpty else { return false }
        let old = notes[i]
        notes[i].title = t; notes[i].updateBody(b); notes[i].unlockAt = unlockAt
        Task {
            do {
                let row = try await repo.update(id: id, title: t, body: b, unlockAt: unlockAt)
                if let j = notes.firstIndex(where: { $0.id == id }) { notes[j] = mapOwn(row) }
                errorMessage = nil
            } catch {
                if let j = notes.firstIndex(where: { $0.id == id }) { notes[j] = old }
                fail(error)
                await reloadAfterFailure()
            }
        }
        return true
    }

    @discardableResult
    func delete(_ id: UUID, by member: CoupleMember = .me, now: Date = .now) -> Bool {
        guard let i = notes.firstIndex(where: { $0.id == id }), notes[i].canModify(by: member, now: now), let repo else { return false }
        let old = notes[i]
        notes.remove(at: i)
        Task {
            do { try await repo.delete(id: id); errorMessage = nil }
            catch {
                notes.insert(old, at: min(i, notes.count))
                fail(error)
                await reloadAfterFailure()
            }
        }
        return true
    }

    /// After a rejected write the server state is the truth (e.g. the note unlocked meanwhile).
    private func reloadAfterFailure() async {
        guard let repo else { return }
        if let rows = try? await repo.fetch() { notes = rows.map(map); hasLoaded = true }
    }

    private func fail(_ error: Error) {
        if error is CancellationError { return }
        errorMessage = (error as? AppError)?.message ?? AppError.generic.message
    }
}
