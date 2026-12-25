# Couplion security model (current state)

Honest summary of what protects users and data today, and what does not. Not an independent audit.

## Enforced on the server (Couplion-dev, verified)
- RLS is enabled on every public table. Couple-scoped policies use `is_active_member(couple_id)`; the only exceptions are own-row policies
  (`invitations_select_creator`, `mood_entries_select_own`). Checked with a policy query on 2026-11-02.
- `anon` has no table grants and cannot execute any public function. Clients write most tables only through RPCs or column-level grants.
- Storage buckets `chat-media`, `memory-media`, `capsule-media` are private, have size and MIME limits, and policies check couple membership.
- Invitations are expiring, single-use, hashed and rate limited. A couple has at most two active members.
- Premium status is set only by the server after Apple verification (`verify-purchase`, `app-store-notifications`); clients read `get_entitlement()`.
- Tic-Tac-Toe moves are validated on the server (0016).
- Push payloads carry no message content. Reports are write-only for clients. Account deletion has a 30-day cancellable grace (PD-17).
- Users can export their own content (`export_my_data`, 0017).

## Not protected / known limits
- Messages and media are stored unencrypted at the application level (database/disk encryption only). Chat is NOT end-to-end encrypted;
  do not describe it as such. A real E2EE design is an OPEN product decision.
- Nardy move legality and the 18+ opt-in are client-side. Premium *content* ships inside the app, so locking it is UI only.
- No moderation scanning. Reports are stored for manual review; no review tooling exists yet.
- The linter still reports: leaked-password protection disabled (dashboard setting), `pg_net` in the public schema (moving it would
  break push triggers; left in place), and `SECURITY DEFINER` RPCs callable by `authenticated` (intended; each checks `auth.uid()`).
- Development and production are not separated yet; only Couplion-dev exists. Backups/PITR are not configured.

## Owner actions (cannot be done from code)
Auth dashboard settings (leaked passwords, SMTP, email confirmation, Apple provider), production project + secrets, backups,
APNs key, App Store Connect products, and a lawyer-reviewed Privacy Policy and Terms (retention, data export/deletion, age policy).
