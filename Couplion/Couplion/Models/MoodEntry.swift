import Foundation
import Observation

enum Mood: String, CaseIterable, Identifiable, Codable {
    case great, good, okay, low, stressed
    var id: String { rawValue }
    var label: String {
        switch self {
        case .great: L("Great")
        case .good: L("Good")
        case .okay: L("Okay")
        case .low: L("Low")
        case .stressed: L("Stressed")
        }
    }
    var systemImage: String {
        switch self {
        case .great: "sun.max"
        case .good: "face.smiling"
        case .okay: "minus.circle"
        case .low: "cloud.rain"
        case .stressed: L("bolt")
        }
    }
}

struct MoodEntry: Identifiable, Equatable {
    let id: UUID
    let day: Date          // start of day
    var mood: Mood
    var note: String
    var updatedAt: Date

    init(id: UUID = UUID(), day: Date, mood: Mood, note: String = "", updatedAt: Date = .now) {
        self.id = id; self.day = Calendar.current.startOfDay(for: day); self.mood = mood
        self.note = note; self.updatedAt = updatedAt
    }
}

/// Server-backed store (Supabase). No streaks or counters by design. Entries are private to you; the partner's
/// mood is returned by the server only when BOTH partners enabled sharing. With no repository (previews) it is local-only.
@Observable
final class MoodStore {
    var entries: [MoodEntry] = []
    /// Partner's mood today, from `get_partner_mood` (nil unless both opted in and they checked in).
    var partnerToday: Mood?
    var isLoading = false
    var errorMessage: String?

    @ObservationIgnored private var repository: MoodRepository?
    @ObservationIgnored private var loadToken = UUID()

    init(entries: [MoodEntry] = []) { self.entries = entries }

    /// Loads my recent entries and the partner's visible mood. Call on appear and when the couple changes.
    func load(session: SessionStore) async {
        let repo = MoodRepository(client: session.supabase)
        repository = repo
        guard session.coupleID != nil, let uid = session.userID else {
            entries = []; partnerToday = nil; errorMessage = nil; isLoading = false
            return
        }
        let token = UUID(); loadToken = token
        isLoading = true
        defer { if loadToken == token { isLoading = false } }
        do {
            let rows = try await repo.fetchMine(userID: uid)
            let partner = try await repo.partnerMood()
            guard loadToken == token else { return }
            entries = rows.compactMap { r in
                guard let d = ServerDate.parseDay(r.day), let m = Mood(rawValue: r.mood) else { return nil }
                return MoodEntry(id: r.id, day: d, mood: m, note: r.note, updatedAt: r.updatedAt)
            }
            partnerToday = partner.flatMap(Mood.init(rawValue:))
            errorMessage = nil
        } catch is CancellationError {
        } catch {
            guard loadToken == token else { return }
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    func today(now: Date = .now) -> MoodEntry? {
        let d = Calendar.current.startOfDay(for: now)
        return entries.first { $0.day == d }
    }

    /// Creates or edits today's entry (optimistic; rolled back if the server rejects it).
    func checkIn(_ mood: Mood, note: String, now: Date = .now) {
        let n = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140))
        let previous = entries
        if let i = entries.firstIndex(where: { $0.day == Calendar.current.startOfDay(for: now) }) {
            entries[i].mood = mood; entries[i].note = n; entries[i].updatedAt = now
        } else {
            entries.insert(MoodEntry(day: now, mood: mood, note: n, updatedAt: now), at: 0)
        }
        guard let repo = repository else { return }
        Task {
            do { try await repo.checkIn(day: now, mood: mood.rawValue, note: n); errorMessage = nil }
            catch {
                entries = previous
                errorMessage = (error as? AppError)?.message ?? AppError.generic.message
            }
        }
    }

    /// Partner's mood is returned only when BOTH partners enabled sharing (server-enforced; mirrored here).
    func visiblePartnerMood(settings: PrivacySettings) -> Mood? {
        settings.canShowPartnerMood ? partnerToday : nil
    }
}
