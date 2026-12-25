import Foundation

nonisolated struct ServerDailyQuestion: Decodable, Equatable {
    let id: UUID
    let day: String
    let questionNumber: Int
    let packId: String
}
nonisolated struct ServerDailyAnswer: Decodable, Equatable { let text: String }

/// State of one daily question for the caller. `partnerAnswer` is non-nil ONLY when both have answered (server rule).
nonisolated struct ServerDailyState: Decodable, Equatable {
    let question: ServerDailyQuestion
    let myAnswer: ServerDailyAnswer?
    let partnerAnswered: Bool
    let revealed: Bool
    let partnerAnswer: ServerDailyAnswer?
}

/// RPC envelope: `ok`/`code` plus (for get/submit) the state fields flattened, or `items` (history).
nonisolated struct ServerDailyResult: Decodable {
    let ok: Bool
    let code: String?
    let question: ServerDailyQuestion?
    let myAnswer: ServerDailyAnswer?
    let partnerAnswered: Bool?
    let revealed: Bool?
    let partnerAnswer: ServerDailyAnswer?
    let items: [ServerDailyState]?

    var state: ServerDailyState? {
        guard let question else { return nil }
        return ServerDailyState(question: question, myAnswer: myAnswer, partnerAnswered: partnerAnswered ?? false,
                                revealed: revealed ?? false, partnerAnswer: partnerAnswer)
    }
}

nonisolated struct ServerCoupleSettings: Decodable { let activePackId: String }

/// Daily question + active pack. Question TEXT is not on the server: the app maps
/// (pack_id, question_number) -> text from its own catalog.
///
/// Requests (all POST /rest/v1/rpc/<name>):
///  - get_daily_question {}                         creates today's question idempotently, returns state
///  - submit_daily_answer {p_question_id, p_answer} create/edit own answer (LOCKED once both answered)
///  - list_daily_history {p_limit}                  only questions both answered
///  - set_active_pack {p_pack_id}                   applies to FUTURE questions only
///  - GET /rest/v1/couple_settings?select=active_pack_id&couple_id=eq.<couple>   (no row = default "classics")
final class DailyQuestionRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private struct SubmitParams: Encodable { let pQuestionId: UUID; let pAnswer: String }
    private struct HistoryParams: Encodable { let pLimit: Int }
    private struct PackParams: Encodable { let pPackId: String }

    func today() async throws -> ServerDailyState {
        let r = try await client.rpc("get_daily_question", as: ServerDailyResult.self)
        guard r.ok else { throw AppError.fromRPC(code: r.code) }
        guard let s = r.state else { throw AppError.decoding }
        return s
    }

    func submit(questionID: UUID, answer: String) async throws -> ServerDailyState {
        let r = try await client.rpc("submit_daily_answer", params: SubmitParams(pQuestionId: questionID, pAnswer: answer), as: ServerDailyResult.self)
        guard r.ok else { throw AppError.fromRPC(code: r.code) }
        guard let s = r.state else { throw AppError.decoding }
        return s
    }

    func history(limit: Int = 30) async throws -> [ServerDailyState] {
        let r = try await client.rpc("list_daily_history", params: HistoryParams(pLimit: limit), as: ServerDailyResult.self)
        guard r.ok else { throw AppError.fromRPC(code: r.code) }
        return r.items ?? []
    }

    func setActivePack(_ id: String) async throws {
        let r = try await client.rpc("set_active_pack", params: PackParams(pPackId: id), as: ServerDailyResult.self)
        if !r.ok { throw AppError.fromRPC(code: r.code) }
    }

    func fetchActivePack(coupleID: UUID) async throws -> String? {
        let rows = try await client.send("GET", "/rest/v1/couple_settings",
                                         query: [.init(name: "select", value: "active_pack_id"),
                                                 .init(name: "couple_id", value: "eq.\(coupleID.uuidString)")],
                                         as: [ServerCoupleSettings].self)
        return rows.first?.activePackId
    }
}
