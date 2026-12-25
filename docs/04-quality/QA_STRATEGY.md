# QA Strategy

## 1. Quality goals
Protect privacy, pairing correctness, data integrity, realtime reliability, accessibility, visual consistency and store compliance.

## 2. Test layers
- Unit: date calculations, validation, reducers/notifiers, game rules, entitlement mapping.
- Widget: component states, responsive layout, accessibility labels, loading/error/empty states.
- Integration: auth, pairing, chat, daily question, milestones, memories and purchase restore.
- Backend: migrations, constraints, RLS, RPC/Edge Function authorization, webhooks.
- E2E: two independent accounts on two devices; full partner journeys.
- Manual: VoiceOver/TalkBack, permissions, notifications, offline/online transitions, app lifecycle.

## 3. Critical test scenarios
### Pairing
- valid invite;
- expired/revoked/consumed invite;
- self-accept;
- both users already paired;
- two invite accept requests racing;
- invitee loses network mid-accept;
- creator revokes while invitee accepts.

### Privacy
- unrelated user cannot read messages, memories, answers or game state;
- ended member loses access according to policy;
- partner answer hidden before reveal;
- private storage object inaccessible without authorization;
- realtime subscription rejected for non-member.

### Chat
- duplicate send retry is idempotent;
- offline queued message behavior;
- pagination order;
- reconnect without duplicates;
- notification preference respected.

### Dates and reminders
- timezone changes;
- DST boundaries;
- leap day;
- annual recurrence;
- edit/delete cancels stale notifications;
- two users with different timezones.

### Games
- legal/illegal move;
- stale version;
- concurrent moves;
- reconnect/resume;
- abandon/timeout;
- server validates winner.

### Premium
- purchase success/failure/cancel;
- restore;
- refund/expiration;
- webhook duplicate/out-of-order;
- partner access according to approved policy;
- unpairing and re-pairing.

## 4. Accessibility and visual QA
Test Dynamic Type/font scaling, screen reader labels/order, contrast, touch targets, reduced motion, keyboard, safe areas and landscape constraints. Compare screenshots on small and large devices; do not optimize only for a simulator mockup.

## 5. Release gates
No P0/P1 bugs, no known cross-couple data leak, no unresolved critical security issue, no fabricated E2EE claim, no broken purchase restore, no account deletion blocker and no unhandled crash in core journeys.

## 6. Bug severity
- P0: data leak, account compromise, payment fraud, app unusable.
- P1: core flow blocked, pairing/chat data corruption, repeated crash.
- P2: degraded feature with workaround.
- P3: cosmetic/minor issue.
