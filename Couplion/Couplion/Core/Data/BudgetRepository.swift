import Foundation

// Server rows for migration 0007 (monthly_date_budgets, budget_expenses).
//   GET   /rest/v1/monthly_date_budgets?select=...&couple_id=eq.<c>&deleted_at=is.null&limit=1   (one live row per couple)
//   POST  /rest/v1/monthly_date_budgets     {id,couple_id,monthly_amount,currency_code}
//   PATCH /rest/v1/monthly_date_budgets?id=eq.<id>&deleted_at=is.null   {monthly_amount,currency_code}
//   GET   /rest/v1/budget_expenses?select=...&couple_id=eq.<c>&deleted_at=is.null&order=spent_on.asc,created_at.asc
//   POST  /rest/v1/budget_expenses          {id,couple_id,spent_on,amount,category(lowercase),paid_by,note,linked_title}
//   PATCH /rest/v1/budget_expenses?id=eq.<id>&deleted_at=is.null   {spent_on,amount,category,paid_by,note,linked_title}
//   Soft delete: PATCH ...?id=eq.<id>&deleted_at=is.null  {deleted_at:"<ISO8601>"}
// created_by is stamped by trigger and never sent. Amounts: Decimal rounded to 2 places.

nonisolated struct ServerBudget: Decodable, Equatable {
    let id: UUID
    let coupleId: UUID
    let monthlyAmount: Decimal
    let currencyCode: String
    let createdBy: UUID
}

nonisolated struct ServerExpense: Decodable, Equatable {
    let id: UUID
    let coupleId: UUID
    let spentOn: String         // yyyy-MM-dd
    let amount: Decimal
    let category: String
    let paidBy: UUID
    let note: String
    let linkedTitle: String
    let createdBy: UUID
    let createdAt: Date
}

final class BudgetRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let budgetColumns = "id,couple_id,monthly_amount,currency_code,created_by"
    private static let expenseColumns = "id,couple_id,spent_on,amount,category,paid_by,note,linked_title,created_by,created_at"
    private static let returnRep = ["Prefer": "return=representation"]
    private static var notFound: AppError { AppError(code: "PERMISSION_DENIED", message: L("You can't change this. It may have been removed.")) }

    private struct BudgetInsert: Encodable { let id: UUID, coupleId: UUID, monthlyAmount: Decimal, currencyCode: String }
    private struct BudgetPatch: Encodable { let monthlyAmount: Decimal, currencyCode: String }
    private struct ExpenseInsert: Encodable {
        let id: UUID, coupleId: UUID, spentOn: String, amount: Decimal, category: String
        let paidBy: UUID, note: String, linkedTitle: String
    }
    private struct ExpensePatch: Encodable {
        let spentOn: String, amount: Decimal, category: String, paidBy: UUID, note: String, linkedTitle: String
    }
    private struct IDRow: Decodable { let id: UUID }

    // MARK: Budget

    func fetchBudget(coupleID: UUID) async throws -> ServerBudget? {
        let rows = try await client.send("GET", "/rest/v1/monthly_date_budgets",
                                         query: [.init(name: "select", value: Self.budgetColumns),
                                                 .init(name: "couple_id", value: "eq.\(coupleID.uuidString)"),
                                                 .init(name: "deleted_at", value: "is.null"),
                                                 .init(name: "limit", value: "1")],
                                         as: [ServerBudget].self)
        return rows.first
    }

    func insertBudget(id: UUID, coupleID: UUID, amount: Decimal, currency: String) async throws -> ServerBudget {
        let rows = try await client.send("POST", "/rest/v1/monthly_date_budgets",
                                         query: [.init(name: "select", value: Self.budgetColumns)],
                                         body: BudgetInsert(id: id, coupleId: coupleID, monthlyAmount: amount.rounded2, currencyCode: currency),
                                         headers: Self.returnRep, as: [ServerBudget].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    func updateBudget(id: UUID, amount: Decimal, currency: String) async throws -> ServerBudget {
        let rows = try await client.send("PATCH", "/rest/v1/monthly_date_budgets",
                                         query: [.init(name: "id", value: "eq.\(id.uuidString)"),
                                                 .init(name: "deleted_at", value: "is.null"),
                                                 .init(name: "select", value: Self.budgetColumns)],
                                         body: BudgetPatch(monthlyAmount: amount.rounded2, currencyCode: currency),
                                         headers: Self.returnRep, as: [ServerBudget].self)
        guard let row = rows.first else { throw Self.notFound }
        return row
    }

    // MARK: Expenses

    func fetchExpenses(coupleID: UUID) async throws -> [ServerExpense] {
        try await client.send("GET", "/rest/v1/budget_expenses",
                              query: [.init(name: "select", value: Self.expenseColumns),
                                      .init(name: "couple_id", value: "eq.\(coupleID.uuidString)"),
                                      .init(name: "deleted_at", value: "is.null"),
                                      .init(name: "order", value: "spent_on.asc,created_at.asc")],
                              as: [ServerExpense].self)
    }

    func insertExpense(_ e: BudgetExpense, coupleID: UUID, paidBy: UUID) async throws -> ServerExpense {
        let body = ExpenseInsert(id: e.id, coupleId: coupleID, spentOn: ServerDate.dayString(e.date), amount: e.amount.rounded2,
                                 category: e.category.rawValue.lowercased(), paidBy: paidBy, note: e.note, linkedTitle: e.linkedTitle)
        let rows = try await client.send("POST", "/rest/v1/budget_expenses",
                                         query: [.init(name: "select", value: Self.expenseColumns)],
                                         body: body, headers: Self.returnRep, as: [ServerExpense].self)
        guard let row = rows.first else { throw AppError.decoding }
        return row
    }

    func updateExpense(_ e: BudgetExpense, paidBy: UUID) async throws -> ServerExpense {
        let body = ExpensePatch(spentOn: ServerDate.dayString(e.date), amount: e.amount.rounded2,
                                category: e.category.rawValue.lowercased(), paidBy: paidBy, note: e.note, linkedTitle: e.linkedTitle)
        let rows = try await client.send("PATCH", "/rest/v1/budget_expenses",
                                         query: [.init(name: "id", value: "eq.\(e.id.uuidString)"),
                                                 .init(name: "deleted_at", value: "is.null"),
                                                 .init(name: "select", value: Self.expenseColumns)],
                                         body: body, headers: Self.returnRep, as: [ServerExpense].self)
        guard let row = rows.first else { throw Self.notFound }
        return row
    }

    /// PATCH deleted_at. An empty result means already deleted: treated as success.
    func deleteExpense(id: UUID) async throws {
        _ = try await client.send("PATCH", "/rest/v1/budget_expenses",
                                  query: [.init(name: "id", value: "eq.\(id.uuidString)"),
                                          .init(name: "deleted_at", value: "is.null"),
                                          .init(name: "select", value: "id")],
                                  body: MoneySoftDelete(), headers: Self.returnRep, as: [IDRow].self)
    }
}
