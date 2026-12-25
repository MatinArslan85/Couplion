# User Flows

## Flow 1 — New user registration
Launch → onboarding (skip/complete) → choose Apple/Google/Email → authenticate → profile setup → pairing choice → create invite or enter invite → Home after successful pairing.

Branches:
- Existing account: route to login.
- Email verification required: show resend and change-email actions.
- Network failure: preserve safe form state and retry.
- User skips pairing: show unpaired Home with clear invite CTA; do not fabricate partner data.

## Flow 2 — Invite partner
Paired? No → Invite Partner → server creates invitation → display share sheet/link/code and expiry → pending state → invited partner opens link → authentication → inviter identity preview → explicit accept → server atomic pairing → both receive confirmation.

Error branches: expired, revoked, already used, inviter already paired, invitee already paired, self-acceptance, invalid token, network race. All errors must be actionable and not reveal private account data.

## Flow 3 — Daily Question
Home → Daily Question → read prompt → type answer → submit → pending state (own answer visible; partner answer hidden) → partner submits → server marks both answered → both clients receive reveal event → show both answers → optional Save to Memories.

Skip: record skipped state only if required for analytics; do not penalize. Late answer behavior is OPEN.

## Flow 4 — Send a chat message
Chat tab → conversation → compose → send → optimistic pending bubble → server acknowledgement → sent state. Failure: show failed state and retry with idempotency key. Reconnect: reconcile local pending messages without duplicates.

## Flow 5 — Add a memory
Memories → Add → choose media using OS picker → show shared-space visibility and file limits → upload to private storage → create metadata record → show in timeline. Failure: retry/cancel; deletion behavior follows retention policy.

## Flow 6 — Add anniversary
Home shortcut or Profile → Anniversaries → Add milestone → title/type/date/recurrence/reminder → validate → save → update countdown → schedule notification per each member's preference.

## Flow 7 — Start a game
Together → select game → invite partner → partner accepts → server creates game session → turn-based actions validated server-side → real-time update → reconnect/resume → complete → store result/history.

## Flow 8 — Manage Premium
Profile → Premium → display plans and exact localized billing terms → purchase through store → validate receipt/entitlement server-side → update both partners only according to approved couple entitlement policy → restore purchases available.

## Flow 9 — Unpair
Profile → Couple Settings → Unpair → explain consequences for chat, memories, games and subscription → explicit confirmation → server revokes membership and access → show unpaired state. Data retention/export/deletion rules must be approved before shipping.

## Navigation rules
- Five primary tabs remain stable.
- Secondary screens use native-feeling back navigation.
- Deep links must resolve safely after authentication.
- If session expires, preserve intended destination and return after login.
