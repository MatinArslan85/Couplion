import Foundation
import Observation

/// Who bought the Premium subscription, from the current user's point of view.
enum Purchaser: Equatable {
    case me, partner
}

/// PD-06 / ADR-007: ONE subscription by either partner unlocks Premium for BOTH.
/// The entitlement lives on the Couple Space and is set only by the server after Apple verification
/// (`get_entitlement()`); the client only reads it. On unpair, Premium follows the purchaser only (PD-07, OPEN).
/// Premium content itself ships inside the app, so gating is a UI convenience, not DRM.
@Observable
final class CoupleEntitlement {
    /// Who holds the active subscription, if anyone.
    var purchasedBy: Purchaser? = nil

    /// True when either partner has purchased; applies to both members.
    var unlockedForBoth: Bool { purchasedBy != nil }
    var isPremium: Bool { unlockedForBoth }

    private struct Envelope: Decodable { let ok: Bool; let premium: Bool?; let purchasedByMe: Bool? }

    /// Reads the server entitlement. A failed request keeps the last known value (never grants Premium on error).
    func refresh(session: SessionStore) async {
        guard session.coupleID != nil else { purchasedBy = nil; return }
        guard let env = try? await session.supabase.rpc("get_entitlement", params: nil, as: Envelope.self), env.ok else { return }
        purchasedBy = env.premium == true ? (env.purchasedByMe == true ? .me : .partner) : nil
    }
}
