import Foundation

/// Account deletion with a cancellable 30-day grace period (PD-17). Server RPCs: request/cancel/my_account_deletion.
final class AccountDeletionRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private struct Envelope: Decodable {
        let ok: Bool
        let code: String?
        let pending: Bool?
        let scheduledFor: Date?
    }

    private func call(_ name: String) async throws -> Envelope {
        let env = try await client.rpc(name, params: nil, as: Envelope.self)
        if !env.ok { throw PairingRepository.error(for: env.code) }
        return env
    }

    /// Scheduled deletion date, or nil when no deletion is pending.
    func status() async throws -> Date? {
        let env = try await call("my_account_deletion")
        return env.pending == true ? env.scheduledFor : nil
    }

    func request() async throws -> Date? { try await call("request_account_deletion").scheduledFor }

    func cancel() async throws { _ = try await call("cancel_account_deletion") }
}
