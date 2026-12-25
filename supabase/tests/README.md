# Live two-user tests (Couplion-dev)

`e2e_pairing_lists.py` and `e2e_features.py` run against the real REST API as two users (pairing, chat, lists, wishlist,
calendar, notes, capsules, mood, daily question, money, memories, games) and check RLS (partner/outsider/anon).

Setup (each run needs a fresh pair; do NOT run against production):
1. Create two confirmed users `qa.a@couplion-test.dev` / `qa.b@couplion-test.dev` (password in the script) directly in `auth.users`
   plus `profiles` rows (SQL; see git history of this file's notes), ids `bbbbbbbb-0000-0000-0000-00000000000a/b`.
2. `python3 -I supabase/tests/e2e_features.py` (prints PASS/FAIL per check, `FAILS: []` when clean).
3. Delete the test couple and users afterwards (SET LOCAL session_replication_role = replica; delete by couple_id; delete users).
Known: `delete_love_note after unlock -> LOCKED` is expected. The publishable key in the scripts is client-safe by design.
TODO: wire into CI with a throw-away Supabase branch.
