# Database Schema — Proposed Logical Model

This is a logical starting point, not an executable migration. Confirm exact columns, indexes, retention and RLS policies before applying migrations.

## 1. Core tables

### `profiles`
- `id UUID PK` references auth user.
- `display_name TEXT NOT NULL`
- `username TEXT NULL` (unique rule OPEN)
- `avatar_path TEXT NULL`
- `timezone TEXT NOT NULL`
- `created_at`, `updated_at TIMESTAMPTZ`
Personal profile data. Only owner may update; partner-readable fields must be explicitly limited.

### `couples`
- `id UUID PK`
- `status TEXT` (`pending`, `active`, `ended`)
- `relationship_start_date DATE NULL`
- `timezone TEXT NULL` (shared timezone decision OPEN)
- `created_by UUID`
- `created_at`, `updated_at`
A Couple Space represents exactly two active members after pairing.

### `couple_members`
- `couple_id UUID`
- `user_id UUID`
- `role TEXT`
- `joined_at TIMESTAMPTZ`
- `left_at TIMESTAMPTZ NULL`
Unique active membership constraint per user (if one active couple per user is approved); unique active member count <= 2 enforced transactionally/server-side.

### `invitations`
- `id UUID PK`
- `couple_id UUID`
- `created_by UUID`
- `token_hash TEXT UNIQUE` (never store raw token)
- `expires_at TIMESTAMPTZ`
- `consumed_at TIMESTAMPTZ NULL`
- `revoked_at TIMESTAMPTZ NULL`
- `created_at TIMESTAMPTZ`
Raw invite token returned once to creator; store only hash.

### `messages`
- `id UUID PK`
- `couple_id UUID`
- `sender_id UUID`
- `body TEXT`
- `client_message_id UUID` (idempotency)
- `created_at TIMESTAMPTZ`
- `edited_at`, `deleted_at` nullable
Unique `(sender_id, client_message_id)`. Define max length and abuse controls.

### `message_reactions`
- `message_id UUID`
- `user_id UUID`
- `reaction TEXT`
- `created_at TIMESTAMPTZ`
Unique `(message_id, user_id, reaction)`.

### `daily_questions`
- `id UUID PK`
- `question_text TEXT`
- `category TEXT`
- `locale TEXT`
- `active_date DATE`
- `active BOOLEAN`
Question catalog; admin-managed.

### `couple_daily_questions`
- `id UUID PK`
- `couple_id UUID`
- `question_id UUID`
- `local_date DATE`
- `status TEXT`
Unique `(couple_id, local_date)`.

### `daily_answers`
- `id UUID PK`
- `couple_daily_question_id UUID`
- `user_id UUID`
- `answer_text TEXT`
- `submitted_at TIMESTAMPTZ`
- `skipped_at TIMESTAMPTZ NULL`
Unique `(couple_daily_question_id, user_id)`. RLS must prevent reading partner answer until reveal condition is met; consider server RPC/view rather than broad table select.

### `milestones`
- `id UUID PK`
- `couple_id UUID`
- `title TEXT`
- `type TEXT`
- `event_date DATE`
- `recurrence TEXT`
- `reminder_config JSONB`
- `created_by UUID`
- `created_at`, `updated_at TIMESTAMPTZ`.

### `memories`
- `id UUID PK`
- `couple_id UUID`
- `created_by UUID`
- `storage_path TEXT`
- `media_type TEXT`
- `title TEXT NULL`
- `taken_at DATE NULL`
- `created_at TIMESTAMPTZ`
- `deleted_at TIMESTAMPTZ NULL`.

### `game_sessions`
- `id UUID PK`
- `couple_id UUID`
- `game_type TEXT`
- `status TEXT`
- `state JSONB`
- `current_turn_user_id UUID NULL`
- `version BIGINT`
- `created_at`, `updated_at`, `completed_at`.

### `device_tokens`
- `id UUID PK`
- `user_id UUID`
- `platform TEXT`
- `token TEXT`
- `updated_at TIMESTAMPTZ`
- `revoked_at TIMESTAMPTZ NULL`.

### `entitlements`
- `id UUID PK`
- `couple_id UUID`
- `provider TEXT`
- `provider_customer_id TEXT`
- `entitlement_key TEXT`
- `status TEXT`
- `expires_at TIMESTAMPTZ NULL`
- `updated_at TIMESTAMPTZ`.
Webhook events must be idempotent and verified.

## 2. Constraints and indexes
- Index every foreign key used in RLS and list queries.
- Index messages `(couple_id, created_at DESC)`.
- Index memories `(couple_id, created_at DESC)`.
- Unique invitation token hash.
- Unique daily question per couple/local date.
- Unique answer per user/question.
- Enforce no more than two active members transactionally.
- Add check constraints for enums/status values where practical.

## 3. Data lifecycle
Define retention and deletion for messages, memories, answers, invitations, device tokens, billing records and audit events. Do not cascade-delete shared records accidentally when one profile is deleted. Unpairing and account deletion policy is OPEN.

## 4. Migration discipline
All schema changes are versioned migrations. Test migrations on a disposable/staging database. Add RLS tests for both partners, unrelated users, unpaired users and deleted/ended memberships.
