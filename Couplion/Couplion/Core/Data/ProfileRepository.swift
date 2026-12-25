import Foundation

nonisolated struct UserProfile: Decodable, Equatable {
    let id: UUID
    let displayName: String
    let username: String?
    let avatarPath: String?
    let timezone: String
}

final class ProfileRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private struct ProfileUpsert: Encodable {
        let id: String
        let displayName: String
        let username: String?
        let timezone: String
    }
    private struct PrivateUpsert: Encodable {
        let id: String
        let dateOfBirth: String?
        let ageConfirmedAt: String
    }

    /// Own profile, or nil if it has not been created yet.
    func fetchOwn(userID: String) async throws -> UserProfile? {
        let rows = try await client.send("GET", "/rest/v1/profiles",
                                         query: [.init(name: "id", value: "eq.\(userID)"),
                                                 .init(name: "select", value: "id,display_name,username,avatar_path,timezone"),
                                                 .init(name: "limit", value: "1")],
                                         as: [UserProfile].self)
        return rows.first
    }

    func saveProfile(userID: String, displayName: String, username: String?, dateOfBirth: Date?, ageConfirmedAt: Date) async throws {
        let merge = ["Prefer": "resolution=merge-duplicates,return=minimal"]
        do {
            try await client.send("POST", "/rest/v1/profiles", query: [.init(name: "on_conflict", value: "id")],
                                  body: ProfileUpsert(id: userID, displayName: displayName, username: username,
                                                      timezone: TimeZone.current.identifier),
                                  headers: merge)
        } catch let e as AppError where e.code == "UNIQUE_VIOLATION" {
            throw AppError(code: "USERNAME_TAKEN", message: L("That username is taken."))
        }
        try await client.send("POST", "/rest/v1/profile_private", query: [.init(name: "on_conflict", value: "id")],
                              body: PrivateUpsert(id: userID, dateOfBirth: dateOfBirth.map(ServerDate.dayString),
                                                  ageConfirmedAt: ISO8601DateFormatter().string(from: ageConfirmedAt)),
                              headers: merge)
    }
}
