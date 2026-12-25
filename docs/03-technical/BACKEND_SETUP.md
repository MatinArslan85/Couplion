# Backend Setup (Supabase)

## Project
- Name: `Couplion-dev`; project ref `mzfzlulzutxwzlhgohbq`; URL `https://mzfzlulzutxwzlhgohbq.supabase.co`
- Region: Frankfurt (`eu-central-1`) — PD-19, owner choice 2026-11-02.
- Client config: `Couplion/Core/Config/AppConfig.swift` holds the URL and the **publishable** key only. Service-role/secret keys must never be in the client or Git.

## Migrations (`supabase/migrations/`, already applied to dev)
1. `0001_auth_pairing.sql` — profiles, profile_private, couples, couple_members (max two active, enforced by trigger), invitations (hashed tokens, 48h expiry), invite_attempts, RLS, pairing RPCs.
2. `0002_lock_internal_functions.sql` — locks internal helper functions from client execution.

## Auth providers
| Provider | Status |
|---|---|
| Email + password | Enabled; used by the app (`/auth/v1/signup`, `token`, `recover`, `resend`, `logout`) |
| Sign in with Apple | Client implemented (see "Sign in with Apple" below); needs the Supabase provider enabled. |
| Google | Pending (same). App shows "not available yet". |

**Confirm email setting:** Dashboard > Authentication > Providers > Email > "Confirm email". When ON, sign-up returns no session and the app shows "Check your email" with a resend option. For faster dev testing it may be turned OFF, in which case sign-up returns a session directly. Both paths are handled by the app. Keep it ON for production.

## Client data access
- `profiles`, `profile_private`: direct PostgREST upsert (`on_conflict=id`, `Prefer: resolution=merge-duplicates`), RLS owner-only. Unique violation (23505) on username maps to "That username is taken".
- Everything couple-related goes through RPCs (`POST /rest/v1/rpc/<name>`), all returning `jsonb {ok, code?, ...}`.

## RPCs
| RPC | Params | Success payload |
|---|---|---|
| `create_invitation` | none | `invitation_id, token, expires_at` (token returned once, only its hash is stored) |
| `preview_invitation` | `p_token` | `inviter_display_name, inviter_avatar_path, expires_at` |
| `accept_invitation` | `p_token` | `couple_id` |
| `revoke_invitation` | `p_invitation_id` | `{}` |
| `leave_couple` | none | `{}` (ends the space for both) |
| `my_pairing_state` | none | `status` none/pending/active, plus `couple_id, partner{...}, relationship_start_date, invitation_id, invitation_expires_at` |

Error codes: `AUTH_REQUIRED, VALIDATION_FAILED, USER_ALREADY_PAIRED, RATE_LIMITED, INVITE_INVALID, INVITE_REVOKED, INVITE_ALREADY_USED, INVITE_EXPIRED, COUPLE_FULL, NOT_COUPLE_MEMBER`. The client maps each to calm copy (`PairingRepository.error(for:)`); raw server text is never shown.

## Chat and Realtime (migration 0003_chat.sql)
Not end-to-end encrypted: messages are readable by the service operator. Do not describe chat as E2EE.

- Table `public.messages(id, couple_id, sender_id, body 1..4000, client_message_id, created_at, edited_at, deleted_at)`, unique `(sender_id, client_message_id)`. RLS: select only for active couple members, `deleted_at is null`. No direct insert/update/delete for clients.
- Read: `GET /rest/v1/messages?select=id,couple_id,sender_id,body,client_message_id,created_at&order=created_at.desc&limit=30[&created_at=lt.<cursor>]`. Gap fill uses `order=created_at.asc&created_at=gt.<cursor>`. Cursors keep full microsecond precision (`ChatRepository`).
- Write: RPC `send_message(p_client_message_id, p_body)` returns `{ok:true,id,created_at[,duplicate]}` or `{ok:false,code}` with `AUTH_REQUIRED, VALIDATION_FAILED, NOT_COUPLE_MEMBER, RATE_LIMITED` (30 messages/minute). Sender and couple come from the session; the client_message_id makes retries idempotent (Retry reuses the same id).
- Realtime: `RealtimeClient` opens `wss://<project>.supabase.co/realtime/v1/websocket?apikey=<publishable>&vsn=1.0.0` (Phoenix vsn 1.0.0 JSON), joins topic `realtime:chat-<couple_id>` with `postgres_changes` INSERT on `public.messages` filtered by `couple_id`, passing the user JWT as `access_token`. Table is in the `supabase_realtime` publication; delivery honours RLS. Heartbeat every 25s, refreshed JWT is pushed as `access_token`, reconnect uses exponential backoff (cap 30s) with a fresh token. Realtime stops when the chat tab is left, the app is backgrounded, the user signs out or unpairs; on return/reconnect the client fetches rows newer than the last known `created_at`.
- Client reconciles optimistic bubbles, REST rows and realtime echoes by `client_message_id`/`id`, so no duplicates.

## Chat media (migration 0004_chat_media.sql)
- Bucket `chat-media` (private, 50 MB object limit, MIME allow-list). Upload: `POST /storage/v1/object/chat-media/<couple_id>/<client_message_id>.<ext>` with `apikey`, user JWT and `Content-Type`; a 409 (or HTTP 400 with `statusCode` "409") means already uploaded, so retries are idempotent. Thumbnails go to `<client_message_id>_thumb.jpg`.
- Register: RPC `send_media_message(p_client_message_id, p_kind, p_media_path, p_mime, p_size, p_duration_ms, p_width, p_height, p_thumbnail_path, p_caption)` returns `{ok,id,created_at[,duplicate]}` or `{ok:false,code}` (`VALIDATION_FAILED, RATE_LIMITED, NOT_COUPLE_MEMBER, AUTH_REQUIRED`).
- Read: `messages` rows now include `kind, media_path, media_mime, media_size, media_duration_ms, media_width, media_height, thumbnail_path` (Realtime INSERT records too). Signed URL: `POST /storage/v1/object/sign/chat-media/<path>` with `{"expiresIn":3600}`.
- Client: `Core/Media/` (`ChatMediaService`, `MediaProcessing`, `VoiceRecorder`, `AudioPlaybackCoordinator`). Info.plist key `NSMicrophoneUsageDescription` is set via build settings in both configurations.
- Known media gaps: no orphan cleanup (uploaded objects whose message was never registered stay in the bucket); no deletion of media; no server-side compression or transcoding (the client resizes/exports); no malware/abuse scanning; retention on unpair pending PD-07.

Known chat gaps: no edit/delete/reactions; no read receipts or online presence server-side (PD-13/14 toggles are stored locally only, UI says "coming soon", Chat shows no Read/Online indicator); no push notifications; messages received while the Chat tab is not visible arrive on return via gap fill; unpair retention follows OPEN PD-07.

## Full schema (migrations 0005-0009)

Applied to Couplion-dev; every public table has RLS (35 tables, 71 policies).
- 0005 shared lists: bucket_items, date_idea_states, wish_items, calendar_events, event_reminders, long_distance_zones/settings, watch_plans; RPC `delete_shared_item` (soft delete; a direct `deleted_at` update fails RLS because select hides deleted rows).
- 0006 emotional: love_notes, time_capsules, capsule_entries, mood_entries, user_settings, couple_settings, daily_questions, daily_answers, memories, memory_media; buckets `capsule-media`, `memory-media`; reveal logic in RPCs (time-gated notes/capsules, answers hidden until both answered, mood only when both opt in).
- 0007 money: savings_goals, savings_contributions, monthly_date_budgets, budget_expenses (numeric(14,2), soft delete, member checks in `money_guard`).
- 0008: game_sessions (turn/version enforced; move legality is client-validated, a known limit), couple_entitlements (no client write; Edge Function later), message_receipts, device_tokens, notification_prefs, account_deletion_requests (no deletion; PD-17 open).
- 0009: `mark_read` honours `user_settings.send_read_receipts`.
Client wiring status: chat, media, pairing, bucket list, date ideas, long distance, wishlist, calendar use the server. Others are still local.

## Migrations 0010-0015 (summary)

- 0010 client-generated ids + `user_settings` grants (found by the two-user live test).
- 0011 account deletion, 30-day grace (PD-17): `request/cancel/my_account_deletion`, internal `purge_user`, daily cron `process-account-deletions`; shared content stays with the partner under the "Deleted user" placeholder, the couple space is dissolved when no active member remains.
- 0012 hardening: savings never below 0 (trigger), `report_content` + `reports` (write-only for clients), receipts in Realtime, FK indexes.
- 0013 push triggers, 0014 App Store entitlements (sections above), 0015 `storage-janitor` daily cron (no-op until vault secret `janitor_secret` + function secret `JANITOR_SECRET` are set).
Edge Functions deployed: send-push, verify-purchase, app-store-notifications, storage-janitor. None can act until the owner sets their secrets.

## Client security notes
- Session stored in Keychain (`AfterFirstUnlockThisDeviceOnly`); wiped on sign-out.
- Invite tokens are held in memory only; never logged, persisted or sent to analytics.
- No logging of tokens, passwords or request bodies.

## Known gaps
- No deep links (needs an Info.plist URL type / universal link); codes are pasted or typed manually.
- No Realtime for pairing (chat does use Realtime); pairing state is refreshed on foreground, pull-to-refresh and a 5s poll on the invite screen.
- No account deletion (PD-17 OPEN).
- Re-pairing cooldown (PD-08) OPEN.
- Unpair retains shared data (PD-07 OPEN).
- Profile photo upload (Storage) not wired yet.
- Apple/Google sign-in not configured.


## Sign in with Apple
The app uses the native `ASAuthorization` flow and exchanges the identity token via `POST /auth/v1/token?grant_type=id_token` (`{provider:"apple", id_token, nonce}`). The raw nonce goes to Supabase; Apple receives its SHA256. Apple returns the user's name only on first authorization; the app uses it to prefill the (editable) display name in profile setup.

Manual steps for the owner:
1. Supabase Dashboard > Authentication > Providers > Apple: enable it.
2. In the same panel, add `com.arslab.Couplion` to **Client IDs** (native iOS flow; no Services ID or secret key is needed for native-only).
3. Real device: a paid Apple Developer team is required. In Xcode > Signing & Capabilities, select your team; the "Sign in with Apple" capability comes from `Couplion/Couplion.entitlements`.
4. Simulator: no paid team needed, but you must be signed in with an Apple ID in the Simulator's Settings app.

Until the provider is enabled in Supabase, the token exchange fails and the UI shows a calm message ("Sign in with Apple isn't set up yet. Please continue with email for now."). Email sign-in is unaffected.


## Subscriptions (StoreKit 2)
Implements ADR-007: one Premium subscription (bought by either partner) unlocks both. Migration `0014_app_store.sql`; Edge Functions in `supabase/functions/` (`verify-purchase`, `app-store-notifications`, shared code in `_shared/`).

### App Store Connect steps (owner)
1. Create an auto-renewable **subscription group** (e.g. "Couplion Premium") and the products (e.g. monthly/yearly). Note each product id.
2. App Information > **App Store Server Notifications**: set the URL (Version 2) for both Production and Sandbox to
   `https://mzfzlulzutxwzlhgohbq.supabase.co/functions/v1/app-store-notifications`
   (dev project; use the production project's URL when one exists). Apple sends sandbox and production notifications to their respective URL; the function accepts whichever environments `APPLE_ENVIRONMENT` lists.
3. Note the numeric **Apple ID** of the app (App Information) for `APPLE_APP_ID`.

### Environment variables (Edge Function secrets, set by the owner in the Supabase dashboard; never in Git)
| Name | Value |
|---|---|
| `APPLE_BUNDLE_ID` | `com.arslab.Couplion` (default if unset) |
| `APPLE_ENVIRONMENT` | `sandbox`, `production`, or `production,sandbox` (default `sandbox`) |
| `APPLE_APP_ID` | numeric app id; **required** for the `production` environment |
| `PREMIUM_PRODUCT_IDS` | comma list of product ids that grant Premium (required, else functions return 503 `SERVER_NOT_CONFIGURED`) |
`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` are provided by the platform. Apple root CAs (G3 and G2, SHA-256 verified) are bundled in `_shared/certs.ts`; online revocation checks are off.

### Client contract
1. Purchase with StoreKit 2 using `.appAccountToken(coupleUUID)` (the couple id), so renewals/refunds can be linked even before verify.
2. After a verified-by-StoreKit transaction, `POST /functions/v1/verify-purchase` with the user's JWT and `{"signedTransactionInfo": "<transaction.jsonRepresentation JWS>"}`. Response `{ok, premium, expiresAt}` or `{ok:false, code}`. Codes: `AUTH_REQUIRED`, `VALIDATION_FAILED`, `INVALID_SIGNATURE`, `BUNDLE_MISMATCH`, `PRODUCT_NOT_ALLOWED`, `TRANSACTION_REVOKED`, `TRANSACTION_EXPIRED`, `NOT_A_SUBSCRIPTION`, `NOT_COUPLE_MEMBER`, `TRANSACTION_ALREADY_USED` (409, linked to another couple), `SERVER_NOT_CONFIGURED`. The couple is derived from the JWT, never from the body. Call is idempotent; call `finish()` on the transaction only after `ok`.
3. Read state with RPC `get_entitlement()` -> `{ok, premium, expires_at, purchased_by_me}`.
4. If the partner already has an active subscription, verify returns `ok` with the existing entitlement unchanged.

### Notification handling
`SUBSCRIBED`/`DID_RENEW` -> premium + new expiry; `EXPIRED`/`GRACE_PERIOD_EXPIRED`/`REFUND`/`REVOKE` -> free; `DID_CHANGE_RENEWAL_STATUS` -> access kept, expiry refreshed. Rows are matched by `original_transaction_id`, or by `appAccountToken` = couple id for a first `SUBSCRIBED` when the couple has no recorded subscription. Idempotent via `app_store_notifications.notification_uuid` (RLS on, no client grants). Invalid signatures get 400; DB failures get 500 so Apple retries. The grace period (billing retry) keeps access because expiry is only cut on `EXPIRED`/`GRACE_PERIOD_EXPIRED`.

### Status / limits
- Client gating currently relies on the local `CoupleEntitlement` stub plus server-side `couple_is_premium()`; **the client purchase flow and wiring to `get_entitlement()` are NOT done**.
- Signature verification has not been exercised against real Apple data (no credentials yet); pure logic and the SQL RPCs are tested (`supabase/tests/app_store_logic.test.mjs`).
- Unpair policy for a purchaser's Premium (ADR-007 / PD-07) is not implemented.


## Push notifications
Backend only (migration `0013_push_triggers.sql` + Edge Function `supabase/functions/send-push`). **The iOS client part is NOT done yet.**

Flow: AFTER INSERT triggers on `messages` and `daily_answers`, and an AFTER UPDATE OF `turn_user_id` trigger on `game_sessions`, call `public.push_notify(kind, recipient_id)`, which POSTs `{kind, recipient_id}` through `pg_net` to `send-push` with header `x-push-secret`. The function (verify_jwt=false, authenticates by the shared secret with a constant-time compare) loads `device_tokens`, honours `notification_prefs` (`messages_enabled`, `daily_question_enabled`, `games_enabled`) and quiet hours (evaluated in `profiles.timezone`, windows may span midnight), throttles to 1 push per user per kind per 30 s (`push_throttle` via `claim_push_slot`), sends via APNs HTTP/2 with an ES256 provider JWT (cached ~50 min) and deletes tokens APNs reports as `BadDeviceToken` / `Unregistered` (410). Calendar reminders are local notifications and not part of this. Triggers swallow every error and silently no-op when the vault secret is missing, so they never block an insert.

### Owner setup
1. Apple Developer > Certificates, Identifiers & Profiles > Keys > create a key with **Apple Push Notifications service (APNs)**; download the `.p8` once. Note the Key ID and your Team ID. Ensure the App ID `com.arslab.Couplion` has Push Notifications enabled.
2. Set Edge Function secrets (Dashboard > Edge Functions > Secrets, or `supabase secrets set`) for project `mzfzlulzutxwzlhgohbq`:
   - `PUSH_SHARED_SECRET` = a long random string (e.g. `openssl rand -hex 32`)
   - `APNS_KEY_ID`, `APNS_TEAM_ID`
   - `APNS_PRIVATE_KEY` = full contents of the .p8 PEM (literal `\n` sequences are accepted)
   - `APNS_BUNDLE_ID` = `com.arslab.Couplion`
   - `APNS_ENV` = `sandbox` or `production` (informational; the host used per token is taken from `device_tokens.environment`)
   `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are provided automatically.
3. Store the SAME shared secret for the triggers (SQL editor, once):
   `select vault.create_secret('<same value as PUSH_SHARED_SECRET>', 'push_shared_secret');`
   (To rotate: `select vault.update_secret(id, '<new>') from vault.secrets where name='push_shared_secret';` and update the Edge secret.) Optional override of the function URL: vault secret `push_function_url`.
4. Client (TODO, not implemented): enable the Push Notifications capability in Xcode (adds `aps-environment` to `Couplion.entitlements`), call `registerForRemoteNotifications`, and upsert the hex token into `device_tokens(user_id, apns_token, environment)` (RLS already allows own insert/delete; `environment` = `sandbox` for debug builds, `production` for TestFlight/App Store). Delete the row on sign-out. Add localized strings for loc-keys `push.new_message`, `push.daily_answer`, `push.game_turn` in `Localizable.strings`.

### Privacy notes
- Payload is only `aps.alert.loc-key` (no args), `sound`, `thread-id: "couplion"`. No message text, names, answers, couple or user ids are sent to Apple. The DB-to-function request carries only kind and recipient id.
- Daily Question: the push says only that the partner answered; answer content is never included, and answers stay hidden until both have answered.
- The shared secret lives in Supabase Vault and Edge secrets only, never in client code or Git.
- Pushes respect per-kind toggles and quiet hours; at most one per kind per 30 s per recipient; `apns-collapse-id` replaces stale ones.

## Migrations 0016-0017
- **0016** `ttt_server_validation`: `submit_move` now validates Tic-Tac-Toe on the server (exactly one empty cell filled with the mover's
  mark; `finished`/`winner` must match the board; error `ILLEGAL_MOVE`). `create_game` requires an empty board. Nardy is still validated
  by the client only. Test: `supabase/tests/ttt_state_valid.sql` (12/12 cases passed when applied to Couplion-dev).
- **0017** `export_my_data()`: returns the caller's own content as JSON (no partner content, no token hashes, no soft-deleted rows).
  `anon` cannot execute it.
