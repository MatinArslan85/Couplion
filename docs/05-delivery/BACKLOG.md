# Product and Engineering Backlog

Priority: P0 release blocker, P1 MVP core, P2 important follow-up, P3 later exploration. Priority can change after validation.

## P0 — Foundation / safety
- [ ] Repository audit and stack decision.
- [ ] Environment separation and secret management.
- [ ] Design tokens and accessible component library.
- [ ] Auth/session lifecycle.
- [ ] Couple membership model and RLS.
- [ ] Invitation expiry, single-use and atomic acceptance.
- [ ] Account deletion and unpair data policy.
- [ ] Crash reporting and privacy-safe logging.

## P1 — MVP core
- [ ] Profile setup.
- [ ] Unpaired and paired Home states.
- [ ] Relationship counter and date editing.
- [ ] Daily Question with server-enforced mutual reveal.
- [ ] Love Poke with rate limits and preferences.
- [~] Private text chat and realtime reconnect. Status: implemented in client (REST + RPC `send_message` + Realtime postgres_changes, optimistic send, gap fill); needs on-device end-to-end verification. Not done: edit/delete/reactions/media, read receipts/presence (PD-13/14), push notifications.
- [ ] Anniversaries and reminders.
- [ ] Confirm and implement polished MVP game scope.
- [ ] Basic Memories if approved.
- [ ] Notification settings.
- [ ] Accessibility and localization baseline.
- [ ] Love Notes: sealed until unlock date; server-enforced unlock (RLS). UI + local store done.
- [ ] Mood check-in: opt-in sharing (both partners), no streaks. UI + local store done; backend RLS pending.
- [ ] Question packs picker for Daily Question (all unlocked; `isPremium` is data only). UI done; server-chosen question pending.

- [ ] Wishlist (Mine / Partner's / Shared) under Together → Plan together: local store done; backend needs couple-scoped table with RLS (partner-owned items read-only to the other member, shared writable by both), optional image storage.

## P2 — Monetization and expansion
- [ ] Premium paywall and subscription restore.
- [ ] Couple-level entitlement mapping.
- [ ] Expanded Memories storage.
- [ ] Premium themes and question packs (which packs are Premium: product decision pending).
- [ ] Time Capsule: opens on a chosen date; photo storage and quota need PD-09. UI + local store done.
- [ ] Savings Journey: shared goals, manual contributions, animated journey map and replay. UI + local store done; couple-scoped sync/RLS pending.
- [ ] Date Budget: shared monthly fun/dates budget, expenses, road-trail map, month browsing. UI + local store done; couple-scoped sync/RLS pending.
- [ ] Additional games.
- [ ] Export/shared archive tools if approved.

## P3 — Future discovery only
- [ ] Virtual Couple Pet.
- [x] Chat media: photos, short video and voice notes (PD-15; implemented, needs device QA). Remaining: GIFs, captions composer, press-and-hold recording, abuse scanning and PD-16 blocking/reporting before wide release, media deletion and orphan cleanup.
- [ ] GIFs in chat.
- [ ] Voice/video rooms.
- [ ] Watch Together.
- [ ] Live location (separate privacy review).
- [ ] Karaoke (licensing review).
- [ ] AI date planner (privacy and safety review).

## Definition of backlog readiness
Each item needs user value, scope, acceptance criteria, dependencies, privacy impact, analytics need and test plan. No task is ready if core behavior or data ownership is ambiguous.
