# Technical Architecture

## 1. Architecture goals
Secure by default, testable, observable, maintainable, responsive and cost-aware. The app must support iOS and Android while respecting native platform conventions.

## 2. Stack proposal (provisional)
- Client: Flutter + Dart.
- State: Riverpod.
- Navigation/deep links: GoRouter or equivalent.
- Backend: Supabase.
- Database: PostgreSQL.
- Auth: Supabase Auth (Apple, Google, email).
- Realtime: Supabase Realtime or a dedicated service if scale/semantics require it.
- Media: private Supabase Storage buckets.
- Push: APNs + FCM through a trusted server-side sender.
- Subscription: StoreKit/Google Play Billing via RevenueCat, with server-side entitlement mapping.
- Analytics/crash: Firebase or privacy-reviewed alternative.

**Do not migrate an existing viable project without a written technical decision.** First audit current stack, code quality, build status, plugins and existing screens.

## 3. Client architecture
Organize by feature, not by screen-only dumping ground. Suggested structure:
- `lib/app/`: app bootstrap, router, theme, dependency setup.
- `lib/core/`: config, errors, network, shared widgets, utilities, analytics abstraction.
- `lib/features/<feature>/`: presentation, application/state, domain, data.
- `test/`: unit/widget tests.
- `integration_test/`: end-to-end app tests.

Feature modules: auth, profile, pairing, home, chat, daily_question, together, memories, anniversaries, premium, settings, notifications.

Use typed domain models and explicit DTO mapping. Avoid backend calls directly from build methods/widgets. Use repositories/services to isolate persistence and network details.

## 4. Backend boundaries
- Client uses public/anon key only.
- Privileged operations run in Edge Functions or trusted server.
- RLS is enabled on every user/couple-private table.
- Storage policies mirror database authorization.
- Database migrations are versioned and reviewed.
- Realtime channels are authorized; never trust a client-supplied couple_id without membership verification.

## 5. Environments
Separate development, staging and production projects. Each environment has separate auth providers, redirect URLs, APNs/FCM credentials and subscription configuration. Maintain `.env.example` with placeholders. Never commit service-role keys or signing secrets.

## 6. Reliability
- Offline and reconnect states.
- Idempotent writes for message sends, invitation acceptance and purchases.
- Retry with backoff for transient errors.
- Paginate messages and memories.
- Avoid unbounded realtime subscriptions.
- Handle app foreground/background lifecycle.
- Use server timestamps for authoritative events.

## 7. Performance
- Keep first frame fast; defer non-critical initialization.
- Resize/compress images appropriately.
- Lazy-load long lists and media.
- Cache only what is safe and define invalidation.
- Monitor startup, screen load, message send latency and crash-free sessions.

## 8. Observability
Log structured errors without message contents, invitation tokens, media URLs or personal data. Add crash reporting and privacy-conscious analytics. Provide correlation IDs for server operations where feasible.

## 9. Security review
Threat model pairing, chat, storage, realtime, account linking, subscription and unpairing. Conduct RLS tests and independent security review before public launch.

## 10. Proposed module boundaries
- AuthRepository: session and provider auth.
- ProfileRepository: personal profile.
- CoupleRepository: membership and couple metadata.
- InvitationService: create/accept/revoke/expire.
- ChatRepository: messages, pagination and realtime.
- QuestionRepository: daily question state and answer reveal.
- GameRepository: game sessions and validated moves.
- MemoryRepository: metadata and signed media access.
- MilestoneRepository: shared dates/reminders.
- EntitlementRepository: verified store entitlement state.
