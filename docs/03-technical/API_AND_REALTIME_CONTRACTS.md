# API and Realtime Contracts

Contracts below describe intended behavior. Choose RPC/Edge Function/REST implementation after architecture audit. All privileged operations must execute server-side.

## 1. Invitation operations
### Create invitation
Input: authenticated session; optional expiry policy.
Output: invitation ID, one-time raw token/link, expiry.
Rules: creator must not already be actively paired; rate limit; store token hash only.

### Accept invitation
Input: authenticated invitee, raw token.
Output: Couple Space ID and membership status.
Rules: explicit acceptance; validate hash/expiry/revocation/consumption; reject self-accept; atomically verify both users eligible, create second membership, consume token. Idempotent response for safe retries.

### Revoke invitation
Input: creator and invitation ID.
Output: revoked status.
Rules: only creator or authorized server process; cannot revive consumed invite.

## 2. Chat
### Send message
Input: `client_message_id`, body.
Output: canonical message ID, server timestamp, status.
Rules: sender derived from auth session; couple derived from active membership; validate length; idempotency key prevents duplicates.

### Realtime event
`message.created`, `message.updated`, `message.deleted`, `reaction.changed`.
Payload contains minimum required fields; never includes secrets. Subscription authorization is membership-based.

## 3. Daily Question
### Get today's question
Input: authenticated user; date context resolved by approved timezone rule.
Output: question, own answer status, partner-submitted boolean, reveal status.
Do not return partner answer until reveal condition is met.

### Submit answer
Input: question instance ID, answer text or skip action.
Output: own answer state and whether both submitted.
Server determines reveal readiness. Clients cannot set `revealed=true`.

### Realtime events
`daily_question.partner_answered`, `daily_question.revealed`. Event payload must not leak answer text before reveal.

## 4. Milestones
Create/update/delete require active couple membership. Server validates date, recurrence and reminder configuration. Notification jobs must be rescheduled/cancelled after edits.

## 5. Games
Create session, accept invite, submit move, reconnect and complete. Every move includes expected state version. Server validates turn, legal move and game state, increments version atomically and broadcasts canonical state. Client-calculated winners are never authoritative.

## 6. Memories
Upload flow: request upload authorization → upload to private bucket → create metadata record. Validate object path and couple membership. Signed read URL must be short-lived. Delete operation must follow approved retention policy.

## 7. Subscription
Client starts store purchase; provider receipt/webhook is validated server-side; entitlement record is updated; clients receive entitlement refresh event. Restore purchases must work. Couple-level propagation follows approved policy.

## 8. Error model
Use stable machine-readable codes, e.g.:
- `AUTH_REQUIRED`
- `INVITE_EXPIRED`
- `INVITE_REVOKED`
- `INVITE_ALREADY_USED`
- `USER_ALREADY_PAIRED`
- `COUPLE_FULL`
- `NOT_COUPLE_MEMBER`
- `RATE_LIMITED`
- `VALIDATION_FAILED`
- `CONFLICT_STATE_VERSION`
- `ENTITLEMENT_PENDING`

Return safe user-facing messages separately from internal diagnostics. Never leak SQL, tokens or private user existence.
