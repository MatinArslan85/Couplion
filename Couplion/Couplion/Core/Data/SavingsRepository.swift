import Foundation

// Server rows for migration 0007 (savings_goals, savings_contributions).
// Request shapes (all scoped by RLS to the active couple; created_by is stamped by trigger and never sent):
//   GET   /rest/v1/savings_goals?select=...&couple_id=eq.<c>&deleted_at=is.null&order=created_at.asc
//   GET   /rest/v1/savings_contributions?select=...&couple_id=eq.<c>&deleted_at=is.null&order=entry_date.asc,created_at.asc
//   POST  /rest/v1/savings_goals            {id,couple_id,name,icon,target_amount,target_date?,currency_code}   Prefer: return=representation
//   PATCH /rest/v1/savings_goals?id=eq.<id>&deleted_at=is.null   {name,icon,target_amount,target_date|null,currency_code}
//   POST  /rest/v1/savings_contributions    {id,couple_id,goal_id,entry_date,amount,contributor_id,note}
//   PATCH /rest/v1/savings_contributions?id=eq.<id>&deleted_at=is.null   {entry_date,amount,contributor_id,note}
//   Soft delete (money tables have no DELETE grant): PATCH ...?id=eq.<id>&deleted_at=is.null  {deleted_at:"<ISO8601>"}
// Amounts are numeric(14,2): Decimal rounded to 2 places and encoded as an exact JSON number (no Double).

nonisolated struct ServerGoal: Decodable, Equatable {
    let id: UUID
    let coupleId: UUID
    let name: String
    let icon: String
    let targetAmount: Decimal
    let targetDate: String?     // yyyy-MM-dd
    let currencyCode: String
    let createdBy: UUID
    let createdAt: Date
}

nonisolated struct ServerContribution: Decodable, Equatable {
    let id: UUID
    let coupleId: UUID
    let goalId: UUID
    let entryDate: String       // yyyy-MM-dd
    let amount: Decimal
    let contributorId: UUID
    let note: String
    let createdBy: UUID
    let createdAt: Date
}

/// Body for soft deletes on the money tables (shared by Savings and Budget repositories).
struct MoneySoftDelete: Encodable {
    let deletedAt: String
    init(now: Date = Date()) { deletedAt = ISO8601DateFormatter().string(from: now) }
}

final class SavingsRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let goalColumns = "id,couple_id,name,icon,target_amount,target_date,currency_code,created_by,created_at"
    private static let contributionColumns = "id,couple_id,goal_id,entry_date,amount,contributor_id,note,created_by,created_at"
    private static let returnRep = ["Prefer": "return=representation"]
    private static var notFound: AppError { AppError(code: "PERMISSION_DENIED", message: L("You can't change this. It may have been removed.")) }

    private struct GoalInsert: Encodable {
        let id: UUID, coupleId: UUID, name: String, icon: String
        let targetAmount: Decimal, targetDate: String?, currencyCode: String
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(id, forKey: .id); try c.encode(coupleId, forKey: .coupleId)
            try c.encode(name, forKey: .name); try c.encode(icon, forKey: .icon)
            try c.encode(targetAmount, forKey: .targetAmount)
            try c.encodeIfPresent(targetDate, forKey: .targetDate)
            try c.encode(currencyCode, forKey: .currencyCode)
        }
        enum CodingKeys: String, CodingKey { case id, coupleId, name, icon, targetAmount, targetDate, currencyCode }
    }

    private struct GoalPatch: Encodable {
        let name: String, icon: String, targetAmount: Decimal, targetDate: String?, currencyCode: String
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(name, forKey: .name); try c.encode(icon, forKey: .icon)
            try c.encode(targetAmount, forKey: .targetAmount)
            if let targetDate { try c.encode(targetDate, forKey: .targetDate) } else { try c.encodeNil(forKey: .targetDate) }
            try c.encode(currencyCode, forKey: .currencyCode)
        }
        enum CodingKeys: String, CodingKey { case name, icon, targetAmount, targetDate, currencyCode }
    }

    private struct ContributionInsert: Encodable {
        let id: UUID, coupleId: UUID, goalId: UUID, entryDate: String
        let amount: Decimal, contributorId: UUID, note: String
    }

    private struct ContributionPatch: Encodable {
        let entryDate: String, amount: Decimal, contributorId: UUID, note: String
    }

    private struct IDRow: Decodable { let id: UUID }

    // MARK: Reads

    func fetchGoals(coupleID: UUID) async throws -> [ServerGoal] {
        try await client.send("GET", "/rest/v1/savings_goals",
                              query: [.init(name: "select", value: Self.goalColumns),
                                      .init(name: "couple_id", value: "eq.\(coupleID.uuidString)"),
                                      .init(name: "deleted_at", value: "is.null"),
                                      .init(name: "order", value: "created_at.asc")],
                              as: [ServerGoal].self)
    }

    func fetchContributions(coupleID: UUID) async throws -> [ServerContribution] {
        try await client.send("GET", "/rest/v1/savings_contributions",
                              query: [.init(name: "select", value: Self.contributionColumns),
                                      .init(name: "couple_id", value: "eq.\(coupleID.uuidString)"),
                                      .init(name: "deleted_at", value: "is.null"),
                                      .init(name: "order", value: "entry_date.asc,created_at.asc")],
                              as: [ServerContribution].self)
    }

    // MARK: Goals

    func insertGoal(_ g: SavingsGoal, coupleID: UUID) async throws -> ServerGoal {
        let body = GoalInsert(id: g.id, coupleId: coupleID, name: g.name, icon: g.icon,
                              targetAmount: g.targetAmount.rounded2, targetDate: g.targetDate.map(ServerDate.dayString),
                              currencyCode: g.currencyCode)
        let rows = try await client.send("POST", "/rest/v1/savings_goals", query: [.init(name: "select", value: Self.goalColumns)],
                                         body: body, headers: Self.returnRep, as: [ServerGoal].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    func updateGoal(_ g: SavingsGoal) async throws -> ServerGoal {
        let body = GoalPatch(name: g.name, icon: g.icon, targetAmount: g.targetAmount.rounded2,
                             targetDate: g.targetDate.map(ServerDate.dayString), currencyCode: g.currencyCode)
        let rows = try await client.send("PATCH", "/rest/v1/savings_goals",
                                         query: [.init(name: "id", value: "eq.\(g.id.uuidString)"),
                                                 .init(name: "deleted_at", value: "is.null"),
                                                 .init(name: "select", value: Self.goalColumns)],
                                         body: body, headers: Self.returnRep, as: [ServerGoal].self)
        guard let row = rows.first else { throw Self.notFound }
        return row
    }

    func deleteGoal(id: UUID) async throws { try await softDelete("savings_goals", id: id) }

    // MARK: Contributions

    func insertContribution(_ c: Contribution, coupleID: UUID, contributorID: UUID) async throws -> ServerContribution {
        let body = ContributionInsert(id: c.id, coupleId: coupleID, goalId: c.goalID, entryDate: ServerDate.dayString(c.date),
                                      amount: c.amount.rounded2, contributorId: contributorID, note: c.note)
        let rows = try await client.send("POST", "/rest/v1/savings_contributions",
                                         query: [.init(name: "select", value: Self.contributionColumns)],
                                         body: body, headers: Self.returnRep, as: [ServerContribution].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    func updateContribution(_ c: Contribution, contributorID: UUID) async throws -> ServerContribution {
        let body = ContributionPatch(entryDate: ServerDate.dayString(c.date), amount: c.amount.rounded2,
                                     contributorId: contributorID, note: c.note)
        let rows = try await client.send("PATCH", "/rest/v1/savings_contributions",
                                         query: [.init(name: "id", value: "eq.\(c.id.uuidString)"),
                                                 .init(name: "deleted_at", value: "is.null"),
                                                 .init(name: "select", value: Self.contributionColumns)],
                                         body: body, headers: Self.returnRep, as: [ServerContribution].self)
        guard let row = rows.first else { throw Self.notFound }
        return row
    }

    func deleteContribution(id: UUID) async throws { try await softDelete("savings_contributions", id: id) }

    /// PATCH deleted_at. An empty result means the row is already deleted: treated as success.
    private func softDelete(_ table: String, id: UUID) async throws {
        _ = try await client.send("PATCH", "/rest/v1/\(table)",
                                  query: [.init(name: "id", value: "eq.\(id.uuidString)"),
                                          .init(name: "deleted_at", value: "is.null"),
                                          .init(name: "select", value: "id")],
                                  body: MoneySoftDelete(), headers: Self.returnRep, as: [IDRow].self)
    }
}
