import Foundation
import Observation

/// Shared monthly "fun & dates" budget. Manual entry only; amounts are user-entered.
struct MonthlyDateBudget: Equatable {
    var monthlyAmount: Decimal
    var currencyCode: String
    var createdBy: CoupleMember = .me
}

/// Server-backed store (Supabase, RLS-enforced) with optimistic updates and rollback.
/// With no repository configured (previews) it behaves as a purely local store.
/// Note: a changed monthly amount currently applies to all months (no per-month history yet).
@Observable
final class BudgetStore {
    var budget: MonthlyDateBudget?
    var expenses: [BudgetExpense] = []
    var isLoading = false
    var errorMessage: String?
    private(set) var hasLoaded = false

    @ObservationIgnored private var repository: BudgetRepository?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var myID: UUID?
    @ObservationIgnored private var partnerID: UUID?
    @ObservationIgnored private var budgetID: UUID?
    @ObservationIgnored private var loadToken = UUID()
    @ObservationIgnored private var pendingBudget: Task<Void, Never>?

    /// Loads the budget and expenses. Call when the view appears and when the couple changes.
    func load(session: SessionStore) async {
        repository = BudgetRepository(client: session.supabase)
        myID = session.userID.flatMap(UUID.init(uuidString:))
        if case .active(_, let partner, _) = session.pairingStatus { partnerID = partner.id } else { partnerID = nil }
        guard let cid = session.coupleID else {
            coupleID = nil; budget = nil; budgetID = nil; expenses = []; hasLoaded = false; errorMessage = nil; isLoading = false
            return
        }
        if coupleID != cid { budget = nil; budgetID = nil; expenses = []; hasLoaded = false }
        coupleID = cid
        let token = UUID(); loadToken = token
        isLoading = true
        defer { if loadToken == token { isLoading = false } }
        do {
            let repo = repository!
            async let b = repo.fetchBudget(coupleID: cid)
            async let e = repo.fetchExpenses(coupleID: cid)
            let (budgetRow, expenseRows) = try await (b, e)
            guard loadToken == token else { return }
            budgetID = budgetRow?.id
            budget = budgetRow.map(mapBudget)
            expenses = expenseRows.map(mapExpense)
            errorMessage = nil
            hasLoaded = true
        } catch is CancellationError {
        } catch {
            guard loadToken == token else { return }
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    private func member(_ id: UUID) -> CoupleMember { id == myID ? .me : .partner }
    private func userID(_ m: CoupleMember) -> UUID? { m == .me ? myID : partnerID }

    private func mapBudget(_ r: ServerBudget) -> MonthlyDateBudget {
        MonthlyDateBudget(monthlyAmount: r.monthlyAmount, currencyCode: r.currencyCode, createdBy: member(r.createdBy))
    }

    private func mapExpense(_ r: ServerExpense) -> BudgetExpense {
        BudgetExpense(id: r.id, date: ServerDate.parseDay(r.spentOn) ?? r.createdAt, amount: r.amount,
                      category: ExpenseCategory(rawValue: r.category.capitalized) ?? .other,
                      paidBy: member(r.paidBy), note: r.note, linkedTitle: r.linkedTitle,
                      createdBy: member(r.createdBy), createdAt: r.createdAt)
    }

    private func fail(_ error: Error) {
        if error is CancellationError { return }
        errorMessage = (error as? AppError)?.message ?? AppError.generic.message
    }

    // MARK: Budget (one live row per couple: first save inserts, later saves patch)

    func setBudget(_ b: MonthlyDateBudget) {
        let previous = budget
        let previousID = budgetID
        budget = b
        guard let repo = repository, let cid = coupleID else { return }
        let existing = budgetID
        let newID = existing ?? UUID()
        if existing == nil { budgetID = newID }
        let prior = pendingBudget
        pendingBudget = Task { [previous] in
            await prior?.value
            do {
                let row: ServerBudget
                if existing != nil {
                    row = try await repo.updateBudget(id: newID, amount: b.monthlyAmount, currency: b.currencyCode)
                } else {
                    row = try await repo.insertBudget(id: newID, coupleID: cid, amount: b.monthlyAmount, currency: b.currencyCode)
                }
                budget = mapBudget(row); budgetID = row.id
                errorMessage = nil
            } catch {
                budget = previous; budgetID = previousID
                fail(error)
            }
            pendingBudget = nil
        }
    }

    // MARK: Expenses

    func add(_ e: BudgetExpense) {
        expenses.append(e)
        guard let repo = repository, let cid = coupleID, let who = userID(e.paidBy) else { return }
        Task {
            do {
                let row = try await repo.insertExpense(e, coupleID: cid, paidBy: who)
                if let i = expenses.firstIndex(where: { $0.id == e.id }) { expenses[i] = mapExpense(row) }
                errorMessage = nil
            } catch {
                expenses.removeAll { $0.id == e.id }
                fail(error)
            }
        }
    }

    func update(_ e: BudgetExpense) {
        guard let i = expenses.firstIndex(where: { $0.id == e.id }) else { return }
        let previous = expenses[i]
        expenses[i] = e
        guard let repo = repository, let who = userID(e.paidBy) else { return }
        Task {
            do {
                let row = try await repo.updateExpense(e, paidBy: who)
                if let j = expenses.firstIndex(where: { $0.id == e.id }) { expenses[j] = mapExpense(row) }
                errorMessage = nil
            } catch {
                if let j = expenses.firstIndex(where: { $0.id == e.id }) { expenses[j] = previous }
                fail(error)
            }
        }
    }

    func delete(_ id: UUID) {
        guard let i = expenses.firstIndex(where: { $0.id == id }) else { return }
        let removed = expenses.remove(at: i)
        guard let repo = repository else { return }
        Task {
            do { try await repo.deleteExpense(id: id); errorMessage = nil }
            catch {
                if !expenses.contains(where: { $0.id == id }) { expenses.append(removed) }
                fail(error)
            }
        }
    }

    /// Expenses within the month containing `month`, oldest first.
    func expenses(in month: Date, calendar: Calendar = .current) -> [BudgetExpense] {
        expenses.filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            .sorted { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }
    }

    func spent(in month: Date) -> Decimal {
        expenses(in: month).reduce(Decimal.zero) { $0 + $1.amount }
    }

    func spent(in month: Date, by member: CoupleMember) -> Decimal {
        expenses(in: month).filter { $0.paidBy == member }.reduce(Decimal.zero) { $0 + $1.amount }
    }
}
