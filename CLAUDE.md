# Couplion — Claude Code Project Constitution

## Mission
Build Couplion as a production-grade, privacy-first mobile product: **“A Private World for Two.”** It is a private shared space for exactly two consenting adults to communicate, play, collect memories, answer daily questions and celebrate meaningful dates.

## Mandatory working rules
1. Before changing code, inspect the repository, `README.md`, `PROJECT_MANIFEST.json`, and relevant documents under `docs/`.
2. The existing repository and supplied UI are the source of truth for what already exists. Do not delete, replace or redesign working implementation without explaining the reason and obtaining approval.
3. Do not assume the current app is Flutter. Audit the actual codebase first. If it is already implemented in another viable stack, report the trade-offs before proposing migration.
4. Do not invent product decisions that are explicitly marked `OPEN` in `docs/01-product/OPEN_DECISIONS.md`. Present options and wait for product-owner approval when a decision materially affects scope, privacy, data ownership, cost or user experience.
5. Implement in small vertical slices. Each slice must include UI, state, data access, error/loading/empty states and tests where applicable.
6. Never claim a feature is complete because a screen looks correct. Verify the end-to-end behavior.
7. Do not place secrets, service-role keys, private signing keys or privileged credentials in client code or Git.
8. Enforce authorization on the server/database, not only in the UI. Every couple-owned record must be scoped to a valid couple and the authenticated member.
9. Do not call chat end-to-end encrypted unless a genuine E2EE protocol has been designed, implemented and independently reviewed.
10. No covert tracking, manipulative streaks, punitive virtual-pet mechanics, forced location sharing or dark-pattern subscription flows.
11. Preserve accessibility, localization readiness, responsive layouts and platform conventions.
12. Run formatting, static analysis, relevant tests and build checks before declaring a task complete. Report exact commands and results; never fabricate passing tests.

## Product invariants
- A Couple Space has exactly two active members once paired; never more than two.
- A user must explicitly accept an invitation before pairing.
- Invitations are expiring, single-use and server-validated.
- Each partner retains their own account identity and can leave/unpair.
- Shared data visibility and deletion behavior must follow approved retention rules.
- Daily Question answers are hidden until both answer by default, unless product owner changes this.
- Core communication must remain usable on the Free plan.
- Notifications are optional, configurable and rate-limited.
- Location sharing is out of MVP and requires explicit, revocable consent if ever implemented.

## Required workflow
### Start of a task
- Read the relevant product, design, architecture and QA documents.
- Inspect current implementation and identify affected files.
- State assumptions, risks and acceptance criteria.
- If scope is ambiguous, ask one concise clarification instead of silently guessing.

### During implementation
- Prefer small, composable feature modules and typed models.
- Keep widgets/views presentational where practical; isolate domain logic and data access.
- Use repository/service boundaries for backend access.
- Handle loading, empty, offline, permission-denied, validation and server-error states.
- Add database migrations and RLS policies with backend changes.
- Update documentation when a decision or contract changes.

### Before completion
- Run formatter, analyzer/linter and relevant tests.
- Check both small and large device layouts.
- Verify keyboard, safe areas, dark mode readiness, text scaling and screen-reader labels.
- Summarize changed files, behavior, tests, known limitations and next step.

## Architecture guidance
The preferred direction is a cross-platform app with a high-quality iOS experience. Flutter + Dart, Riverpod, GoRouter and Supabase are the current proposed baseline, not an instruction to migrate an existing app blindly. See `docs/03-technical/TECHNICAL_ARCHITECTURE.md`.

## Documentation precedence
1. Explicit product-owner decision in `OPEN_DECISIONS.md` or `DECISIONS.md`
2. PRD and product brief
3. UI/UX and design system
4. Technical contracts
5. Backlog and implementation plan
If documents conflict, stop and report the conflict. Do not silently choose.

## Definition of done
A feature is done only when it meets `docs/05-delivery/DEFINITION_OF_DONE.md`, has relevant tests, handles failure states, respects authorization and has been reviewed against the supplied design.

## UI/UX Design Reference — MANDATORY

Before implementing or modifying any UI:

1. Inspect all files inside:
   assets/design-reference/stitch/

2. Review the relevant screen screenshots.

3. Compare the reference designs with:
   docs/02-design/UI_UX_SPEC.md
   docs/02-design/DESIGN_SYSTEM.md
   docs/02-design/USER_FLOWS.md

4. Reproduce the intended design as accurately
   as possible.

5. Do not invent alternative layouts without
   identifying the reason.

6. Maintain consistent design patterns across
   the entire application.

7. If a required screen is missing from Stitch,
   derive its design from the existing design system.

8. Never consider a screen complete merely because
   it compiles. Visual quality must also be verified.
