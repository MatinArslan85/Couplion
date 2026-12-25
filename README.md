# Couplion

**Tagline:** A Private World for Two.  
**Product:** Private couple companion for iOS and Android.  
**Business model:** Freemium + couple-level Premium (subject to final entitlement policy).

## What is in this repository?
- `CLAUDE.md` — engineering rules and operating instructions for Claude Code.
- `PROJECT_MANIFEST.json` — machine-readable project metadata and document index.
- `docs/00-project/` — vision, scope and product principles.
- `docs/01-product/` — PRD, personas, journeys and unresolved decisions.
- `docs/02-design/` — visual system, screen requirements and flows.
- `docs/03-technical/` — architecture, data model, security and realtime contracts.
- `docs/04-quality/` — QA, analytics and measurement.
- `docs/05-delivery/` — milestones, backlog and acceptance standards.
- `docs/06-release/` — App Store, privacy and legal launch gates.
- `docs/07-operations/` — Claude Code collaboration workflow.

## Important first step
Do not start feature implementation immediately. First audit the actual repository and compare it with the documents and the supplied Home screen reference. Record what exists, what is missing and what needs a product decision.

## Proposed technology baseline
Flutter/Dart, Riverpod, GoRouter and Supabase are proposed for a new cross-platform implementation. This is not permission to discard an existing implementation. Audit first and recommend a stack decision with evidence.

## Setup (after stack is confirmed)
The exact commands depend on the audited repository. For a new Flutter project, the engineering lead should create the project using the current stable Flutter SDK, pin tool versions, configure environments, then add dependencies deliberately. Never paste production secrets into `.env` files committed to source control.

## Environment configuration
Use separate development, staging and production Supabase projects. Store client-safe values in environment configuration. Keep privileged keys in server-side secrets only. Document required variables in a checked-in `.env.example` containing placeholders, never real credentials.

## Development principles
- Couple-first, privacy-first, accessible, calm and premium.
- Build vertical slices rather than disconnected mock screens.
- Server-side authorization is mandatory.
- Free core communication must remain functional.
- Test real-time reconnection, invitation expiry, account deletion and couple unpairing.

## Document status
These documents are a working product/engineering baseline. Items explicitly marked `OPEN` require a decision; estimates and prices are hypotheses until validated.
