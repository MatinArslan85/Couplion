import SwiftUI
import Observation

struct HomeDailyQuestion: Equatable {
    let number: Int
    var text: String
    /// Title of the pack this question came from (nil = unspecified).
    var packTitle: String?
    let hoursLeft: Int
    var userAnswered: Bool
    var partnerAnswered: Bool
    private let partnerAnswerText: String?
    var myAnswerText: String?

    init(number: Int, text: String, hoursLeft: Int, userAnswered: Bool, partnerAnswered: Bool, partnerAnswerText: String? = nil, packTitle: String? = nil, myAnswerText: String? = nil) {
        self.packTitle = packTitle
        self.myAnswerText = myAnswerText
        self.number = number; self.text = text; self.hoursLeft = hoursLeft
        self.userAnswered = userAnswered; self.partnerAnswered = partnerAnswered
        self.partnerAnswerText = partnerAnswerText
    }

    var isRevealed: Bool { userAnswered && partnerAnswered }
    /// Partner's answer is never exposed until both partners have answered.
    var visiblePartnerAnswer: String? { isRevealed ? partnerAnswerText : nil }
}

struct HomeMilestone: Equatable {
    let month: String
    let day: String
    let daysLeft: Int
    let title: String
    let subtitle: String
}

struct HomeActivity: Identifiable, Equatable {
    let id = UUID()
    let systemImage: String
    let title: String
    let detail: String
}

struct HomeSnapshot: Equatable {
    var partnerName: String?
    var startDate: Date?
    var question: HomeDailyQuestion?
    var milestone: HomeMilestone?
    var recent: [HomeActivity] = []

    var isPaired: Bool { partnerName != nil }
    static let unpaired = HomeSnapshot()
}

enum HomeLoadState: Equatable {
    case loading
    case loaded(HomeSnapshot)
    case failed(String)
}

@Observable
final class HomeViewModel {
    var state: HomeLoadState

    init(state: HomeLoadState = .loading) { self.state = state }

    /// Uses the real pairing state (partner name, couple start date). Unpaired shows the invite CTA.
    /// The daily question is pushed in via `setQuestion` (DailyQuestionStore). TODO(backend): milestones and activity.
    func load(partnerName: String?, startDate: Date?) async {
        var snap: HomeSnapshot
        if case .loaded(let existing) = state { snap = existing } else { snap = .unpaired }
        snap.partnerName = partnerName
        snap.startDate = partnerName == nil ? nil : startDate
        if partnerName == nil { snap.question = nil; snap.milestone = nil; snap.recent = [] }
        state = .loaded(snap)
    }

    func daysTogether(from start: Date, now: Date = .now) -> Int {
        max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: start), to: Calendar.current.startOfDay(for: now)).day ?? 0)
    }

    /// Shows the server's daily question (text mapped from the app's pack catalog). Nil hides the card.
    func setQuestion(_ state: DailyQuestionState?, now: Date = .now) {
        guard case .loaded(var snap) = self.state else { return }
        snap.question = state.map { q in
            HomeDailyQuestion(number: q.number, text: q.text, hoursLeft: Self.hoursLeftToday(now: now),
                              userAnswered: q.userAnswered, partnerAnswered: q.partnerAnswered,
                              partnerAnswerText: q.partnerAnswer, packTitle: q.pack.title, myAnswerText: q.myAnswer)
        }
        self.state = .loaded(snap)
    }

    /// Hours until local midnight (approximation of the couple's day end).
    static func hoursLeftToday(now: Date = .now) -> Int {
        let cal = Calendar.current
        guard let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) else { return 0 }
        return max(0, Int((end.timeIntervalSince(now) / 3600).rounded(.up)))
    }

    static func greeting(hour: Int = Calendar.current.component(.hour, from: .now)) -> String {
        switch hour {
        case 5..<12: L("Good morning")
        case 12..<18: L("Good afternoon")
        default: L("Good evening")
        }
    }
}

// MARK: - Sample data (previews only)

extension HomeSnapshot {
    static var sample: HomeSnapshot {
        HomeSnapshot(
            partnerName: "Liam",
            startDate: Calendar.current.date(byAdding: .day, value: -742, to: .now),
            question: HomeDailyQuestion(number: 328, text: "What is one little thing I do that makes you smile?", hoursLeft: 18, userAnswered: false, partnerAnswered: true, partnerAnswerText: "The way you hum while cooking."),
            milestone: HomeMilestone(month: "Nov", day: "2", daysLeft: 12, title: "Liam’s 27th Birthday", subtitle: "Plan something thoughtful together"),
            recent: [HomeActivity(systemImage: "photo", title: "Liam added a photo to Paris Trip 2023", detail: "2 hours ago")]
        )
    }
}
