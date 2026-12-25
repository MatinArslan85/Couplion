import Foundation
import Observation

struct QuestionPack: Identifiable, Equatable {
    let id: String
    let title: String
    let blurb: String
    let systemImage: String
    /// Data only. TODO(product decision): which packs are Premium; no gating applied today.
    let isPremium: Bool
    let questions: [String]

    /// Deterministic question for a given question number (1-based).
    func question(forNumber n: Int) -> String {
        questions[((max(n, 1) - 1) % questions.count + questions.count) % questions.count]
    }

    static var dailyClassics: QuestionPack { QuestionPack(id: "classics", title: L("Daily Classics"), blurb: L("Gentle, everyday get-to-know-you questions."), systemImage: "sun.max", isPremium: false, questions: [
        L("What is one little thing I do that makes you smile?"),
        L("What was the best part of your day so far?"),
        L("What is a small moment from this week you want to remember?"),
        L("What song makes you think of us?"),
        L("What is something you are looking forward to?"),
        L("What is a meal you could happily eat together every week?"),
        L("What made you laugh most recently?"),
        L("What is one thing you appreciated about me this week?")]) }
    static var loveLanguages: QuestionPack { QuestionPack(id: "love-languages", title: L("Love Languages"), blurb: L("How each of you likes to give and feel care."), systemImage: "heart.text.square", isPremium: false, questions: [
        L("When do you feel most cared for?"),
        L("What kind of kind words mean the most to you?"),
        L("What is a way I could help that would feel like a gift?"),
        L("What is your favorite way to spend quality time with me?"),
        L("Is there a small gesture that always lifts your mood?"),
        L("How do you like to be comforted after a hard day?"),
        L("What is the most thoughtful thing someone has done for you?"),
        L("How do you like to show care when words are hard?")]) }
    static var deeperTalks: QuestionPack { QuestionPack(id: "deeper", title: L("Deeper Talks"), blurb: L("Slower questions for a quiet evening."), systemImage: "moon.stars", isPremium: false, questions: [
        L("What is something you are still figuring out about yourself?"),
        L("What does a good life look like to you in ten years?"),
        L("What is a fear you would like me to understand better?"),
        L("What is a value you want us to always protect?"),
        L("When did you last feel truly at peace?"),
        L("What is something you are proud of that few people know?"),
        L("What would you like us to try together this year?"),
        L("What do you need more of from life right now?")]) }
    static var playful: QuestionPack { QuestionPack(id: "playful", title: L("Playful"), blurb: L("Light, silly and imaginative."), systemImage: "sparkles", isPremium: false, questions: [
        L("If we could teleport anywhere for lunch, where would we go?"),
        L("Which movie character would be our couple alter ego?"),
        L("What would our theme song be?"),
        L("What superpower would be most useful on a lazy Sunday?"),
        L("If we opened a tiny shop together, what would it sell?"),
        L("What is the funniest thing we have ever gotten lost doing?"),
        L("Which animal best matches each of our personalities?"),
        L("What would we name a pet goldfish?")]) }

    static var all: [QuestionPack] { [.dailyClassics, .loveLanguages, .deeperTalks, .playful] }
    static func pack(id: String) -> QuestionPack { all.first { $0.id == id } ?? .dailyClassics }
}

/// Which pack feeds FUTURE daily questions. It is a Couple Space setting on the server (`couple_settings`),
/// so both partners see the same choice. Today's question keeps the pack it was created with.
/// Premium gating is client-side (see `isLocked`), driven by CoupleEntitlement.
@Observable
final class QuestionPackStore {
    var activePackID: String = QuestionPack.dailyClassics.id
    var isLoading = false
    var errorMessage: String?

    @ObservationIgnored private var repository: DailyQuestionRepository?
    var activePack: QuestionPack { .pack(id: activePackID) }

    init() {}

    func isLocked(_ pack: QuestionPack, entitlement: CoupleEntitlement) -> Bool { pack.isPremium && !entitlement.isPremium }

    func load(session: SessionStore) async {
        let repo = DailyQuestionRepository(client: session.supabase)
        repository = repo
        guard let cid = session.coupleID else { activePackID = QuestionPack.dailyClassics.id; errorMessage = nil; return }
        isLoading = true; defer { isLoading = false }
        do {
            let id = try await repo.fetchActivePack(coupleID: cid)
            activePackID = id ?? QuestionPack.dailyClassics.id
            errorMessage = nil
        } catch is CancellationError {
        } catch { errorMessage = (error as? AppError)?.message ?? AppError.generic.message }
    }

    /// Optimistic; rolled back if the server rejects it.
    func select(_ id: String) async {
        let previous = activePackID
        guard id != previous else { return }
        activePackID = id
        guard let repo = repository else { return }
        do { try await repo.setActivePack(id); errorMessage = nil }
        catch {
            activePackID = previous
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }
}

/// One daily question as shown to me. The partner's answer is present only once the server has revealed it.
struct DailyQuestionState: Equatable, Identifiable {
    let id: UUID
    let day: String
    let number: Int
    let packID: String
    let myAnswer: String?
    let partnerAnswered: Bool
    let partnerAnswer: String?

    var pack: QuestionPack { .pack(id: packID) }
    /// Text lives in the app catalog: (pack, number) wrapped modulo pack size.
    var text: String { pack.question(forNumber: number) }
    var userAnswered: Bool { myAnswer != nil }
    var isRevealed: Bool { userAnswered && partnerAnswered && partnerAnswer != nil }

    init(_ s: ServerDailyState) {
        id = s.question.id; day = s.question.day; number = s.question.questionNumber; packID = s.question.packId
        myAnswer = s.myAnswer?.text; partnerAnswered = s.partnerAnswered
        partnerAnswer = s.revealed ? s.partnerAnswer?.text : nil
    }
}

/// Today's question, answer submission and revealed history.
@Observable
final class DailyQuestionStore {
    var today: DailyQuestionState?
    var history: [DailyQuestionState] = []
    var isLoading = false
    var isSubmitting = false
    var errorMessage: String?
    private(set) var hasLoaded = false

    @ObservationIgnored private var repository: DailyQuestionRepository?
    @ObservationIgnored private var loadToken = UUID()

    init() {}

    func load(session: SessionStore) async {
        let repo = DailyQuestionRepository(client: session.supabase)
        repository = repo
        guard session.coupleID != nil else { today = nil; history = []; hasLoaded = false; errorMessage = nil; return }
        let token = UUID(); loadToken = token
        isLoading = true
        defer { if loadToken == token { isLoading = false } }
        do {
            let s = try await repo.today()
            guard loadToken == token else { return }
            today = DailyQuestionState(s)
            errorMessage = nil; hasLoaded = true
        } catch is CancellationError {
        } catch {
            guard loadToken == token else { return }
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    func loadHistory() async {
        guard let repo = repository else { return }
        do { history = try await repo.history().map(DailyQuestionState.init); errorMessage = nil }
        catch is CancellationError {}
        catch { errorMessage = (error as? AppError)?.message ?? AppError.generic.message }
    }

    /// Returns true on success. The server decides what is revealed; we only render its state.
    @discardableResult
    func submit(_ answer: String) async -> Bool {
        let text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let repo = repository, let q = today, !text.isEmpty, !isSubmitting else { return false }
        isSubmitting = true; defer { isSubmitting = false }
        do {
            today = DailyQuestionState(try await repo.submit(questionID: q.id, answer: text))
            errorMessage = nil
            return true
        } catch {
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
            return false
        }
    }
}
