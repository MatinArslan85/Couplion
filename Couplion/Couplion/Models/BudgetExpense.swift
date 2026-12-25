import Foundation

enum ExpenseCategory: String, CaseIterable, Identifiable {
    case dinner = "Dinner", activity = "Activity", trip = "Trip", gift = "Gift", other = "Other"
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .dinner: L("Dinner")
        case .activity: L("Activity")
        case .trip: L("Trip")
        case .gift: L("Gift")
        case .other: L("Other")
        }
    }
    var icon: String {
        switch self {
        case .dinner: "fork.knife"
        case .activity: "ticket"
        case .trip: "airplane"
        case .gift: "gift"
        case .other: "ellipsis.circle"
        }
    }
}

struct BudgetExpense: Identifiable, Equatable {
    let id: UUID
    var date: Date
    var amount: Decimal
    var category: ExpenseCategory
    var paidBy: CoupleMember
    var note: String
    /// Optional free-text title of a Date Idea or calendar event. No hard dependency.
    var linkedTitle: String
    var createdBy: CoupleMember
    var createdAt: Date

    init(id: UUID = UUID(), date: Date = Date(), amount: Decimal, category: ExpenseCategory = .dinner,
         paidBy: CoupleMember = .me, note: String = "", linkedTitle: String = "",
         createdBy: CoupleMember = .me, createdAt: Date = Date()) {
        self.id = id; self.date = date; self.amount = amount; self.category = category
        self.paidBy = paidBy; self.note = note; self.linkedTitle = linkedTitle
        self.createdBy = createdBy; self.createdAt = createdAt
    }
}
