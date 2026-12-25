-- 0012: hardening found by the backend gap review.
-- 1. Savings total can never go below zero (the client enforced it, the server did not).
create function public.enforce_savings_floor() returns trigger
language plpgsql security definer set search_path = '' as $$
declare total numeric;
begin
  perform 1 from public.savings_goals where id = new.goal_id for update;   -- serialise concurrent edits per goal
  select coalesce(sum(amount), 0) into total from public.savings_contributions
   where goal_id = new.goal_id and deleted_at is null and id <> new.id;
  if new.deleted_at is null then total := total + new.amount; end if;
  if total < 0 then
    raise exception 'SAVINGS_BELOW_ZERO' using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.enforce_savings_floor() from public, anon, authenticated;
create trigger savings_floor before insert or update on public.savings_contributions
  for each row execute function public.enforce_savings_floor();

-- 2. Read receipts are delivered live.
alter publication supabase_realtime add table public.message_receipts;

-- 3. Covering indexes for foreign keys.
create index if not exists capsule_entries_capsule_couple_idx on public.capsule_entries (capsule_id, couple_id);
create index if not exists couple_settings_updated_by_idx on public.couple_settings (updated_by);
create index if not exists couples_created_by_idx on public.couples (created_by);
create index if not exists daily_answers_question_couple_idx on public.daily_answers (question_id, couple_id);
create index if not exists invitations_consumed_by_idx on public.invitations (consumed_by);
create index if not exists memory_media_memory_couple_idx on public.memory_media (memory_id, couple_id);
create index if not exists savings_contributions_couple_goal_idx on public.savings_contributions (couple_id, goal_id);

-- 4. Reports (PD-16, minimal): a member can report content in their own couple space. Reports are write-only for
-- clients (reviewed by the operator); blocking = leave_couple().
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id) on delete cascade,
  reporter_id uuid not null references auth.users (id),
  kind text not null check (kind in ('message', 'memory', 'love_note', 'capsule_entry', 'media', 'other')),
  target_id uuid,
  reason text not null check (reason in ('abuse', 'harassment', 'unsafe', 'spam', 'other')),
  details text check (char_length(details) <= 1000),
  status text not null default 'open' check (status in ('open', 'reviewed', 'dismissed')),
  created_at timestamptz not null default now()
);
create index reports_couple_idx on public.reports (couple_id);
create index reports_reporter_idx on public.reports (reporter_id, created_at desc);
alter table public.reports enable row level security;
revoke all on public.reports from anon, authenticated;

create function public.report_content(p_kind text, p_target_id uuid, p_reason text, p_details text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid; recent int;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if p_kind not in ('message', 'memory', 'love_note', 'capsule_entry', 'media', 'other')
     or p_reason not in ('abuse', 'harassment', 'unsafe', 'spam', 'other')
     or char_length(coalesce(p_details, '')) > 1000 then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  select cm.couple_id into v_couple from public.couple_members cm
   where cm.user_id = uid and cm.left_at is null;
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  select count(*) into recent from public.reports where reporter_id = uid and created_at > now() - interval '1 day';
  if recent >= 20 then return jsonb_build_object('ok', false, 'code', 'RATE_LIMITED'); end if;
  insert into public.reports (couple_id, reporter_id, kind, target_id, reason, details)
  values (v_couple, uid, p_kind, p_target_id, p_reason, nullif(btrim(coalesce(p_details, '')), ''));
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.report_content(text, uuid, text, text) from public, anon;
grant execute on function public.report_content(text, uuid, text, text) to authenticated;
