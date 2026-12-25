# Architecture Decision Records (ADR)

## ADR-001 — Couple Space is the primary shared boundary
**Status:** Accepted baseline  
**Decision:** Shared data is organized by a Couple Space with two active members.  
**Reason:** Matches the product promise and creates a clear authorization boundary.  
**Consequences:** Membership and lifecycle logic must be robust; RLS must verify active membership.

## ADR-002 — Five primary navigation destinations
**Status:** Accepted baseline  
**Decision:** Home, Chat, Together, Memories, Profile.  
**Reason:** Mirrors the approved information architecture and supplied UI direction.  
**Consequences:** Do not add more primary tabs without product review.

## ADR-003 — Warm premium minimalism
**Status:** Accepted baseline  
**Decision:** Warm ivory canvas, burgundy primary accent, muted rose and sage support, restrained decoration.  
**Reason:** Supplied design brief and screenshot.  
**Consequences:** Design tokens must be centralized and accessibility-tested.

## ADR-004 — Flutter/Supabase proposed, not yet binding
**Status:** Proposed  
**Decision:** Flutter/Dart + Supabase is the preferred new-build baseline.  
**Reason:** Cross-platform delivery with managed auth/database/realtime.  
**Consequences:** Audit existing implementation first; document evidence before selecting or migrating.

## ADR-005 — Daily Question mutual reveal
**Status:** Proposed  
**Decision:** Partner answers remain hidden until both users submit.  
**Reason:** Makes the ritual reciprocal and fair.  
**Consequences:** Enforce reveal on server; prevent RLS/data leaks. Confirm in OPEN_DECISIONS.

## ADR-006 — Free core communication
**Status:** Accepted baseline  
**Decision:** Basic private text chat and core connection features remain free.  
**Reason:** Trust and network effect depend on both partners being able to participate.  
**Consequences:** Premium should focus on expanded customization, content and storage.

## ADR-007 — Couple-level entitlement
**Status:** Accepted (implements PD-06, owner-approved 2026-11-01)  
**Decision:** One Premium subscription purchased by either partner unlocks Premium for both members of the Couple Space.  
**Reason:** Couplion is a shared product for exactly two people; gating one partner would split the shared experience.  
**Consequences:** Entitlement is stored on the Couple Space (not the user) and validated server-side via store receipt/RevenueCat. On unpair, Premium follows the purchaser only. Detailed unpair policy (shared content, grace periods) remains tied to PD-07 (OPEN). Client model `CoupleEntitlement` is a local stub until backend exists.

## ADR-008 — Native SwiftUI client + Supabase (Frankfurt)
**Status:** Accepted (owner choice 2026-11-02)  
**Context:** The repository is a native SwiftUI Xcode project, so the ADR-004 Flutter proposal is not applied. PD-19 (backend region) and PD-20 (existing stack) needed a decision.  
**Decision:** Keep the native SwiftUI app and use Supabase as backend, hosted in Frankfurt (`eu-central-1`, project `Couplion-dev`). The client uses a small URLSession-based REST client with no third-party packages.  
**Alternatives:** Migrate to Flutter (ADR-004) — rejected to avoid a needless rewrite of working UI.  
**Consequences:** Android would need a separate client later. Backend contracts live in `BACKEND_SETUP.md` and `supabase/migrations/`.  
**Date and owner:** 2026-11-02, product owner.

## ADR template
- ID / title
- Status: Proposed, Accepted, Superseded
- Context
- Decision
- Alternatives
- Consequences
- Date and owner
