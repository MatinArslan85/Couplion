import Foundation

nonisolated struct Partner: Equatable {
    let id: UUID
    let displayName: String
    let avatarPath: String?
    let timezone: String?
}

nonisolated enum PairingStatus: Equatable {
    case none
    /// `invitationID`/`expiresAt` are nil when the pending space has no live invitation.
    case pending(invitationID: UUID?, expiresAt: Date?)
    case active(coupleID: UUID, partner: Partner, startDate: Date?)
}

/// One-time invite code. Held in memory only; description is redacted so it can't leak into logs.
nonisolated struct CreatedInvitation: Equatable, CustomStringConvertible, CustomDebugStringConvertible {
    let id: UUID
    let token: String
    let expiresAt: Date
    var description: String { "CreatedInvitation(<redacted>)" }
    var debugDescription: String { description }
}

nonisolated struct InvitationPreview: Equatable {
    let inviterDisplayName: String
    let expiresAt: Date?
}

final class PairingRepository {
    private let client: SupabaseClient
    init(client: SupabaseClient) { self.client = client }

    private struct PartnerDTO: Decodable { let id: UUID; let displayName: String; let avatarPath: String?; let timezone: String? }
    private struct Envelope: Decodable {
        let ok: Bool
        let code: String?
        let status: String?
        let coupleId: UUID?
        let partner: PartnerDTO?
        let relationshipStartDate: String?
        let invitationId: UUID?
        let invitationExpiresAt: Date?
        let token: String?
        let expiresAt: Date?
        let inviterDisplayName: String?
    }
    private struct TokenParam: Encodable { let pToken: String }
    private struct InvitationParam: Encodable { let pInvitationId: UUID }

    private func call(_ name: String, _ params: (any Encodable)? = nil) async throws -> Envelope {
        let env = try await client.rpc(name, params: params, as: Envelope.self)
        if !env.ok { throw Self.error(for: env.code) }
        return env
    }

    func myPairingState() async throws -> PairingStatus {
        let env = try await call("my_pairing_state")
        switch env.status {
        case "active":
            guard let cid = env.coupleId, let p = env.partner else { throw AppError.decoding }
            return .active(coupleID: cid,
                           partner: Partner(id: p.id, displayName: p.displayName, avatarPath: p.avatarPath, timezone: p.timezone),
                           startDate: env.relationshipStartDate.flatMap(ServerDate.parseDay))
        case "pending": return .pending(invitationID: env.invitationId, expiresAt: env.invitationExpiresAt)
        case "none": return .none
        default: throw AppError.decoding
        }
    }

    func createInvitation() async throws -> CreatedInvitation {
        let env = try await call("create_invitation")
        guard let id = env.invitationId, let token = env.token, let exp = env.expiresAt else { throw AppError.decoding }
        return CreatedInvitation(id: id, token: token, expiresAt: exp)
    }

    func previewInvitation(token: String) async throws -> InvitationPreview {
        let env = try await call("preview_invitation", TokenParam(pToken: token))
        guard let name = env.inviterDisplayName else { throw AppError.decoding }
        return InvitationPreview(inviterDisplayName: name, expiresAt: env.expiresAt)
    }

    func acceptInvitation(token: String) async throws {
        _ = try await call("accept_invitation", TokenParam(pToken: token))
    }

    func revokeInvitation(id: UUID) async throws {
        _ = try await call("revoke_invitation", InvitationParam(pInvitationId: id))
    }

    func leaveCouple() async throws {
        _ = try await call("leave_couple")
    }

    /// Calm, non-leaky copy per server error code.
    nonisolated static func error(for code: String?) -> AppError {
        let c = code ?? "UNKNOWN"
        let msg: String
        switch c {
        case "AUTH_REQUIRED": msg = L("Please log in to continue.")
        case "VALIDATION_FAILED": msg = L("Please finish setting up your profile first.")
        case "USER_ALREADY_PAIRED": msg = L("You're already connected with a partner.")
        case "RATE_LIMITED": msg = L("Too many attempts. Please wait a while and try again.")
        case "INVITE_INVALID": msg = L("That code doesn't look right. Check it and try again.")
        case "INVITE_REVOKED": msg = L("That invitation was cancelled. Ask your partner for a new code.")
        case "INVITE_ALREADY_USED": msg = L("That invitation has already been used.")
        case "INVITE_EXPIRED": msg = L("That invitation has expired. Ask your partner for a new code.")
        case "COUPLE_FULL": msg = L("That space already has two members.")
        case "NOT_COUPLE_MEMBER": msg = L("You're not currently paired with anyone.")
        default: return .generic
        }
        return AppError(code: c, message: msg)
    }
}
