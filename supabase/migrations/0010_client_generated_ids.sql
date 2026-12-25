-- 0010: allow client-generated primary keys (optimistic UI) on the 0006 tables.
-- Safe: a duplicate id is rejected by the primary key; couple_id/author are still enforced by RLS and triggers.
grant insert (id) on public.love_notes, public.time_capsules, public.capsule_entries, public.memories, public.memory_media to authenticated;

-- user_settings had RLS policy user_settings_own but no table privileges (found by the two-user live test).
grant select on public.user_settings to authenticated;
grant insert (user_id, share_mood, send_read_receipts, show_online_presence) on public.user_settings to authenticated;
grant update (share_mood, send_read_receipts, show_online_presence) on public.user_settings to authenticated;
-- PostgREST upsert (ON CONFLICT DO UPDATE) also sets the conflict column; RLS WITH CHECK pins user_id to auth.uid().
grant update (user_id) on public.user_settings to authenticated;
