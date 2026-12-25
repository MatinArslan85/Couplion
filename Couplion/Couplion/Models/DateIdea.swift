import Foundation
import Observation

enum DateBudget: String, CaseIterable, Identifiable {
    case free = "Free", low = "€", high = "€€"
    var id: String { rawValue }
    var displayName: String { self == .free ? L("Free") : rawValue }
}

enum DateMood: String, CaseIterable, Identifiable {
    case cozy = "Cozy", adventurous = "Adventurous", romantic = "Romantic", playful = "Playful"
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .cozy: L("Cozy")
        case .adventurous: L("Adventurous")
        case .romantic: L("Romantic")
        case .playful: L("Playful")
        }
    }
}

struct DateIdea: Identifiable, Hashable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let budget: DateBudget
    let mood: DateMood

    /// Built-in generic catalogue.
    static var catalogue: [DateIdea] { [
        .init(id: "sunset-walk", title: L("Sunset walk"), detail: L("Pick a route you have never taken and watch the light change."), icon: "sunset", budget: .free, mood: .romantic),
        .init(id: "blanket-fort", title: L("Blanket fort movie night"), detail: L("Build a fort, pick a film, share the snacks."), icon: "tent", budget: .free, mood: .cozy),
        .init(id: "stargazing", title: L("Stargazing"), detail: L("Find a dark spot, bring a blanket and name your own constellations."), icon: "sparkles", budget: .free, mood: .romantic),
        .init(id: "cook-together", title: L("Cook a new recipe"), detail: L("Choose something neither of you has made before."), icon: "frying.pan", budget: .low, mood: .cozy),
        .init(id: "board-games", title: L("Board game evening"), detail: L("Tea, a favorite game and friendly competition."), icon: "dice", budget: .free, mood: .playful),
        .init(id: "picnic", title: L("Park picnic"), detail: L("Pack simple food and spend an unhurried afternoon outside."), icon: "basket", budget: .low, mood: .romantic),
        .init(id: "hike", title: L("Day hike"), detail: L("Choose a trail, pack water and enjoy the view at the top."), icon: "figure.hiking", budget: .free, mood: .adventurous),
        .init(id: "pottery", title: L("Pottery class"), detail: L("Get messy and make something for your home."), icon: "hands.sparkles", budget: .high, mood: .playful),
        .init(id: "farmers-market", title: L("Farmers market stroll"), detail: L("Taste, browse and pick ingredients for dinner."), icon: "carrot", budget: .low, mood: .cozy),
        .init(id: "bike-ride", title: L("Bike ride"), detail: L("Explore a new neighborhood on two wheels."), icon: "bicycle", budget: .free, mood: .adventurous),
        .init(id: "fancy-dinner", title: L("Dinner somewhere special"), detail: L("Dress up and try a restaurant from your wish list."), icon: "fork.knife", budget: .high, mood: .romantic),
        .init(id: "karaoke", title: L("Karaoke at home"), detail: L("Queue up songs and sing with zero judgment."), icon: "music.mic", budget: .free, mood: .playful),
        .init(id: "museum", title: L("Museum afternoon"), detail: L("Pick one exhibit each to show the other."), icon: "building.columns", budget: .low, mood: .cozy),
        .init(id: "day-trip", title: L("Spontaneous day trip"), detail: L("Choose a nearby town and wander with no plan."), icon: "car", budget: .high, mood: .adventurous),
        .init(id: "photo-walk", title: L("Photo walk"), detail: L("Each take ten photos of the same walk, then compare."), icon: "camera", budget: .free, mood: .playful),
        .init(id: "spa-night", title: L("At-home spa night"), detail: L("Face masks, music and a slow evening."), icon: "leaf", budget: .low, mood: .cozy),
        .init(id: "kayak", title: L("Kayak or paddle board"), detail: L("Spend a few hours on the water together."), icon: "oar.2.crossed", budget: .high, mood: .adventurous),
        .init(id: "love-letters", title: L("Write each other letters"), detail: L("Read them aloud over dessert."), icon: "envelope", budget: .free, mood: .romantic),
        .init(id: "mini-golf", title: L("Mini golf"), detail: L("Light competition with silly rules."), icon: "flag", budget: .low, mood: .playful),
        .init(id: "wine-tasting", title: L("Tasting evening"), detail: L("Try wines, teas or chocolates and rate them together."), icon: "wineglass", budget: .high, mood: .cozy)
    ] }
}

/// Votes and matches are local (the schema has no per-user votes). Saved / done / favorited flags are
/// shared with the partner via `date_idea_states` (couple-scoped, RLS), keyed by catalogue idea id.
@Observable
final class DateIdeasStore {
    private(set) var myVotes: [String: Bool] = [:]
    private(set) var states: [String: DateIdeaState] = [:]
    private(set) var isLoading = false
    var errorMessage: String?

    @ObservationIgnored private var repo: DateIdeasRepository?
    @ObservationIgnored private var coupleID: UUID?

    func vote(_ idea: DateIdea, like: Bool) { myVotes[idea.id] = like }
    func resetMyVotes() { myVotes = [:] }

    func load(session: SessionStore) async {
        guard let couple = session.coupleID else { states = [:]; repo = nil; coupleID = nil; errorMessage = nil; return }
        if coupleID != couple { states = [:] }
        repo = DateIdeasRepository(client: session.supabase)
        coupleID = couple
        isLoading = true
        defer { isLoading = false }
        do {
            let rows = try await repo!.fetch()
            states = Dictionary(rows.map { ($0.ideaId, $0) }, uniquingKeysWith: { $1 })
            errorMessage = nil
        } catch is CancellationError {
        } catch {
            errorMessage = (error as? AppError)?.message ?? AppError.generic.message
        }
    }

    func isSaved(_ idea: DateIdea) -> Bool { states[idea.id]?.saved ?? false }
    func isDone(_ idea: DateIdea) -> Bool { states[idea.id]?.done ?? false }
    func isFavorite(_ idea: DateIdea) -> Bool { states[idea.id]?.favorited ?? false }

    func setSaved(_ idea: DateIdea, _ value: Bool) { mutate(idea) { $0.saved = value } }
    func setDone(_ idea: DateIdea, _ value: Bool) { mutate(idea) { $0.done = value } }
    func setFavorite(_ idea: DateIdea, _ value: Bool) { mutate(idea) { $0.favorited = value } }

    private func mutate(_ idea: DateIdea, _ change: (inout DateIdeaState) -> Void) {
        guard let repo, let coupleID else { return }
        let old = states[idea.id]
        var new = old ?? DateIdeaState(ideaId: idea.id, saved: false, done: false, favorited: false)
        change(&new)
        states[idea.id] = new
        Task {
            do { try await repo.save(coupleID: coupleID, state: new); errorMessage = nil }
            catch {
                states[idea.id] = old
                if !(error is CancellationError) { errorMessage = (error as? AppError)?.message ?? AppError.generic.message }
            }
        }
    }

    /// Stand-in for the partner's vote until per-user votes exist in the backend; deterministic.
    private func partnerLikes(_ idea: DateIdea) -> Bool {
        idea.id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 3 != 0
    }

    /// Only ideas both liked. Partner's votes are never exposed otherwise.
    var matches: [DateIdea] {
        DateIdea.catalogue.filter { myVotes[$0.id] == true && partnerLikes($0) }
    }

    func deck(budget: DateBudget?, mood: DateMood?) -> [DateIdea] {
        DateIdea.catalogue.filter {
            myVotes[$0.id] == nil && (budget == nil || $0.budget == budget) && (mood == nil || $0.mood == mood)
        }
    }
}
