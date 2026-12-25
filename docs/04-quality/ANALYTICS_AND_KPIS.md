# Analytics and KPIs

## 1. North-star metric
**Weekly Active Couples (WAC):** number of Couple Spaces where both members are active in a week and at least one meaningful shared action occurs. Define event criteria precisely before dashboards.

## 2. Funnel
- `onboarding_started`
- `onboarding_completed`
- `signup_started`
- `signup_completed`
- `profile_completed`
- `invite_created`
- `invite_opened`
- `pairing_completed`
- `first_shared_action`
- `daily_question_answered`
- `message_sent`
- `game_started`
- `memory_added`
- `premium_paywall_viewed`
- `purchase_started`
- `purchase_completed`
- `purchase_restored`

## 3. Retention and monetization
Track D1/D7/D30 retention by user and couple; weekly active couples; pairing conversion; time-to-pair; daily question completion; meaningful weekly activity; paywall-to-purchase conversion; trial conversion if applicable; subscription churn; refund rate; revenue per active couple.

## 4. Reliability
Crash-free sessions/users, startup time, screen load latency, message send success/latency, invitation acceptance success, realtime reconnect success, notification delivery diagnostics.

## 5. Privacy rules for analytics
- Never collect message text, daily answer text, photos, invite tokens or precise location.
- Avoid unnecessary identifiers; use pseudonymous analytics IDs.
- Provide consent/opt-out where required.
- Document retention and vendors.
- Do not infer relationship health or sensitive traits.

## 6. Event governance
Every event must have owner, purpose, properties, retention and privacy classification. Do not add ad hoc tracking without review.
