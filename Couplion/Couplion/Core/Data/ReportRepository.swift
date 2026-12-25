import Foundation

enum ReportReason: String, CaseIterable, Identifiable {
    case abuse, harassment, unsafe, spam, other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .abuse: L("Abusive or hateful")
        case .harassment: L("Harassment or pressure")
        case .unsafe: L("Makes me feel unsafe")
        case .spam: L("Spam")
        case .other: L("Something else")
        }
    }
}

/// Write-only reports to the Couplion team (server RPC `report_content`, 20 per day). The partner is never notified.
final class ReportRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private struct Params: Encodable { let pKind: String; let pTargetId: UUID; let pReason: String }
    private struct Envelope: Decodable { let ok: Bool; let code: String? }

    func report(kind: String, targetID: UUID, reason: ReportReason) async throws {
        let env = try await client.rpc("report_content", params: Params(pKind: kind, pTargetId: targetID, pReason: reason.rawValue), as: Envelope.self)
        if !env.ok { throw PairingRepository.error(for: env.code) }
    }
}
