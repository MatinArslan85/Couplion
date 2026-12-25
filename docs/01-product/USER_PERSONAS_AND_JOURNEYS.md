# User Personas and Journeys

Personas are behavioral design tools, not claims about every customer. Validate them with interviews and usability tests.

## Persona A — Long-distance couple
- **Context:** Partners live in different cities/countries and cannot meet daily.
- **Needs:** Lightweight daily rituals, reliable chat, shared games, memories and reminders across time zones.
- **Pain points:** Fragmented apps, asynchronous replies, feeling disconnected.
- **Design implications:** Timezone-aware daily questions; clear sent/read states; reconnectable games; low-bandwidth and offline-friendly states.
- **Success:** Both partners voluntarily complete at least one meaningful shared activity each week.

## Persona B — Same-city couple
- **Context:** Partners meet regularly but want a playful private space.
- **Needs:** Quick gestures, milestones, photo memories and simple games.
- **Pain points:** Apps that feel like chores or duplicate existing messaging.
- **Design implications:** Fast launch, lightweight Home, no forced daily streaks.
- **Success:** The app adds small moments without creating notification fatigue.

## Persona C — New relationship
- **Context:** Partners are learning about each other.
- **Needs:** Fun and low-pressure questions, consent-based pairing, easy account setup.
- **Pain points:** Overly intimate prompts too early, unclear privacy.
- **Design implications:** Question categories and skip controls; explain what becomes shared.
- **Success:** Both users understand the shared-space model and feel in control.

## Persona D — Long-term couple
- **Context:** Partners have years of shared history.
- **Needs:** Anniversary timeline, searchable memories, custom milestones.
- **Pain points:** Existing photos and dates scattered across services.
- **Design implications:** Timeline, metadata, import/export policy, storage limits and deletion clarity.
- **Success:** They can add and revisit memories with minimal effort.

## Core journey: first partner creates a space
1. Opens app and understands the product promise.
2. Chooses sign-up provider.
3. Creates profile with minimum required information.
4. Sees why pairing is needed and what will be shared.
5. Generates invite link/code.
6. Shares it outside the app.
7. Waits in a clear pending state with resend/revoke/expiry information.

## Core journey: invited partner joins
1. Opens universal link or enters code.
2. Sees inviter identity and invitation expiry.
3. Authenticates or creates account.
4. Reviews consent and shared-space explanation.
5. Explicitly accepts.
6. Both users see confirmation and land on Home.

## Core journey: daily question
1. User opens Home and sees today's question.
2. Reads category and submits answer or skips.
3. Sees a pending reveal state; partner's answer remains hidden.
4. When both have answered, both are notified and answers are revealed.
5. Each may optionally save the exchange to Memories.

## Core journey: chat
1. User opens Chat.
2. Loads recent messages and paginates older history.
3. Sends text/emoji.
4. Message enters sending state, then sent/failed state.
5. Retry is available without duplicate send.
6. Push notification respects recipient settings and preview privacy.

## Core journey: unpairing
1. User opens Couple Settings.
2. Reads consequences: access to shared content, Premium entitlement and pending games.
3. Confirms identity/intent if required.
4. Server atomically ends active membership and revokes relevant sessions/access.
5. Both users receive neutral, non-judgmental status messaging.
6. Shared-data retention/export/deletion follows approved policy.
