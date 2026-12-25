import Foundation
import Observation

/// A shared savings goal. Manual entry only; no bank connection. Amounts are user-entered.
struct SavingsGoal: Identifiable, Equatable {
    let id: UUID
    var name: String
    var icon: String            // SF Symbol name
    var targetAmount: Decimal
    var targetDate: Date?
    var currencyCode: String
    var createdBy: CoupleMember
    var createdAt: Date

    init(id: UUID = UUID(), name: String, icon: String = "house", targetAmount: Decimal,
         targetDate: Date? = nil, currencyCode: String = Money.defaultCurrencyCode,
         createdBy: CoupleMember = .me, createdAt: Date = Date()) {
        self.id = id; self.name = name; self.icon = icon; self.targetAmount = targetAmount
        self.targetDate = targetDate; self.currencyCode = currencyCode
        self.createdBy = createdBy; self.createdAt = createdAt
    }
}

/// Server-backed store (Supabase, RLS-enforced) with optimistic updates and rollback.
/// With no repository configured (previews) it behaves as a purely local store.
/// The saved total is never allowed below zero client-side (the server does not enforce it).
@Observable
final class SavingsStore {
    var goals: [SavingsGoal] = []
    var contributions: [Contribution] = []
    var isLoading = false
    var errorMessage: String?
    private(set) var hasLoaded = false

    /// Spoken name of a goal icon (accessibility).
    static func iconName(_ symbol: String) -> String {
        switch symbol {
        case "house": L("House")
        case "airplane": L("Airplane")
        case "car": L("Car")
        case "gift": L("Gift")
        case "heart": L("Heart")
        case "sparkles": L("Sparkles")
        case "graduationcap": L("Graduation cap")
        case "figure.and.child.holdinghands": L("Family")
        case "beach.umbrella": L("Beach umbrella")
        case "ring.dashed": L("Ring")
        default: symbol.replacingOccurrences(of: ".", with: " ")
        }
    }

    static let goalIcons = ["house", "airplane", "car", "gift", "heart", "sparkles", "graduationcap", "figure.and.child.holdinghands", "beach.umbrella", "ring.dashed"]

    @ObservationIgnored private var repository: SavingsRepository?
    @ObservationIgnored private var coupleID: UUID?
    @ObservationIgnored private var myID: UUID?
    @ObservationIgnored private var partnerID: UUID?
    @ObservationIgnored private var loadToken = UUID()
    /// In-flight goal inserts; entries for that goal wait for them (FK).
    @ObservationIgnored private var pendingGoals: [UUID: Task<Void, Never>] = [:]

    static var negativeMessage: String { L("That would take the saved total below zero.") }

    /// Loads goals and entries. Call when the view appears and when the couple changes.
    func load(session: SessionStore) async {
        repository = SavingsRepository(client: session.supabase)
        myID = session.userID.flatMap(UUID.init(uuidString:))
        if case .active(_, let partner, _) = session.pairingStatus { partnerID = partner.id } else { partnerID = nil }
        guard let cid = session.coupleID else {
            coupleID = nil; goals = []; contributions = []; hasLoaded = false; errorMessage = nil; isLoading = false
            return
        }
        if coupleID != cid { goals = []; contributions = []; hasLoaded = false }
        coupleID = cid
        let token = UUID(); loadToken = token
        isLoading = true
        defer { if loadToken == token { isLoading = false } }
        do {
            let repo = repository!
            async let g = repo.fetchGoals(coupleID: cid)
            async let c = repo.fetchContributions(coupleID: cid)
            let (goalRows, contribRows) = try await (g, c)
            guard loadToken == token else { return }
            let mappedGoals = goalRows.map(mapGoal)
            let ids = Set(mappedGoals.map(\.id))
            goals = mappedGoals
            // Entries of a deleted goal stay on the server; hide them.
            contributions = contribRows.filter { ids.contains($0.goalId) }.map(mapContribution)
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

    private func mapGoal(_ r: ServerGoal) -> SavingsGoal {
        SavingsGoal(id: r.id, name: r.name, icon: r.icon, targetAmount: r.targetAmount,
                    targetDate: r.targetDate.flatMap(ServerDate.parseDay), currencyCode: r.currencyCode,
                    createdBy: member(r.createdBy), createdAt: r.createdAt)
    }

    private func mapContribution(_ r: ServerContribution) -> Contribution {
        Contribution(id: r.id, goalID: r.goalId, date: ServerDate.parseDay(r.entryDate) ?? r.createdAt, amount: r.amount,
                     contributor: member(r.contributorId), note: r.note, createdBy: member(r.createdBy), createdAt: r.createdAt)
    }

    private func fail(_ error: Error) {
        if error is CancellationError { return }
        errorMessage = (error as? AppError)?.message ?? AppError.generic.message
    }

    // MARK: Goals

    func addGoal(_ goal: SavingsGoal) {
        goals.append(goal)
        guard let repo = repository, let cid = coupleID else { return }
        let id = goal.id
        pendingGoals[id] = Task {
            do {
                let row = try await repo.insertGoal(goal, coupleID: cid)
                if let i = goals.firstIndex(where: { $0.id == id }) { goals[i] = mapGoal(row) }
                errorMessage = nil
            } catch {
                goals.removeAll { $0.id == id }
                contributions.removeAll { $0.goalID == id }
                fail(error)
            }
            pendingGoals[id] = nil
        }
    }

    func updateGoal(_ goal: SavingsGoal) {
        guard let i = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        let previous = goals[i]
        goals[i] = goal
        guard let repo = repository else { return }
        Task {
            await pendingGoals[goal.id]?.value
            do {
                let row = try await repo.updateGoal(goal)
                if let j = goals.firstIndex(where: { $0.id == goal.id }) { goals[j] = mapGoal(row) }
                errorMessage = nil
            } catch {
                if let j = goals.firstIndex(where: { $0.id == goal.id }) { goals[j] = previous }
                fail(error)
            }
        }
    }

    func deleteGoal(_ id: UUID) {
        guard let i = goals.firstIndex(where: { $0.id == id }) else { return }
        let removed = goals.remove(at: i)
        let removedEntries = contributions.filter { $0.goalID == id }
        contributions.removeAll { $0.goalID == id }
        guard let repo = repository else { return }
        Task {
            await pendingGoals[id]?.value
            do { try await repo.deleteGoal(id: id); errorMessage = nil }
            catch {
                if !goals.contains(where: { $0.id == id }) {
                    goals.insert(removed, at: min(i, goals.count))
                    contributions.append(contentsOf: removedEntries)
                }
                fail(error)
            }
        }
    }

    // MARK: Entries

    /// Whether adding/changing/removing entries leaves the goal's saved total at or above zero.
    func wouldStayNonNegative(goalID: UUID, replacing old: Decimal = 0, with new: Decimal) -> Bool {
        saved(goalID) - old + new >= 0
    }

    /// Returns false (and sets `errorMessage`) when the change would push the saved total below zero.
    @discardableResult
    func addContribution(_ c: Contribution) -> Bool {
        guard wouldStayNonNegative(goalID: c.goalID, with: c.amount) else { errorMessage = Self.negativeMessage; return false }
        contributions.append(c)
        guard let repo = repository, let cid = coupleID, let who = userID(c.contributor) else { return true }
        Task {
            await pendingGoals[c.goalID]?.value
            do {
                let row = try await repo.insertContribution(c, coupleID: cid, contributorID: who)
                if let i = contributions.firstIndex(where: { $0.id == c.id }) { contributions[i] = mapContribution(row) }
                errorMessage = nil
            } catch {
                contributions.removeAll { $0.id == c.id }
                fail(error)
            }
        }
        return true
    }

    @discardableResult
    func updateContribution(_ c: Contribution) -> Bool {
        guard let i = contributions.firstIndex(where: { $0.id == c.id }) else { return false }
        let previous = contributions[i]
        guard wouldStayNonNegative(goalID: c.goalID, replacing: previous.amount, with: c.amount) else {
            errorMessage = Self.negativeMessage; return false
        }
        contributions[i] = c
        guard let repo = repository, let who = userID(c.contributor) else { return true }
        Task {
            do {
                let row = try await repo.updateContribution(c, contributorID: who)
                if let j = contributions.firstIndex(where: { $0.id == c.id }) { contributions[j] = mapContribution(row) }
                errorMessage = nil
            } catch {
                if let j = contributions.firstIndex(where: { $0.id == c.id }) { contributions[j] = previous }
                fail(error)
            }
        }
        return true
    }

    @discardableResult
    func deleteContribution(_ id: UUID) -> Bool {
        guard let i = contributions.firstIndex(where: { $0.id == id }) else { return false }
        let removed = contributions[i]
        guard wouldStayNonNegative(goalID: removed.goalID, replacing: removed.amount, with: 0) else {
            errorMessage = Self.negativeMessage; return false
        }
        contributions.remove(at: i)
        guard let repo = repository else { return true }
        Task {
            do { try await repo.deleteContribution(id: id); errorMessage = nil }
            catch {
                if !contributions.contains(where: { $0.id == id }) { contributions.append(removed) }
                fail(error)
            }
        }
        return true
    }

    func goal(_ id: UUID) -> SavingsGoal? { goals.first { $0.id == id } }

    /// Entries for a goal, oldest first.
    func entries(for goalID: UUID) -> [Contribution] {
        contributions.filter { $0.goalID == goalID }.sorted { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }
    }

    func saved(_ goalID: UUID) -> Decimal {
        contributions.filter { $0.goalID == goalID }.reduce(Decimal.zero) { $0 + $1.amount }
    }

    func saved(_ goalID: UUID, by member: CoupleMember) -> Decimal {
        contributions.filter { $0.goalID == goalID && $0.contributor == member }.reduce(Decimal.zero) { $0 + $1.amount }
    }

    /// Projected completion from average pace since the first entry. nil when not computable.
    func projectedDate(for goal: SavingsGoal, now: Date = Date(), calendar: Calendar = .current) -> Date? {
        let list = entries(for: goal.id)
        let total = saved(goal.id)
        guard let first = list.first, total > 0, goal.targetAmount > 0 else { return nil }
        let remaining = goal.targetAmount - total
        if remaining <= 0 { return nil }
        let days = max(1, calendar.dateComponents([.day], from: calendar.startOfDay(for: first.date), to: calendar.startOfDay(for: now)).day ?? 1)
        let perDay = total / Decimal(days)
        guard perDay > 0 else { return nil }
        let needed = NSDecimalNumber(decimal: remaining / perDay).doubleValue
        guard needed.isFinite, needed < 365 * 200 else { return nil }
        return calendar.date(byAdding: .day, value: Int(needed.rounded(.up)), to: now)
    }
}
