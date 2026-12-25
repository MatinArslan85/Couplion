import Foundation

/// A manual savings entry. Negative `amount` is a withdrawal.
struct Contribution: Identifiable, Equatable {
    let id: UUID
    var goalID: UUID
    var date: Date
    var amount: Decimal
    var contributor: CoupleMember
    var note: String
    var createdBy: CoupleMember
    var createdAt: Date

    var isWithdrawal: Bool { amount < 0 }

    init(id: UUID = UUID(), goalID: UUID, date: Date = Date(), amount: Decimal, contributor: CoupleMember = .me,
         note: String = "", createdBy: CoupleMember = .me, createdAt: Date = Date()) {
        self.id = id; self.goalID = goalID; self.date = date; self.amount = amount
        self.contributor = contributor; self.note = note; self.createdBy = createdBy; self.createdAt = createdAt
    }
}
