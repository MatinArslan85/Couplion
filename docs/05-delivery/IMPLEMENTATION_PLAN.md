# Implementation Plan

Plan is milestone-based; dates and estimates are intentionally not fabricated. Re-estimate after repository audit and technical spikes.

## M0 — Repository and product audit
- Inspect existing project, build, dependencies, screens, assets and tests.
- Compare current UI with supplied Home screenshot and UI prompt.
- Confirm stack and environment strategy.
- List product decisions and technical risks.
**Exit:** approved audit report and prioritized plan.

## M1 — Foundation and design system
- App bootstrap, routing, theme, tokens, reusable components.
- Responsive shell and five-tab navigation.
- Accessibility baseline, localization structure and error handling.
**Exit:** screens render correctly across target sizes and states.

## M2 — Authentication and profile
- Apple/Google/email auth as approved.
- Session restore, password reset, profile setup, logout and deletion entry point.
**Exit:** auth integration tests pass.

## M3 — Pairing
- Invitation generation, deep links, expiry, revocation and atomic acceptance.
- Couple Space and membership lifecycle.
- RLS and race-condition tests.
**Exit:** two-device pairing passes and cross-couple access tests pass.

## M4 — Home, dates and daily ritual
- Relationship counter, milestones, Daily Question, mutual reveal and Love Poke.
- Notifications/preferences.
**Exit:** timezone and privacy tests pass.

## M5 — Chat
- Text chat, pagination, reactions, delivery state, realtime and retry.
**Exit:** two-device offline/reconnect tests pass.

## M6 — Together
- Confirm MVP game scope.
- Implement game session, invitation, server-authoritative moves and resume.
**Exit:** approved games are reliable and tested.

## M7 — Memories
- Private upload, timeline/gallery, metadata, delete and quotas.
**Exit:** storage access and lifecycle tests pass.

## M8 — Premium
- Store billing, restore, server validation, entitlement mapping and paywall.
**Exit:** purchase lifecycle and couple entitlement decisions are tested.

## M9 — Beta and launch
- Accessibility, performance, privacy, security, legal, store assets and TestFlight/Play testing.
**Exit:** all release gates in docs/06-release pass.

## Delivery discipline
Work in vertical slices. Every milestone must include UI, backend contract, error states, tests and documentation updates. Do not parallelize tightly coupled database/auth/pairing work without a clear contract.
