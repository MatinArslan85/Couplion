-- 0011: account deletion with a 30-day grace period (owner decision PD-17, 2026-11-02).
-- Rules: the user can cancel during the 30 days. After that, the account, profile and personal data are deleted;
-- content shared with the partner stays with the partner and is attributed to the "Deleted user" placeholder.
-- If no active member remains, the couple space and all its data are deleted (storage objects: see the storage-janitor function).

alter table public.account_deletion_requests
  add column scheduled_for timestamptz,
  add column cancelled_at timestamptz,
  add column completed_at timestamptz;
update public.account_deletion_requests set scheduled_for = requested_at + interval '30 days' where scheduled_for is null;
alter table public.account_deletion_requests alter column scheduled_for set not null;
alter table public.account_deletion_requests alter column scheduled_for set default (now() + interval '30 days');

-- Requests now go through the RPC only.
drop policy if exists account_deletion_insert_own on public.account_deletion_requests;
revoke insert, update, delete on public.account_deletion_requests from anon, authenticated;

-- Anonymous audit trail without any user reference (an FK to auth.users would block the deletion).
create table public.account_deletion_log (
  id uuid primary key default gen_random_uuid(),
  completed_at timestamptz not null default now()
);
alter table public.account_deletion_log enable row level security;
revoke all on public.account_deletion_log from anon, authenticated;

-- Placeholder author for content that outlives its author. Cannot sign in (banned, no credentials).
insert into auth.users (id, instance_id, aud, role, banned_until, created_at, updated_at)
values ('00000000-0000-0000-0000-00000000d3ad', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        'infinity', now(), now())
on conflict (id) do nothing;
insert into public.profiles (id, display_name)
values ('00000000-0000-0000-0000-00000000d3ad', 'Deleted user')
on conflict (id) do nothing;

create function public.request_account_deletion() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); r public.account_deletion_requests;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select * into r from public.account_deletion_requests where user_id = uid and status = 'requested';
  if not found then
    insert into public.account_deletion_requests (user_id) values (uid) returning * into r;
  end if;
  return jsonb_build_object('ok', true, 'scheduled_for', r.scheduled_for);
end $$;

create function public.cancel_account_deletion() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); n int;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  update public.account_deletion_requests set status = 'cancelled', cancelled_at = now()
   where user_id = uid and status = 'requested';
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'cancelled', n > 0);
end $$;

create function public.my_account_deletion() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); r public.account_deletion_requests;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select * into r from public.account_deletion_requests where user_id = uid and status = 'requested';
  return jsonb_build_object('ok', true, 'pending', found, 'scheduled_for', r.scheduled_for);
end $$;

-- Internal: executes the deletion. Not callable by clients.
create function public.purge_user(p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  ghost constant uuid := '00000000-0000-0000-0000-00000000d3ad';
  c uuid; t text;
begin
  if p_user is null or p_user = ghost then return; end if;
  -- Guard/immutability triggers must not block re-attribution; FK integrity is kept by the ordering below.
  set local session_replication_role = replica;

  -- The placeholder joins each of the user's couples as a departed member (needed by the composite FKs).
  insert into public.couple_members (couple_id, user_id, role, left_at)
    select couple_id, ghost, 'member', now() from public.couple_members where user_id = p_user
  on conflict do nothing;

  -- Personal data is deleted.
  delete from public.mood_entries where user_id = p_user;
  delete from public.daily_answers where user_id = p_user;
  delete from public.user_settings where user_id = p_user;
  delete from public.notification_prefs where user_id = p_user;
  delete from public.device_tokens where user_id = p_user;
  delete from public.event_reminders where user_id = p_user;
  delete from public.message_receipts where user_id = p_user;
  delete from public.long_distance_zones where user_id = p_user;
  delete from public.wish_items where owner_user_id = p_user;
  delete from public.invite_attempts where user_id = p_user;
  delete from public.invitations where created_by = p_user;
  delete from public.account_deletion_requests where user_id = p_user;

  -- Shared content stays with the partner, attributed to the placeholder.
  update public.bucket_items set added_by = ghost where added_by = p_user;
  update public.bucket_items set completed_by = ghost where completed_by = p_user;
  update public.budget_expenses set created_by = ghost where created_by = p_user;
  update public.budget_expenses set paid_by = ghost where paid_by = p_user;
  update public.calendar_events set created_by = ghost where created_by = p_user;
  update public.capsule_entries set author_id = ghost where author_id = p_user;
  update public.couple_entitlements set purchased_by = ghost where purchased_by = p_user;
  update public.couple_settings set updated_by = ghost where updated_by = p_user;
  update public.couples set created_by = ghost where created_by = p_user;
  update public.date_idea_states set updated_by = ghost where updated_by = p_user;
  update public.game_sessions set player1_id = ghost where player1_id = p_user;
  update public.game_sessions set player2_id = ghost where player2_id = p_user;
  update public.game_sessions set resigned_by = ghost where resigned_by = p_user;
  update public.game_sessions set turn_user_id = ghost where turn_user_id = p_user;
  update public.game_sessions set winner_id = ghost where winner_id = p_user;
  update public.invitations set consumed_by = ghost where consumed_by = p_user;
  update public.long_distance_settings set updated_by = ghost where updated_by = p_user;
  update public.long_distance_zones set updated_by = ghost where updated_by = p_user;
  update public.love_notes set author_id = ghost where author_id = p_user;
  update public.memories set created_by = ghost where created_by = p_user;
  update public.messages set sender_id = ghost where sender_id = p_user;
  update public.monthly_date_budgets set created_by = ghost where created_by = p_user;
  update public.savings_contributions set created_by = ghost where created_by = p_user;
  update public.savings_contributions set contributor_id = ghost where contributor_id = p_user;
  update public.savings_goals set created_by = ghost where created_by = p_user;
  update public.time_capsules set created_by = ghost where created_by = p_user;
  update public.watch_plans set created_by = ghost where created_by = p_user;
  update public.wish_items set created_by = ghost where created_by = p_user;

  -- Leave the couples; dissolve those with no active member left.
  for c in select couple_id from public.couple_members where user_id = p_user loop
    delete from public.couple_members where couple_id = c and user_id = p_user;
    if not exists (select 1 from public.couple_members where couple_id = c and left_at is null) then
      for t in
        select ic.table_name from information_schema.columns ic
          join information_schema.tables it on it.table_schema = ic.table_schema and it.table_name = ic.table_name and it.table_type = 'BASE TABLE'
         where ic.table_schema = 'public' and ic.column_name = 'couple_id' and ic.table_name <> 'couples'
      loop
        execute format('delete from public.%I where couple_id = $1', t) using c;
      end loop;
      delete from public.couples where id = c;
    end if;
  end loop;

  delete from public.profile_private where id = p_user;
  delete from public.profiles where id = p_user;
  delete from auth.users where id = p_user;
  insert into public.account_deletion_log default values;
end $$;

create function public.process_due_deletions() returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n integer := 0;
begin
  for r in select user_id from public.account_deletion_requests where status = 'requested' and scheduled_for <= now() loop
    perform public.purge_user(r.user_id);
    n := n + 1;
  end loop;
  return n;
end $$;

revoke all on function public.purge_user(uuid), public.process_due_deletions() from public, anon, authenticated;
revoke all on function public.request_account_deletion(), public.cancel_account_deletion(), public.my_account_deletion() from public, anon;
grant execute on function public.request_account_deletion(), public.cancel_account_deletion(), public.my_account_deletion() to authenticated;

create extension if not exists pg_cron;
select cron.schedule('process-account-deletions', '15 3 * * *', 'select public.process_due_deletions()');
