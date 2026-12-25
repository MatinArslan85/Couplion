# Open Product Decisions

Status values: `OPEN`, `PROPOSED`, `DECIDED`. Product owner must update this file after decisions. Do not silently resolve OPEN items.

| ID | Decision | Current proposal | Status | Why it matters |
|---|---|---|---|---|
| PD-01 | MVP games | Tic-Tac-Toe + Domino candidates; ship only when polished | DECIDED: Tic-Tac-Toe playable (local pass-and-play, server-authoritative later); Domino deferred (owner-requested 2026-11-01). Both nardy variants added at owner request (2026-11-02): short nardy (Qısa nərd) and long nardy (Uzun nərd), local pass-and-play; Domino deferred. | Scope, backend complexity |
| PD-02 | Memories in MVP | Basic photo memories; video may be deferred | OPEN | Storage, cost, moderation |
| PD-03 | Daily question timezone | Couple-selected timezone or a defined shared boundary | OPEN | Fairness across time zones |
| PD-04 | Answer reveal | Hide until both answer, then reveal simultaneously | PROPOSED | Core interaction |
| PD-05 | Daily missed question | Keep unanswered, allow late answer, no punitive streak | PROPOSED | Retention and UX |
| PD-06 | Couple entitlement | One subscription unlocks Premium for both | DECIDED: One subscription by either partner unlocks Premium for both; entitlement lives on the Couple Space; unpair behavior still governed by PD-07 (owner-approved 2026-11-01) | RevenueCat/backend ownership |
| PD-07 | Unpair data policy | Define shared content ownership, export and deletion window | OPEN | Privacy/legal |
| PD-08 | Re-pairing | Decide whether user may join a new Couple Space immediately | OPEN | Data isolation |
| PD-09 | Free Memories quota | Define item count/storage size | OPEN | Unit economics |
| PD-10 | Premium price | $7.99 monthly / $49.99 yearly hypotheses | PROPOSED | Pricing tests/localization |
| PD-11 | Username | Required or optional; uniqueness rules | DECIDED: Optional username, 3-20 [a-z0-9_.], partner-only visibility; uniqueness TODO(backend) (owner-requested 2026-11-01) | Identity/privacy |
| PD-12 | Date of birth | Whether needed at all; minimize collection | DECIDED: Optional DOB + required 18+ confirmation (age gate); minimal collection, partner-only (owner-requested 2026-11-01) | Age gate/privacy |
| PD-13 | Online presence | Off by default or user-configurable | DECIDED: User setting, OFF by default, reciprocal (both must enable) (owner-requested 2026-11-01) | Privacy expectations |
| PD-14 | Read receipts | User setting or always on | DECIDED: User setting, OFF by default, reciprocal (both must enable) (owner-requested 2026-11-01) | Chat expectations |
| PD-15 | Media in chat | Defer to later version or include in MVP | DECIDED: Include images, short video and voice notes in chat (owner request 2026-11-02). Limits: image ≤10 MB, voice ≤10 MB and 0.5 s–5 min, video ≤50 MB and 0.5 s–2 min, caption ≤1000 chars. Abuse scanning and PD-16 blocking/reporting still required before wide release | Storage/safety |
| PD-16 | Blocking/reporting | Define behavior within a paired relationship | OPEN | Abuse and safety |
| PD-17 | Account deletion | Immediate deletion vs legally required retention windows | OPEN | Compliance and shared content |
| PD-18 | Localization launch | English only vs English + Azerbaijani + other languages | OPEN | Scope and copy |
| PD-19 | Backend region | Choose based on latency, data residency and vendor availability | DECIDED: Supabase Frankfurt eu-central-1 per owner choice 2026-11-02 (ADR-008) | Performance/compliance |
| PD-20 | Existing app stack | Retain current stack if viable; migrate only with evidence | DECIDED: Retain native SwiftUI app; Flutter proposal (ADR-004) not applied (ADR-008, 2026-11-02) | Avoid needless rewrite |
| PD-21 | Truth or Dare category split | Which categories are free vs Premium | DECIDED: Sweet & Simple free; Flirty and Spicy 18+ Premium (couple-level per PD-06). Spicy 18+ also needs a one-time, revocable local adults-only confirmation. Content is sensual but never explicit. Owner-requested 2026-11-02. Known limit: gating is client-side because the content ships in the app (the server only knows couple_is_premium). | Monetisation/content safety |

## Decision template
For each item record:
- Decision ID and date
- Chosen option
- Alternatives considered
- Rationale and user impact
- Data/security/cost implications
- Owner
- Documents/code affected

## Approval rule
Any decision affecting consent, private data access, billing entitlement, data deletion, age eligibility or location sharing requires explicit product-owner approval and a documented implementation plan.
