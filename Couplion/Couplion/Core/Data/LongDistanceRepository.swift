import Foundation

nonisolated struct ServerZone: Decodable, Equatable, Sendable {
    let userId: UUID
    let timezone: String
}

nonisolated struct ServerLDSettings: Decodable, Equatable, Sendable {
    let nextMeetingAt: Date?
    let nextMeetingLabel: String?
}

nonisolated struct ServerWatchPlan: Decodable, Equatable, Sendable, Identifiable {
    let id: UUID
    let title: String
    let startsAt: Date
}

final class LongDistanceRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    func fetchZones() async throws -> [ServerZone] {
        try await client.send("GET", "/rest/v1/long_distance_zones",
                              query: [.init(name: "select", value: "user_id,timezone")], as: [ServerZone].self)
    }

    private struct ZoneBody: Encodable { let coupleId: UUID; let userId: UUID; let timezone: String }

    func setZone(coupleID: UUID, userID: UUID, timezone: String) async throws {
        _ = try await client.send("POST", "/rest/v1/long_distance_zones",
                                  query: [.init(name: "on_conflict", value: "couple_id,user_id")],
                                  body: ZoneBody(coupleId: coupleID, userId: userID, timezone: timezone),
                                  headers: ["Prefer": "resolution=merge-duplicates,return=minimal"])
    }

    func fetchSettings() async throws -> ServerLDSettings? {
        try await client.send("GET", "/rest/v1/long_distance_settings",
                              query: [.init(name: "select", value: "next_meeting_at,next_meeting_label")],
                              as: [ServerLDSettings].self).first
    }

    private struct SettingsBody: Encodable {
        let coupleId: UUID; let nextMeetingAt: String?; let nextMeetingLabel: String?
        // Explicit nulls so clearing the meeting actually clears the columns.
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: Keys.self)
            try c.encode(coupleId, forKey: .coupleId)
            try c.encode(nextMeetingAt, forKey: .nextMeetingAt)
            try c.encode(nextMeetingLabel, forKey: .nextMeetingLabel)
        }
        enum Keys: String, CodingKey { case coupleId, nextMeetingAt, nextMeetingLabel }
    }

    func saveSettings(coupleID: UUID, nextMeetingAt: Date?, label: String?) async throws {
        _ = try await client.send("POST", "/rest/v1/long_distance_settings",
                                  query: [.init(name: "on_conflict", value: "couple_id")],
                                  body: SettingsBody(coupleId: coupleID, nextMeetingAt: nextMeetingAt.map(ServerMessage.format), nextMeetingLabel: label),
                                  headers: ["Prefer": "resolution=merge-duplicates,return=minimal"])
    }

    func fetchPlans() async throws -> [ServerWatchPlan] {
        try await client.send("GET", "/rest/v1/watch_plans", query: [
            .init(name: "select", value: "id,title,starts_at"),
            .init(name: "deleted_at", value: "is.null"),
            .init(name: "order", value: "starts_at.asc"),
            .init(name: "limit", value: "200")
        ], as: [ServerWatchPlan].self)
    }

    private struct PlanBody: Encodable { let coupleId: UUID; let title: String; let startsAt: String }

    func addPlan(coupleID: UUID, title: String, startsAt: Date) async throws -> ServerWatchPlan {
        let rows = try await client.send("POST", "/rest/v1/watch_plans",
                                         query: [.init(name: "select", value: "id,title,starts_at")],
                                         body: PlanBody(coupleId: coupleID, title: title, startsAt: ServerMessage.format(startsAt)),
                                         headers: ["Prefer": "return=representation"], as: [ServerWatchPlan].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    private struct DeleteParams: Encodable { let pKind: String; let pId: UUID }

    func deletePlan(id: UUID) async throws {
        let env = try await client.rpc("delete_shared_item", params: DeleteParams(pKind: "watch_plan", pId: id), as: SharedDeleteEnvelope.self)
        guard env.ok || env.code == "NOT_FOUND" else { throw SharedListError.map(env.code) }
    }
}
