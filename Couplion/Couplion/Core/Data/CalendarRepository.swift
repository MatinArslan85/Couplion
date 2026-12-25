import Foundation

nonisolated struct ServerEvent: Decodable, Equatable {
    let id: UUID
    let title: String
    let type: String
    let startsAt: Date
    let repeatsYearly: Bool
}

nonisolated struct ServerReminder: Decodable, Equatable {
    let eventId: UUID
    let reminder: String
}

/// Couple-scoped calendar access. Reminders are per-user rows (RLS: own rows only).
final class CalendarRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let columns = "id,title,type,starts_at,repeats_yearly"
    private static let returnRep = ["Prefer": "return=representation"]

    private struct EventInsert: Encodable {
        let id: UUID
        let coupleId: UUID
        let title: String
        let type: String
        let startsAt: String
        let repeatsYearly: Bool
    }
    private struct EventPatch: Encodable {
        let title: String
        let type: String
        let startsAt: String
        let repeatsYearly: Bool
    }
    private struct ReminderUpsert: Encodable {
        let coupleId: UUID
        let eventId: UUID
        let reminder: String
    }
    private struct DeleteParams: Encodable { let pKind: String; let pId: UUID }
    private struct DeleteResult: Decodable { let ok: Bool; let code: String? }

    private static func iso(_ d: Date) -> String { ISO8601DateFormatter().string(from: d) }

    func fetchEvents(coupleID: UUID) async throws -> [ServerEvent] {
        try await client.send("GET", "/rest/v1/calendar_events",
                              query: [.init(name: "select", value: Self.columns),
                                      .init(name: "couple_id", value: "eq.\(coupleID.uuidString)"),
                                      .init(name: "deleted_at", value: "is.null"),
                                      .init(name: "order", value: "starts_at.asc")],
                              as: [ServerEvent].self)
    }

    /// My own reminder rows (RLS limits the result to the caller).
    func fetchMyReminders(coupleID: UUID) async throws -> [ServerReminder] {
        try await client.send("GET", "/rest/v1/event_reminders",
                              query: [.init(name: "select", value: "event_id,reminder"),
                                      .init(name: "couple_id", value: "eq.\(coupleID.uuidString)")],
                              as: [ServerReminder].self)
    }

    func insertEvent(_ e: CoupleEvent, coupleID: UUID) async throws {
        _ = try await client.send("POST", "/rest/v1/calendar_events",
                                  body: EventInsert(id: e.id, coupleId: coupleID, title: e.title, type: e.type.dbValue,
                                                    startsAt: Self.iso(e.date), repeatsYearly: e.repeatsYearly),
                                  headers: ["Prefer": "return=minimal"])
    }

    func updateEvent(_ e: CoupleEvent) async throws {
        let rows = try await client.send("PATCH", "/rest/v1/calendar_events",
                                         query: [.init(name: "id", value: "eq.\(e.id.uuidString)"),
                                                 .init(name: "deleted_at", value: "is.null"),
                                                 .init(name: "select", value: "id")],
                                         body: EventPatch(title: e.title, type: e.type.dbValue,
                                                          startsAt: Self.iso(e.date), repeatsYearly: e.repeatsYearly),
                                         headers: Self.returnRep, as: [ServerEvent.IDOnly].self)
        if rows.isEmpty { throw AppError(code: "NOT_FOUND", message: L("This event was removed.")) }
    }

    func setMyReminder(_ offset: ReminderOffset, eventID: UUID, coupleID: UUID) async throws {
        _ = try await client.send("POST", "/rest/v1/event_reminders",
                                  query: [.init(name: "on_conflict", value: "event_id,user_id")],
                                  body: ReminderUpsert(coupleId: coupleID, eventId: eventID, reminder: offset.dbValue),
                                  headers: ["Prefer": "resolution=merge-duplicates,return=minimal"])
    }

    func deleteEvent(id: UUID) async throws {
        let r = try await client.rpc("delete_shared_item", params: DeleteParams(pKind: "event", pId: id), as: DeleteResult.self)
        if r.ok { return }
        switch r.code {
        case "NOT_FOUND": return
        case "AUTH_REQUIRED": throw AppError.unauthorized
        default: throw AppError.generic
        }
    }
}

extension ServerEvent {
    nonisolated struct IDOnly: Decodable { let id: UUID }
}
