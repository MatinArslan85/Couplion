import Foundation

/// Shared per-idea state for a couple (saved / done / favorited). The catalogue itself stays in the app.
nonisolated struct DateIdeaState: Decodable, Equatable, Sendable {
    let ideaId: String
    var saved: Bool
    var done: Bool
    var favorited: Bool
}

final class DateIdeasRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    func fetch() async throws -> [DateIdeaState] {
        try await client.send("GET", "/rest/v1/date_idea_states", query: [
            .init(name: "select", value: "idea_id,saved,done,favorited"),
            .init(name: "limit", value: "500")
        ], as: [DateIdeaState].self)
    }

    private struct Upsert: Encodable {
        let coupleId: UUID; let ideaId: String; let saved: Bool; let done: Bool; let favorited: Bool
    }

    /// Insert-or-update the whole flag set for one idea.
    func save(coupleID: UUID, state: DateIdeaState) async throws {
        _ = try await client.send("POST", "/rest/v1/date_idea_states",
                                  query: [.init(name: "on_conflict", value: "couple_id,idea_id")],
                                  body: Upsert(coupleId: coupleID, ideaId: state.ideaId, saved: state.saved, done: state.done, favorited: state.favorited),
                                  headers: ["Prefer": "resolution=merge-duplicates,return=minimal"])
    }
}
