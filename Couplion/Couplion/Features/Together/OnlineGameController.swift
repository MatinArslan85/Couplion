import Foundation
import Observation

/// Drives one online game (of one type) between the two partners via `game_sessions`.
/// The rules engines stay in the app: the mover validates locally, then submits the resulting state.
/// The opponent receives updates by polling (`refresh()` every ~3s while the game screen is open; Realtime is out of scope).
@Observable
final class OnlineGameController {
    let type: GameType
    private(set) var game: ServerGame?
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var isBusy = false
    private(set) var isOffline = false
    var errorMessage: String?
    private(set) var partnerName = L("Your partner")

    @ObservationIgnored private var repo: GameRepository?
    @ObservationIgnored private var myID: UUID?

    init(type: GameType) { self.type = type }

    func bind(session: SessionStore) {
        repo = GameRepository(client: session.supabase)
        myID = session.userID.flatMap(UUID.init(uuidString:))
        partnerName = session.partnerName ?? L("Your partner")
    }

    // MARK: Derived

    var isFirstPlayer: Bool { game?.player1Id == myID }
    var isPlayer2: Bool { game?.player2Id == myID }
    var isMyTurn: Bool { game?.status == "active" && game?.turnUserId == myID && !isBusy }
    var iWon: Bool { game?.winnerId != nil && game?.winnerId == myID }
    var partnerWon: Bool { game?.winnerId != nil && game?.winnerId != myID }
    var syncKey: String { game.map { "\($0.id.uuidString)-\($0.version)-\($0.status)" } ?? "none" }
    func userID(firstPlayer: Bool) -> UUID? { firstPlayer ? game?.player1Id : game?.player2Id }
    func state<T: Decodable>(as t: T.Type) -> T? { game?.state.decoded(t) }

    // MARK: Loading / polling

    /// `quiet` = background poll: failures only flip `isOffline` instead of showing an error.
    func refresh(quiet: Bool = false) async {
        guard let repo, !isBusy else { return }
        if !quiet { isLoading = true }
        defer { isLoading = false }
        do {
            let latest = try await repo.latest(of: type)
            if latest != game { game = latest }
            hasLoaded = true
            isOffline = false
            if !quiet { errorMessage = nil }
        } catch is CancellationError {
        } catch {
            if quiet { isOffline = true } else { errorMessage = message(error); hasLoaded = true }
        }
    }

    /// Polls every ~3 seconds until the surrounding task is cancelled (the screen disappears) or the game is over.
    func poll() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(3))
            if Task.isCancelled { break }
            if let g = game, !g.isOpen { continue }
            await refresh(quiet: true)
        }
    }

    // MARK: Actions

    func create<S: Encodable>(initial: S) async {
        guard let repo else { return }
        isBusy = true; defer { isBusy = false }
        do { _ = try await repo.create(type: type, initial: initial); errorMessage = nil }
        catch { errorMessage = message(error) }
        isBusy = false
        await refresh()
    }

    func join() async {
        guard let repo, let id = game?.id else { return }
        isBusy = true; defer { isBusy = false }
        do { _ = try await repo.join(id: id); errorMessage = nil }
        catch { errorMessage = message(error) }
        isBusy = false
        await refresh()
    }

    /// Resigns an active game or cancels a waiting one.
    func resign() async {
        guard let repo, let id = game?.id else { return }
        isBusy = true; defer { isBusy = false }
        do { _ = try await repo.resign(id: id); errorMessage = nil }
        catch { errorMessage = message(error) }
        isBusy = false
        await refresh()
    }

    /// Submits the state after a locally validated move. Returns true when accepted. On any failure the latest server state is
    /// fetched (VERSION_CONFLICT included) and the caller should re-sync its local board from `game`.
    func submit<M: Encodable, S: Encodable>(move: M, newState: S, finished: Bool, winnerIsFirstPlayer: Bool?, keepTurn: Bool) async -> Bool {
        guard let repo, let g = game, g.status == "active", g.turnUserId == myID else { return false }
        let winner: UUID? = winnerIsFirstPlayer.map { $0 ? g.player1Id : g.player2Id }
        isBusy = true
        do {
            let env = try await repo.submit(id: g.id, expectedVersion: g.version, move: move, newState: newState,
                                            finished: finished, winner: winner, keepTurn: keepTurn)
            var next = g
            next.version = env.version ?? g.version + 1
            next.status = env.status ?? (finished ? "finished" : "active")
            next.turnUserId = finished ? nil : (keepTurn ? myID : (g.player1Id == myID ? g.player2Id : g.player1Id))
            next.winnerId = finished ? winner : nil
            if let s = JSONValue.from(newState) { next.state = s }
            game = next
            errorMessage = nil
            isBusy = false
            return true
        } catch {
            errorMessage = message(error)
            isBusy = false
            await refresh(quiet: true)
            return false
        }
    }

    private func message(_ error: Error) -> String { (error as? AppError)?.message ?? AppError.generic.message }
}

/// Small description of a move sent as `p_move` (informational: the new state is authoritative).
struct GameMoveInfo: Encodable {
    var kind: String            // "play" | "roll" | "move"
    var from: String? = nil
    var to: String? = nil
    var die: Int? = nil
    var cell: Int? = nil
}

/// Open games for the Together screen (active games and invitations).
@Observable
final class OpenGamesStore {
    private(set) var games: [ServerGame] = []
    private(set) var myID: UUID?
    private(set) var isLoading = false
    var errorMessage: String?

    func load(session: SessionStore) async {
        guard session.coupleID != nil else { games = []; errorMessage = nil; return }
        myID = session.userID.flatMap(UUID.init(uuidString:))
        isLoading = true; defer { isLoading = false }
        do { games = try await GameRepository(client: session.supabase).open(); errorMessage = nil }
        catch is CancellationError {}
        catch { errorMessage = (error as? AppError)?.message ?? AppError.generic.message }
    }

    var invitations: [ServerGame] { games.filter { $0.status == "waiting" && $0.player2Id == myID } }
    var active: [ServerGame] { games.filter { !($0.status == "waiting" && $0.player2Id == myID) } }
}
