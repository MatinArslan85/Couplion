# Claude Code Workflow

## First session: audit only
1. Read `CLAUDE.md`, `README.md`, manifest and all relevant docs.
2. Inspect repository files and current branch/status.
3. Identify actual framework, SDK versions, build state, tests and assets.
4. Inspect existing screens, especially the supplied Home design.
5. Compare implementation with PRD and UI/UX spec.
6. Produce audit report: current state, gaps, risks, unknowns, proposed milestones.
7. Do not modify files until product owner approves the plan.

## Normal task loop
1. State the user outcome and acceptance criteria.
2. Read relevant documents.
3. Inspect affected code before editing.
4. Propose minimal implementation plan.
5. Implement one vertical slice.
6. Add/adjust tests.
7. Run formatter, analyzer, tests and build.
8. Update docs/backlog/decision records.
9. Report changed files, commands/results, limitations and next task.

## Prompt template
“Read CLAUDE.md and the relevant docs first. Inspect the current implementation before changing anything. Implement only [feature]. Follow the approved PRD and design tokens. Do not invent unresolved product decisions. Include loading, empty, error, offline and accessibility states. Enforce authorization server-side. Add tests. Run the relevant checks and report exact results. Do not refactor unrelated code.”

## When to stop and ask
Stop before implementing if:
- a decision is marked OPEN and materially changes behavior;
- a task affects data ownership, privacy, billing, deletion or location;
- documents conflict;
- a migration or rewrite would discard working implementation;
- required credentials or provider configuration are missing.

## Progress reporting format
- Goal
- What I inspected
- Plan
- Files changed
- Tests/checks and exact results
- Risks/known limitations
- Next recommended task
