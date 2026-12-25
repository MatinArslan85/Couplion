# UI/UX Specification

## 1. Design vision
Couplion is a premium private lifestyle product, not a generic messenger, dating app or social network. It should communicate intimacy, trust, togetherness, elegance and simplicity.

Reference quality: Apple, Linear, Notion, Airbnb and Calm for clarity, hierarchy and craft; do not copy their interfaces.

Avoid excessive hearts, pink gradients, cartoon visuals, childish styling, crowded dashboards, heavy shadows, cheap gradients and unnecessary glassmorphism.

## 2. Brand direction
- Wordmark: `Couplion`
- Tagline: `A Private World for Two.`
- Mark direction: two abstract linked forms/rings; recognizable at small sizes; avoid oversized literal heart.
- Primary accent: deep burgundy.
- Canvas: warm ivory / near-white.
- Secondary accents: muted rose, sage and soft gold.

## 3. Required screen inventory
### Foundation
1. Splash
2. Onboarding (3 slides)
3. Sign up
4. Login
5. Profile setup
6. Partner invitation
7. Pairing confirmation
8. Home dashboard
9. Chat list/conversation
10. Together hub
11. Game lobby/game board
12. Memories timeline/gallery
13. Memory details
14. Anniversaries list/create/edit
15. Daily Question answer/reveal
16. Couple profile
17. Settings
18. Notification settings
19. Privacy settings
20. Premium paywall
21. Subscription management
22. Bucket list
23. Date ideas
24. Shared calendar
25. Long distance
26. Love Notes (list, write/edit, sealed card)
27. Time Capsule (list, create, sealed/open detail)
28. Mood check-in (Home card, edit sheet; sharing is opt-in under Privacy)
29. Question packs (picker, from the Daily Question card)
30. Savings Journey (goal list, goal editor, journey map detail with replay, entry editor)
31. Date Budget (monthly road-trail map, month switcher, expense list, setup and expense editors)
32. Wishlist (Mine / Partner's / Shared segments, category chips)
33. Add wish (Manual / From link; link fetch only on explicit tap)
34. Wish detail (editable for owner/shared; read-only for partner's items)

### System states for every relevant screen
- Initial loading
- Empty
- Content
- Pull-to-refresh where appropriate
- Offline / reconnecting
- Permission denied
- Validation error
- Server error with retry
- Expired invitation
- Unpaired state
- Disabled/locked Premium state
- Accessibility/text scaling

## 4. Home screen — primary reference
The supplied screenshot is the visual baseline:
- compact brand header with linked-ring mark and wordmark;
- greeting and couple identity;
- partner activity indicator only if enabled;
- relationship counter card with days and start date;
- Daily Question card with question number/time remaining and mutual-answer state;
- clear primary CTA;
- quick action cards;
- five-tab bottom navigation.

Do not copy demo values such as Elena, Liam, 742 days or sample dates into production. Use seeded demo data only in previews/tests.

Suggested hierarchy:
1. Greeting / couple status
2. Relationship counter
3. Daily Question
4. Two or three quick actions
5. Upcoming milestone / recent activity

Avoid making every feature a large card. Keep the screen scrollable and safe-area aware.

## 5. Screen behavior
### Splash
Show brand mark and wordmark briefly while restoring session. Do not delay app for decorative animation.

### Onboarding
Three slides:
1. “Your own little world.” — “A private space where your relationship lives and grows.”
2. “Closer, every day.” — “Share moments, play together, and discover something new about each other.”
3. “Just the two of you.” — “Everything that matters to your relationship, in one place.”
Provide skip, pagination and Get Started. Respect reduced-motion settings.

### Sign-up
Apple, Google and Email choices; legal links; existing-account route. Explain why account is needed. Do not make Apple sign-in visually secondary on iOS.

### Login
Email/password, show/hide password, forgot password, Apple/Google where supported, create-account route, validation and recoverable errors.

### Profile setup
Profile image optional; display name required; username and date of birth only if approved. Explain visibility of each field.

### Invitation
Explain that an invite links exactly two accounts. Show create link/code, expiry, copy/share, revoke and pending status. Never expose raw token in analytics/logs.

### Pairing confirmation
Show both avatars/names and clear consent. Acceptance must be an explicit action.

### Chat
Readable message grouping, composer, emoji, send state, retry, date separators, pagination. Read receipts only if product decision approves. Protect notification previews based on settings.

### Together
Separate available games, active games and invitations. Show player status and clear rules. Game controls must be accessible and robust to reconnects.

### Truth or Dare (Together)
Local, no server state; each device draws its own cards (one device or on a call). Category list: Sweet & Simple (free), Flirty and Spicy 18+ (Premium, lock + calm explainer sheet, no purchase flow yet). Spicy 18+ needs a one-time local adults-only confirmation, revocable from the category list. Play screen: turn indicator (tap to switch), Truth / Dare / Random, flip-or-fade card (Reduce Motion respected), Skip always available (no points, streaks or scoring), Next, "Long-distance friendly" dare filter. Shuffled decks, no repeats until exhausted. Known limit: Premium gating is client-side because content ships in the app. Code: Models/TruthOrDare.swift, Features/Together/TruthOrDareView.swift.

### Memories
Timeline/gallery switch, add memory, upload progress, empty state, filters/tags only if useful. Make shared visibility explicit before upload.

### Anniversaries
Upcoming list, add/edit/delete, recurring event marker, reminder controls.

### Daily Questions
Question category, prompt, answer input, skip, pending/reveal states. Never leak partner answer before reveal condition is met.

### Profile/settings
Separate personal account settings from Couple Space settings. Include privacy, notifications, subscription, help, legal, logout and deletion.

### Paywall
Clear feature comparison, price period, trial terms if any, renewal/cancel details, restore purchases and terms/privacy links. No fake countdowns or misleading savings.

## 6. Interaction principles
- One primary action per screen.
- Keep destructive actions visually distinct and confirmed.
- Use haptics sparingly and only for meaningful feedback.
- Motion should clarify state, not delay tasks.
- Provide undo for reversible actions where possible.
- Avoid guilt language, streak loss warnings or pressure notifications.

## 7. Responsive and platform behavior
Respect safe areas, keyboard insets, Dynamic Type/text scaling, screen readers, reduced motion, orientation constraints and platform navigation. Do not hard-code one simulator size. Test small iPhones, large iPhones and common Android dimensions.

## 8. Content tone
Warm, concise, adult, inclusive and non-judgmental. Avoid assuming gender, marriage status or relationship stage. Support partner-selected names/pronouns if product scope allows. Never use coercive or guilt-inducing copy.
