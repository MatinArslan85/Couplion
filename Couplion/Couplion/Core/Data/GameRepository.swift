import Foundation

/// Minimal JSON tree for the `state` / `last_move` jsonb columns. Decoded through the client decoder, so object keys arrive
/// camelCased (convertFromSnakeCase) and re-encode/decode into the same Swift property names.
nonisolated enum JSONValue: Codable, Equatable, Sendable {
    case null, bool(Bool), int(Int), double(Double), string(String), array([JSONValue]), object([String: JSONValue])

    private struct Key: CodingKey {
        var stringValue: String; var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    init(from decoder: Decoder) throws {
        if let c = try? decoder.container(keyedBy: Key.self) {
            var o: [String: JSONValue] = [:]
            for k in c.allKeys { o[k.stringValue] = try c.decode(JSONValue.self, forKey: k) }
            self = .object(o); return
        }
        if var a = try? decoder.unkeyedContainer() {
            var arr: [JSONValue] = []
            while !a.isAtEnd { arr.append(try a.decode(JSONValue.self)) }
            self = .array(arr); return
        }
        let s = try decoder.singleValueContainer()
        if s.decodeNil() { self = .null }
        else if let b = try? s.decode(Bool.self) { self = .bool(b) }
        else if let i = try? s.decode(Int.self) { self = .int(i) }
        else if let d = try? s.decode(Double.self) { self = .double(d) }
        else { self = .string(try s.decode(String.self)) }
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case .null: var c = encoder.singleValueContainer(); try c.encodeNil()
        case .bool(let v): var c = encoder.singleValueContainer(); try c.encode(v)
        case .int(let v): var c = encoder.singleValueContainer(); try c.encode(v)
        case .double(let v): var c = encoder.singleValueContainer(); try c.encode(v)
        case .string(let v): var c = encoder.singleValueContainer(); try c.encode(v)
        case .array(let v): var c = encoder.unkeyedContainer(); for e in v { try c.encode(e) }
        case .object(let v):
            var c = encoder.container(keyedBy: Key.self)
            for (k, e) in v { try c.encode(e, forKey: Key(stringValue: k)) }
        }
    }

    /// Builds a tree from an Encodable using the client encoder + decoder (the same path as a server round trip).
    static func from<T: Encodable>(_ value: T) -> JSONValue? {
        guard let data = try? SupabaseClient.encoder.encode(value) else { return nil }
        return try? SupabaseClient.decoder.decode(JSONValue.self, from: data)
    }

    func decoded<T: Decodable>(_ type: T.Type) -> T? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

nonisolated enum GameType: String, CaseIterable, Sendable {
    case ticTacToe = "tic_tac_toe", shortNardy = "short_nardy", longNardy = "long_nardy"
    var title: String {
        switch self { case .ticTacToe: L("Tic-Tac-Toe"); case .shortNardy: L("Qısa nərd"); case .longNardy: L("Uzun nərd") }
    }
}

/// A `game_sessions` row. player1 plays X / white; player2 plays O / black.
nonisolated struct ServerGame: Decodable, Equatable, Sendable, Identifiable {
    let id: UUID
    let gameType: String
    var status: String          // waiting | active | finished | abandoned
    let player1Id: UUID
    let player2Id: UUID
    var state: JSONValue
    var turnUserId: UUID?
    var version: Int
    var winnerId: UUID?
    var resignedBy: UUID?

    var type: GameType? { GameType(rawValue: gameType) }
    var isOpen: Bool { status == "waiting" || status == "active" }
}

nonisolated struct GameEnvelope: Decodable, Sendable {
    let ok: Bool
    let code: String?
    let id: UUID?
    let status: String?
    let version: Int?
    let turnUserId: UUID?
    let winnerId: UUID?
}

nonisolated enum GameError {
    static var versionConflict: AppError { AppError(code: "VERSION_CONFLICT", message: L("Your partner's move came in first. The board has been updated.")) }
    static func map(_ code: String?) -> AppError {
        switch code {
        case "AUTH_REQUIRED": return .unauthorized
        case "NOT_YOUR_TURN": return AppError(code: code!, message: L("It's not your turn yet."))
        case "VERSION_CONFLICT": return versionConflict
        case "GAME_ALREADY_OPEN": return AppError(code: code!, message: L("There's already an open game of this kind. Open it from Together."))
        case "NO_PARTNER", "NOT_COUPLE_MEMBER": return AppError(code: code!, message: L("Online games need you and your partner to be paired."))
        case "GAME_NOT_ACTIVE": return AppError(code: code!, message: L("This game is no longer active."))
        case "GAME_NOT_JOINABLE": return AppError(code: code!, message: L("This game can't be joined any more."))
        case "NOT_FOUND": return AppError(code: code!, message: L("That game no longer exists."))
        case "VALIDATION_FAILED": return AppError(code: code!, message: L("That move couldn't be saved. Please try again."))
        default: return .generic
        }
    }
}

/// Request shapes:
/// - GET  /rest/v1/game_sessions?select=<columns>&game_type=eq.<type>&order=created_at.desc&limit=1   (latest of a type)
/// - GET  /rest/v1/game_sessions?select=<columns>&id=eq.<id>
/// - GET  /rest/v1/game_sessions?select=<columns>&status=in.(waiting,active)&order=created_at.desc     (open games)
/// - RPC  create_game {p_game_type, p_initial_state}  join_game {p_game_id}  resign_game {p_game_id}
/// - RPC  submit_move {p_game_id, p_expected_version, p_move, p_new_state, p_finished, p_winner?, p_keep_turn}
final class GameRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private static let columns = "id,game_type,status,player1_id,player2_id,state,turn_user_id,version,winner_id,resigned_by"

    func latest(of type: GameType) async throws -> ServerGame? {
        try await client.send("GET", "/rest/v1/game_sessions", query: [
            .init(name: "select", value: Self.columns),
            .init(name: "game_type", value: "eq.\(type.rawValue)"),
            .init(name: "order", value: "created_at.desc"),
            .init(name: "limit", value: "1")
        ], as: [ServerGame].self).first
    }

    func open() async throws -> [ServerGame] {
        try await client.send("GET", "/rest/v1/game_sessions", query: [
            .init(name: "select", value: Self.columns),
            .init(name: "status", value: "in.(waiting,active)"),
            .init(name: "order", value: "created_at.desc"),
            .init(name: "limit", value: "10")
        ], as: [ServerGame].self)
    }

    private struct CreateParams<S: Encodable>: Encodable { let pGameType: String; let pInitialState: S }
    private struct IDParams: Encodable { let pGameId: UUID }
    private struct MoveParams<M: Encodable, S: Encodable>: Encodable {
        let pGameId: UUID; let pExpectedVersion: Int; let pMove: M; let pNewState: S
        let pFinished: Bool; let pWinner: UUID?; let pKeepTurn: Bool
    }

    private func check(_ env: GameEnvelope) throws -> GameEnvelope {
        if env.ok { return env }
        throw GameError.map(env.code)
    }

    func create<S: Encodable>(type: GameType, initial: S) async throws -> GameEnvelope {
        try check(try await client.rpc("create_game", params: CreateParams(pGameType: type.rawValue, pInitialState: initial), as: GameEnvelope.self))
    }

    func join(id: UUID) async throws -> GameEnvelope {
        try check(try await client.rpc("join_game", params: IDParams(pGameId: id), as: GameEnvelope.self))
    }

    func resign(id: UUID) async throws -> GameEnvelope {
        try check(try await client.rpc("resign_game", params: IDParams(pGameId: id), as: GameEnvelope.self))
    }

    func submit<M: Encodable, S: Encodable>(id: UUID, expectedVersion: Int, move: M, newState: S,
                                            finished: Bool, winner: UUID?, keepTurn: Bool) async throws -> GameEnvelope {
        try check(try await client.rpc("submit_move", params: MoveParams(
            pGameId: id, pExpectedVersion: expectedVersion, pMove: move, pNewState: newState,
            pFinished: finished, pWinner: winner, pKeepTurn: keepTurn), as: GameEnvelope.self))
    }
}
