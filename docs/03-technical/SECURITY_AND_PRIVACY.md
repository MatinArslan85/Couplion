# Security and Privacy Requirements

## 1. Principles
Privacy is a product feature. Collect the minimum data needed, explain sharing before it happens, make controls discoverable and avoid covert collection.

## 2. Authentication and sessions
- Use trusted identity providers and secure session storage.
- Support account recovery and provider account linking safely.
- Revoke sessions on logout/account deletion as appropriate.
- Protect deep links and invitation tokens from logs/referrers.
- Do not store passwords in app-managed plaintext.

## 3. Authorization
- Enable RLS on every private table.
- Every shared record must be accessible only to active members of its Couple Space.
- Validate membership server-side for writes and realtime subscriptions.
- Do not trust client-supplied `couple_id`, sender ID, game result or entitlement state.
- Test cross-couple access attempts explicitly.

## 4. Pairing security
- Generate high-entropy random invitation tokens server-side.
- Store token hashes, not raw tokens.
- Expire and consume invitations atomically.
- Prevent replay, self-acceptance, race conditions and joining a full/already-paired user.
- Rate-limit invitation creation and failed attempts.
- Do not reveal whether arbitrary user identifiers exist.

## 5. Chat and content
- Validate message size and content type.
- Escape/render user content safely.
- Add abuse controls, mute/report path and rate limits.
- Do not log message bodies or expose them to analytics.
- Never market E2EE unless technically implemented and independently audited.
- Define media scanning/abuse handling before enabling uploads.

## 5a. Chat media (PD-15, migration 0004_chat_media.sql)
- Private bucket `chat-media`; objects live under `<couple_id>/<uuid>.<ext>`. Storage RLS allows insert/select only for active members of that couple; the `send_media_message` RPC verifies the object is in the caller's couple folder and exists.
- Access is via signed URLs valid for 1 hour (requested per object; cached in memory only until about 5 minutes before expiry). URLs, tokens and object paths are never logged. Downloaded media is cached in the app's Caches directory and deleted on sign-out/unpair.
- EXIF/GPS and all other source metadata are stripped client-side: images are re-encoded from decoded pixels without copying properties; video is exported with the "for sharing" metadata filter.
- Server limits: image ≤10 MB, voice ≤10 MB and 0.5 s–300 s, video ≤50 MB and 0.5 s–120 s, allowed MIME types enforced by the bucket. Chat media is NOT end-to-end encrypted.
- No server-side malware or abuse scanning yet. This MUST be defined before wide release. PD-16 (blocking/reporting) is still OPEN.
- Objects are retained on unpair (pending PD-07); clients lose access through RLS. There is no deletion of media yet.
- Microphone is requested only when the user starts a voice message; the usage string says so. Photos use the system picker (no photo-library permission).

## 6. Storage
- Use private buckets.
- Use short-lived signed URLs or authenticated access.
- Validate file size, MIME type and ownership.
- Do not use predictable public paths as access control.
- Deletion must remove metadata and storage objects according to retention policy.

## 7. Notifications
- Store device tokens securely and revoke stale tokens.
- Respect opt-in and category preferences.
- Avoid sensitive message previews by default or provide a clear control.
- Rate-limit pokes and reminders.
- Do not include invite tokens or private answer content in push payloads.

## 8. Subscription security
- Validate store receipts/webhooks server-side.
- Make webhook processing idempotent.
- Never trust a client boolean such as `isPremium`.
- Define couple entitlement ownership and unpairing policy before launch.

## 9. Sensitive feature policy
- Location sharing is not MVP. If introduced, require explicit, revocable, time-limited consent and visible active status.
- No covert tracking.
- No relationship scoring, diagnosis or claims of therapy.
- Do not infer sensitive traits from messages or photos.

## 10. Account deletion and shared data
Before launch, document what happens to shared messages, memories, daily answers, games and subscription access when either member deletes an account or unpairs. Provide clear notice and legally compliant deletion/retention. Never silently transfer ownership.

## 10a. Financial figures (Savings Journey, Date Budget)
Amounts are user-entered only and treated as couple-scoped sensitive data: RLS must restrict them to the two active members, and they follow the same deletion/unpair rules as other shared data. The app never connects to banks and never requests or stores bank credentials, account numbers or card data. Amounts are stored as exact decimals, not floating point.

## 10b. Wishlist links
Only http/https URLs are accepted and opened; link metadata is fetched only after an explicit user tap (never automatically), because fetching reveals the user's IP to the site.

## 11. Security testing
- RLS matrix tests.
- Invitation replay/race tests.
- IDOR tests.
- Storage authorization tests.
- Realtime channel authorization tests.
- Subscription webhook spoof/replay tests.
- Dependency and secret scanning.
- Independent penetration/security review before broad release.
