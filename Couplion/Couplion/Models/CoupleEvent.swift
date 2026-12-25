import Foundation
import Observation
import UserNotifications

enum CoupleEventType: String, CaseIterable, Identifiable {
    case date = "Date", trip = "Trip", anniversary = "Anniversary"
    var id: String { rawValue }
    /// Lowercase value stored in `calendar_events.type`.
    var dbValue: String { rawValue.lowercased() }
    init?(dbValue: String) {
        guard let v = Self.allCases.first(where: { $0.dbValue == dbValue }) else { return nil }
        self = v
    }
    var displayName: String {
        switch self { case .date: L("Date"); case .trip: L("Trip"); case .anniversary: L("Anniversary") }
    }
    var icon: String {
        switch self {
        case .date: "heart"
        case .trip: "airplane"
        case .anniversary: "gift"
        }
    }
}

/// Each partner picks their own offset; it is stored per user.
enum ReminderOffset: String, CaseIterable, Identifiable {
    case none = "None", oneDay = "1 day before", oneHour = "1 hour before"
    var id: String { rawValue }
    var displayName: String {
        switch self { case .none: L("None"); case .oneDay: L("1 day before"); case .oneHour: L("1 hour before") }
    }
    /// Value stored in `event_reminders.reminder`.
    var dbValue: String {
        switch self { case .none: "none"; case .oneDay: "one_day"; case .oneHour: "one_hour" }
    }
    init?(dbValue: String) {
        guard let v = Self.allCases.first(where: { $0.dbValue == dbValue }) else { return nil }
        self = v
    }
    var seconds: TimeInterval {
        switch self {
        case .none: 0
        case .oneDay: 86_400
        case .oneHour: 3_600
        }
    }
}

struct CoupleEvent: Identifiable, Equatable {
    let id: UUID
    var title: String
    var type: CoupleEventType
    var date: Date
    /// Only meaningful for anniversaries.
    var repeatsYearly: Bool
    /// Per-partner reminder. TODO(backend): store the partner's value in a per-user table; the app only edits `.me`.
    var reminders: [CoupleMember: ReminderOffset]

    init(id: UUID = UUID(), title: String, type: CoupleEventType = .date, date: Date = Date(),
         repeatsYearly: Bool = false, reminders: [CoupleMember: ReminderOffset] = [:]) {
        self.id = id; self.title = title; self.type = type; self.date = date
        self.repeatsYearly = repeatsYearly; self.reminders = reminders
    }

    var myReminder: ReminderOffset { reminders[.me] ?? .none }

    /// Next occurrence on or after `reference` (yearly events roll forward).
    func nextOccurrence(after reference: Date = Date(), calendar: Calendar = .current) -> Date? {
        if !(type == .anniversary && repeatsYearly) { return date >= calendar.startOfDay(for: reference) ? date : nil }
        let c = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        return calendar.nextDate(after: calendar.startOfDay(for: reference).addingTimeInterval(-1), matching: c, matchingPolicy: .nextTime)
    }

    func occurs(on day: Date, calendar: Calendar = .current) -> Bool {
        if type == .anniversary && repeatsYearly {
            let a = calendar.dateComponents([.month, .day], from: date)
            let b = calendar.dateComponents([.month, .day], from: day)
            return a == b
        }
        return calendar.isDate(date, inSameDayAs: day)
    }
}

/// Server-backed store. Events are shared; my reminder offset is a per-user row (the partner's is never visible).
/// With no repository configured (previews) it behaves as a purely local store.
@Observable
final class CoupleEventStore {
    var events: [CoupleEvent] = []
    var isLoading = false
    var errorMessage: String?
    private(set) var hasLoaded = false

    @ObservationIgnored private var repository: CalendarRepository?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var loadToken = UUID()

    /// Loads events + my reminders, then re-schedules local notifications. Call on appear and when the couple changes.
    func load(session: SessionStore) async {
        let repo = CalendarRepository(client: session.supabase)
        repository = repo
        guard let cid = session.coupleID else {
            for e in events { ReminderScheduler.cancel(e.id) }
            coupleID = nil; events = []; hasLoaded = false; errorMessage = nil; isLoading = false
            return
        }
        if coupleID != cid { events = []; hasLoaded = false }
        coupleID = cid
        let token = UUID(); loadToken = token
        isLoading = true
        defer { if loadToken == token { isLoading = false } }
        do {
            async let evs = repo.fetchEvents(coupleID: cid)
            async let rems = repo.fetchMyReminders(coupleID: cid)
            let (rows, reminders) = try await (evs, rems)
            guard loadToken == token else { return }
            let byEvent = Dictionary(reminders.map { ($0.eventId, ReminderOffset(dbValue: $0.reminder) ?? .none) },
                                     uniquingKeysWith: { a, _ in a })
            let old = Set(events.map(\.id))
            events = rows.map {
                CoupleEvent(id: $0.id, title: $0.title, type: CoupleEventType(dbValue: $0.type) ?? .date, date: $0.startsAt,
                            repeatsYearly: $0.repeatsYearly, reminders: byEvent[$0.id].map { [.me: $0] } ?? [:])
            }
            // Cancel notifications for events that no longer exist, then re-schedule the rest.
            for id in old.subtracting(events.map(\.id)) { ReminderScheduler.cancel(id) }
            let loaded = events
            Task { for e in loaded { await ReminderScheduler.schedule(e) } }
            errorMessage = nil
            hasLoaded = true
        } catch is CancellationError {
        } catch {
            guard loadToken == token else { return }
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    func save(_ event: CoupleEvent) {
        let index = events.firstIndex(where: { $0.id == event.id })
        let previous = index.map { events[$0] }
        if let index { events[index] = event } else { events.append(event) }
        Task { await ReminderScheduler.schedule(event) }
        guard let repo = repository, let cid = coupleID else { return }
        Task {
            do {
                if previous == nil { try await repo.insertEvent(event, coupleID: cid) } else { try await repo.updateEvent(event) }
            } catch {
                if let previous {
                    if let i = events.firstIndex(where: { $0.id == event.id }) { events[i] = previous }
                    await ReminderScheduler.schedule(previous)
                } else {
                    events.removeAll { $0.id == event.id }
                    ReminderScheduler.cancel(event.id)
                }
                fail(error)
                return
            }
            // The event itself is saved; a reminder failure must not undo it.
            do {
                try await repo.setMyReminder(event.myReminder, eventID: event.id, coupleID: cid)
                errorMessage = nil
            } catch {
                fail(error, prefix: L("Your event was saved, but we couldn't save your reminder.") + " ")
            }
        }
    }

    func delete(_ id: UUID) {
        guard let i = events.firstIndex(where: { $0.id == id }) else { return }
        let removed = events.remove(at: i)
        ReminderScheduler.cancel(id)
        guard let repo = repository else { return }
        Task {
            do { try await repo.deleteEvent(id: id); errorMessage = nil }
            catch {
                if !events.contains(where: { $0.id == id }) { events.insert(removed, at: min(i, events.count)) }
                await ReminderScheduler.schedule(removed)
                fail(error)
            }
        }
    }

    private func fail(_ error: Error, prefix: String = "") {
        if error is CancellationError { return }
        errorMessage = prefix + ((error as? AppError)?.message ?? AppError.generic.message)
    }

    func events(on day: Date) -> [CoupleEvent] { events.filter { $0.occurs(on: day) }.sorted { $0.date < $1.date } }

    var upcoming: [(event: CoupleEvent, date: Date)] {
        events.compactMap { e in e.nextOccurrence().map { (e, $0) } }.sorted { $0.date < $1.date }
    }
}

/// Local notifications for MY reminder only. Permission is requested only when the user picks a reminder.
enum ReminderScheduler {
    enum Access { case granted, denied }

    static func requestAccess() async -> Access {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return .granted
        case .denied: return .denied
        default:
            let ok = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            return ok ? .granted : .denied
        }
    }

    static func cancel(_ id: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id.uuidString])
    }

    static func schedule(_ event: CoupleEvent) async {
        cancel(event.id)
        let offset = event.myReminder
        guard offset != .none else { return }
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        let content = UNMutableNotificationContent()
        content.title = event.title
        content.body = offset == .oneDay ? L("Tomorrow: %@", event.type.displayName.lowercased()) : L("Coming up in an hour")
        content.sound = .default

        let fire = event.date.addingTimeInterval(-offset.seconds)
        let repeats = event.type == .anniversary && event.repeatsYearly
        guard repeats || fire > Date() else { return }
        let comps = repeats
            ? Calendar.current.dateComponents([.month, .day, .hour, .minute], from: fire)
            : Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: repeats)
        try? await center.add(UNNotificationRequest(identifier: event.id.uuidString, content: content, trigger: trigger))
    }
}
