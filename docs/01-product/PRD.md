# Product Requirements Document (PRD)

**Version:** 1.2 working baseline  
**Status:** Product baseline for discovery and implementation planning  
**Tagline:** A Private World for Two.

## 1. Product overview
Couplion is a private digital space for two consenting adults. It combines private communication, shared activities, relationship milestones, memories and small emotional gestures. It is not intended to replace every messaging app; its purpose is to make a couple's shared life more interactive and meaningful.

## 2. Goals
- Make it easy for two people to create a shared Couple Space.
- Encourage meaningful, optional daily interaction.
- Provide reliable private communication.
- Preserve shared memories and milestones.
- Deliver a polished, accessible and trustworthy mobile experience.
- Validate sustainable freemium monetization without paywalling essential connection.

## 3. Non-goals for MVP
- Public social feed, followers or discovery.
- Dating/matching functionality.
- Group chats or groups larger than two.
- Covert or always-on location tracking.
- Voice/video calls unless separately approved.
- AI relationship diagnosis, therapy or claims about relationship health.
- Punitive streaks, guilt prompts or engagement mechanics that shame inactivity.

## 4. Target users
Adults 18–35 initially, including long-distance couples, same-city couples, new relationships and long-term couples. Do not collect unnecessary sensitive information. If date of birth is collected, define age gate, retention and deletion requirements before launch.

## 5. Navigation and information architecture
Five primary destinations: Home, Chat, Together, Memories, Profile. Secondary screens are pushed from these tabs and must provide clear back navigation.

## 6. Functional requirements

### 6.1 Authentication and account
Support Sign in with Apple, Google and email registration/login; password reset; profile image; display name; optional username; timezone; logout; account deletion. Authentication failures must be understandable and recoverable. Use provider-compliant account linking and deletion. Never expose private account data to another user.

### 6.2 Partner pairing
1. User A creates an account and a pending invitation.
2. Server creates a cryptographically random, single-use invitation token with expiry.
3. User A shares a universal link or code.
4. User B opens it and authenticates.
5. Both users see clear identities and explicitly confirm.
6. Server atomically creates a Couple Space with exactly two active members and consumes the invitation.

Rules: one active Couple Space per user unless product owner approves otherwise; no more than two active members; invitations expire and cannot be reused; server validates all transitions; pairing cannot happen silently. Unpairing is explicit, confirmed and does not silently delete either personal account.

### 6.3 Home dashboard
Display a personalized greeting; partner avatars; presence/last-active only if privacy settings allow; relationship counter; Daily Question status and CTA; quick actions (Poke, Play Together, Add Memory, Anniversaries); next milestone countdown; optional recent activity. Prioritize the counter and Daily Question. Do not overload the dashboard. If unpaired, show a purposeful invitation state rather than broken cards.

### 6.4 Relationship counter and milestones
Members can set a relationship start date. Display “Together for N days” with a clear start-date label. Support first date, first message, birthdays and custom milestones. Shared date edits must be visible to both. Define timezone, leap-day and inclusive-day semantics; do not infer date from locale. Add tests for DST and timezone changes.

### 6.5 Private chat
MVP: real-time text messages, emoji, reactions, timestamps, pagination, delivery/read state only if reliable, push notifications and retry behavior. Later: voice notes, image/video, GIFs, themes and disappearing messages. Chat is a core Free feature. Do not claim E2EE without a reviewed protocol and implementation.

### 6.6 Love Poke
Predefined gestures: Miss You, Hug, Kiss, Thinking of You, Love You. Poke creates an in-app event and optional push. Include notification preferences, cooldown/rate limits, mute and abuse reporting/blocking path where needed. Do not allow notification flooding.

### 6.7 Daily Questions
Both partners receive the same daily question. Categories: Fun, Deep, Memories, Future, Relationship, Romantic and Would You Rather. Each submits one answer; default behavior hides each answer until both have submitted, then reveals together. Users can skip. Saving to Memories must be explicit and reversible where feasible. Define question timezone boundary and behavior when a partner misses a day.

### 6.8 Anniversaries and reminders
Add/edit/delete shared milestones; support annual recurrence; countdown; per-user reminder preferences and timezone. Editing/deleting must invalidate obsolete scheduled notifications. Avoid duplicate reminders.

### 6.9 Together — games
MVP candidates from initial PRD: Tic-Tac-Toe and Domino. Phase 2: Backgammon (Nərd), Cards, Truth or Dare, Would You Rather and Couple Quiz. Phase 3: Chess, mini challenges and arcade games. Product owner must confirm MVP scope. Game requirements: invite/accept, authoritative turn validation, real-time state sync, reconnection/resume, history, timeout/abandon handling and deterministic rules. Prefer one polished game over multiple unreliable games.

### 6.10 Shared Memories
Add photos/videos with title, date, optional tags/category; timeline and gallery; upload progress/retry; deletion; storage quotas; privacy and retention. Free allowance and Premium storage limits are OPEN. Media must be access-controlled and use short-lived signed access where appropriate.

### 6.11 Virtual Couple Pet — Phase 2
Shared pet can be selected, fed, played with, developed and customized. XP may be earned through shared activities. Avoid punitive decay, guilt or notifications that imply neglect.

### 6.12 Live location — later, not MVP
Only with explicit, revocable, time-bounded consent, visible sharing status, stop control and separate background permission. No covert tracking and no assumption that partners owe each other location access.

### 6.13 Voice/video — later
Potential voice rooms, video calls, Watch Together and karaoke. Requires SDK, cost, privacy, safety, reliability and licensing review. Karaoke music rights are a separate blocker.

## 7. Monetization
Freemium. Free baseline: registration, pairing, text chat, counter, Love Poke, daily questions, basic anniversaries, basic profile and limited games. Premium candidates: all games, expanded Memories storage, themes, widgets, exclusive question packs and customization.

Initial price hypotheses from source PRD: USD 7.99 monthly and USD 49.99 yearly. These are not final prices. Validate regional price tiers, taxes, store fees and willingness to pay.

### Couple-level entitlement
Intended concept: one subscription entitlement shared by both members. RevenueCat does not automatically resolve all couple ownership cases. Define entitlement owner, partner access, unpairing, refunds, account deletion, transfer, re-pairing, grace periods and store restore behavior before implementation.

## 8. Non-functional requirements
- Security: server-side authorization for every private/shared record.
- Reliability: offline-aware UI and recoverable network failures.
- Performance: avoid blocking first frame; paginate long lists; optimize media.
- Accessibility: screen reader semantics, scalable text, contrast, touch targets.
- Localization: externalize all user-facing strings; support date/time locale.
- Observability: crash reporting and privacy-conscious analytics.
- Maintainability: typed models, feature boundaries, tests and migrations.
- Platform: correct safe areas, keyboard behavior, app lifecycle and push permissions.

## 9. Acceptance criteria
A release candidate must demonstrate successful onboarding, safe pairing, cross-device chat, daily question mutual reveal, milestone CRUD and notifications, at least the approved game scope, privacy isolation, account deletion flow, subscription restore behavior, accessibility checks and a clean release build. See QA and Definition of Done.

## 10. Product decisions
All unresolved choices are tracked in `OPEN_DECISIONS.md`. Do not treat hypotheses as confirmed requirements.
