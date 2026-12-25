import Foundation
import Observation

/// View state for the invite / enter-code screen.
/// SECURITY: invite tokens live only in this object's memory. They are never logged,
/// sent to analytics or written to Keychain/UserDefaults.
/// TODO: deep links (couplion://join/<token> or universal link) need an Info.plist URL type; out of scope.
@Observable
final class InviteViewModel {
    enum Tab: String, CaseIterable { case invite = "Invite partner", haveCode = "I have a code"
        var title: String { switch self { case .invite: L("Invite partner"); case .haveCode: L("I have a code") } }
    }

    var tab: Tab = .invite
    var created: CreatedInvitation?
    var isWorking = false
    var errorMessage: String?

    var codeInput = ""
    var codeError: String?

    /// Normalised token: whitespace removed (copy/paste often adds spaces or newlines).
    var normalizedCode: String { codeInput.filter { !$0.isWhitespace } }

    func createInvitation(session: SessionStore) async {
        guard !isWorking else { return }
        isWorking = true; errorMessage = nil
        defer { isWorking = false }
        do {
            created = try await session.pairing.createInvitation()
            try? await session.loadPairing()
        } catch let e as AppError {
            errorMessage = e.message
            if e.code == "USER_ALREADY_PAIRED" { await session.refreshPairing() }
        } catch { errorMessage = AppError.generic.message }
    }

    func revoke(session: SessionStore) async {
        guard !isWorking else { return }
        // Prefer the local invitation id; fall back to the server's pending invitation.
        var id = created?.id
        if id == nil, case .pending(let invID, _) = session.pairingStatus { id = invID }
        guard let id else { created = nil; return }
        isWorking = true; errorMessage = nil
        defer { isWorking = false }
        do {
            try await session.pairing.revokeInvitation(id: id)
            created = nil
            try? await session.loadPairing()
        } catch let e as AppError { errorMessage = e.message }
        catch { errorMessage = AppError.generic.message }
    }

    /// Previews the typed code and, on success, hands off to the explicit accept/decline screen.
    func previewCode(session: SessionStore) async {
        guard !isWorking else { return }
        let token = normalizedCode
        guard !token.isEmpty else { codeError = L("Enter the invite code your partner shared."); return }
        isWorking = true; codeError = nil
        defer { isWorking = false }
        do {
            let preview = try await session.pairing.previewInvitation(token: token)
            session.pendingAcceptance = PendingAcceptance(token: token, inviterName: preview.inviterDisplayName)
            codeInput = ""
            session.go(.pairingConfirmation)
        } catch let e as AppError { codeError = e.message }
        catch { codeError = AppError.generic.message }
    }
}
