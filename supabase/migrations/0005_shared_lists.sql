-- 0005_shared_lists: bucket list, date-idea state, wishlist, calendar + per-user reminders,
-- long-distance settings. Direct member-scoped RLS CRUD, no RPCs.
-- Authorization rules (enforced here, not only in the UI):
--  * every row carries couple_id; only ACTIVE members of that couple can read/write it
--  * author columns (added_by / created_by / user_id) are checked WITH CHECK = auth.uid()
--  * immutable columns (couple_id, authors, wish owner) are frozen by BEFORE UPDATE triggers
--  * deletion is soft (deleted_at) because retention is undecided (PD-17 OPEN); clients get no DELETE
--    grant except on event_reminders (a personal preference with no retention concern)
-- Wishlist rule (documented decision): partner can READ every wish in the couple. Items owned by a user
-- (owner_user_id = that user) are editable/deletable ONLY by the owner; shared items (owner_user_id null)
-- are editable by either member. Partner's private claim/spoiler tracking is not modelled (open).

-- ---------------------------------------------------------------- shared guard triggers
create function public.guard_bucket_items() returns trigger
language plpgsql set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if tg_op = 'INSERT' then
    new.added_by := uid;
    new.id := coalesce(new.id, gen_random_uuid());
    if new.is_done then new.completed_by := uid; new.completed_at := now();
    else new.completed_by := null; new.completed_at := null; end if;
  else
    if new.couple_id <> old.couple_id or new.added_by <> old.added_by or new.created_at <> old.created_at then
      raise exception 'IMMUTABLE_COLUMN';
    end if;
    if new.is_done and not old.is_done then new.completed_by := uid; new.completed_at := now();
    elsif not new.is_done then new.completed_by := null; new.completed_at := null;
    else new.completed_by := old.completed_by; new.completed_at := old.completed_at; end if;
    new.updated_at := now();
  end if;
  return new;
end $$;

create function public.guard_owned_row() returns trigger
language plpgsql set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  -- used by wish_items and calendar_events (both have couple_id, created_by, created_at)
  if tg_op = 'INSERT' then
    new.created_by := uid;
  else
    if new.couple_id <> old.couple_id or new.created_by <> old.created_by or new.created_at <> old.created_at then
      raise exception 'IMMUTABLE_COLUMN';
    end if;
    new.updated_at := now();
  end if;
  return new;
end $$;

create function public.guard_wish_items() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and new.owner_user_id is distinct from old.owner_user_id then
    raise exception 'IMMUTABLE_COLUMN';
  end if;
  if new.owner_user_id is not null and not exists (
      select 1 from public.couple_members m
      where m.couple_id = new.couple_id and m.user_id = new.owner_user_id and m.left_at is null) then
    raise exception 'OWNER_NOT_MEMBER';
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------- bucket_items
create table public.bucket_items (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  title text not null check (char_length(btrim(title)) between 1 and 200),
  note text not null default '' check (char_length(note) <= 2000),
  added_by uuid not null default auth.uid() references auth.users (id),
  is_done boolean not null default false,
  completed_by uuid references auth.users (id),
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (is_done or (completed_by is null and completed_at is null))
);
create index bucket_items_couple_idx on public.bucket_items (couple_id, created_at desc);
create index bucket_items_added_by_idx on public.bucket_items (added_by);
create index bucket_items_completed_by_idx on public.bucket_items (completed_by);
create trigger bucket_items_guard before insert or update on public.bucket_items
  for each row execute function public.guard_bucket_items();

-- ---------------------------------------------------------------- date_idea_states
-- idea_id is the catalogue key of a built-in idea (e.g. 'sunset-walk'); state is per couple.
create table public.date_idea_states (
  couple_id uuid not null references public.couples (id),
  idea_id text not null check (idea_id ~ '^[a-z0-9][a-z0-9-]{0,63}$'),
  saved boolean not null default false,
  done boolean not null default false,
  favorited boolean not null default false,
  updated_by uuid not null default auth.uid() references auth.users (id),
  updated_at timestamptz not null default now(),
  primary key (couple_id, idea_id)
);
create index date_idea_states_updated_by_idx on public.date_idea_states (updated_by);
create function public.guard_date_idea_states() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_by := (select auth.uid());
  new.updated_at := now();
  if tg_op = 'UPDATE' and (new.couple_id <> old.couple_id or new.idea_id <> old.idea_id) then
    raise exception 'IMMUTABLE_COLUMN';
  end if;
  return new;
end $$;
create trigger date_idea_states_guard before insert or update on public.date_idea_states
  for each row execute function public.guard_date_idea_states();

-- ---------------------------------------------------------------- wish_items
create table public.wish_items (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  owner_user_id uuid references auth.users (id),            -- null = shared wish
  title text not null check (char_length(btrim(title)) between 1 and 200),
  category text not null default 'other'
    check (category in ('fashion','tech','home','experiences','books','beauty','travel','food','other')),
  price numeric(14,2) check (price is null or price >= 0),
  currency_code char(3) not null default 'EUR' check (currency_code ~ '^[A-Z]{3}$'),
  url text check (url is null or (char_length(url) <= 2048 and url ~* '^https?://[^\s/]+[^\s]*$')),
  note text not null default '' check (char_length(note) <= 2000),
  priority smallint not null default 1 check (priority between 0 and 2),   -- 0 low, 1 medium, 2 high
  is_got boolean not null default false,
  image_path text,
  created_by uuid not null default auth.uid() references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index wish_items_couple_idx on public.wish_items (couple_id, created_at desc);
create index wish_items_owner_idx on public.wish_items (owner_user_id);
create index wish_items_created_by_idx on public.wish_items (created_by);
create trigger wish_items_guard_owned before insert or update on public.wish_items
  for each row execute function public.guard_owned_row();
create trigger wish_items_guard before insert or update on public.wish_items
  for each row execute function public.guard_wish_items();

-- ---------------------------------------------------------------- calendar_events
create table public.calendar_events (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  title text not null check (char_length(btrim(title)) between 1 and 200),
  type text not null default 'date' check (type in ('date','trip','anniversary')),
  starts_at timestamptz not null,
  repeats_yearly boolean not null default false,
  notes text not null default '' check (char_length(notes) <= 2000),
  location text check (location is null or char_length(location) <= 200),
  created_by uuid not null default auth.uid() references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (not repeats_yearly or type = 'anniversary'),
  unique (couple_id, id)
);
create index calendar_events_couple_idx on public.calendar_events (couple_id, starts_at);
create index calendar_events_created_by_idx on public.calendar_events (created_by);
create trigger calendar_events_guard before insert or update on public.calendar_events
  for each row execute function public.guard_owned_row();

-- Per-user reminder preference: each user reads/writes ONLY their own row (partner cannot see it).
create table public.event_reminders (
  couple_id uuid not null,
  event_id uuid not null,
  user_id uuid not null default auth.uid() references auth.users (id),
  reminder text not null check (reminder in ('none','one_day','one_hour')),
  updated_at timestamptz not null default now(),
  primary key (event_id, user_id),
  foreign key (couple_id, event_id) references public.calendar_events (couple_id, id) on delete cascade
);
create index event_reminders_user_idx on public.event_reminders (user_id);
create index event_reminders_couple_event_idx on public.event_reminders (couple_id, event_id);
create function public.guard_event_reminders() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and (new.event_id <> old.event_id or new.user_id <> old.user_id or new.couple_id <> old.couple_id) then
    raise exception 'IMMUTABLE_COLUMN';
  end if;
  new.updated_at := now();
  return new;
end $$;
create trigger event_reminders_guard before insert or update on public.event_reminders
  for each row execute function public.guard_event_reminders();

-- ---------------------------------------------------------------- long distance
-- One timezone row per member. The UI lets a user pick the partner's zone manually, so either
-- active member may write either member's row (user_id must be an active member). Never location data.
create table public.long_distance_zones (
  couple_id uuid not null references public.couples (id),
  user_id uuid not null references auth.users (id),
  timezone text not null check (char_length(timezone) between 1 and 64 and timezone ~ '^[A-Za-z0-9_+./-]+$'),
  updated_by uuid not null default auth.uid() references auth.users (id),
  updated_at timestamptz not null default now(),
  primary key (couple_id, user_id)
);
create index long_distance_zones_user_idx on public.long_distance_zones (user_id);
create index long_distance_zones_updated_by_idx on public.long_distance_zones (updated_by);

-- Per-couple optional countdown to the next meeting.
create table public.long_distance_settings (
  couple_id uuid primary key references public.couples (id),
  next_meeting_at timestamptz,
  next_meeting_label text check (next_meeting_label is null or char_length(next_meeting_label) <= 120),
  updated_by uuid not null default auth.uid() references auth.users (id),
  updated_at timestamptz not null default now()
);
create index long_distance_settings_updated_by_idx on public.long_distance_settings (updated_by);

-- "Watch or listen together" plans (LongDistanceView scheduler).
create table public.watch_plans (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  title text not null check (char_length(btrim(title)) between 1 and 200),
  starts_at timestamptz not null,
  created_by uuid not null default auth.uid() references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index watch_plans_couple_idx on public.watch_plans (couple_id, starts_at);
create index watch_plans_created_by_idx on public.watch_plans (created_by);
create trigger watch_plans_guard before insert or update on public.watch_plans
  for each row execute function public.guard_owned_row();

create function public.guard_long_distance() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_by := (select auth.uid());
  new.updated_at := now();
  if tg_op = 'UPDATE' and new.couple_id <> old.couple_id then raise exception 'IMMUTABLE_COLUMN'; end if;
  if tg_table_name = 'long_distance_zones' then
    if tg_op = 'UPDATE' and new.user_id <> old.user_id then raise exception 'IMMUTABLE_COLUMN'; end if;
    if not exists (select 1 from public.couple_members m
        where m.couple_id = new.couple_id and m.user_id = new.user_id and m.left_at is null) then
      raise exception 'OWNER_NOT_MEMBER';
    end if;
  end if;
  return new;
end $$;
create trigger long_distance_zones_guard before insert or update on public.long_distance_zones
  for each row execute function public.guard_long_distance();
create trigger long_distance_settings_guard before insert or update on public.long_distance_settings
  for each row execute function public.guard_long_distance();

-- ---------------------------------------------------------------- RLS
alter table public.bucket_items enable row level security;
alter table public.date_idea_states enable row level security;
alter table public.wish_items enable row level security;
alter table public.calendar_events enable row level security;
alter table public.event_reminders enable row level security;
alter table public.long_distance_zones enable row level security;
alter table public.long_distance_settings enable row level security;
alter table public.watch_plans enable row level security;

-- bucket_items
create policy bucket_select on public.bucket_items for select to authenticated
  using (public.is_active_member(couple_id) and deleted_at is null);
create policy bucket_insert on public.bucket_items for insert to authenticated
  with check (public.is_active_member(couple_id) and added_by = (select auth.uid()));
create policy bucket_update on public.bucket_items for update to authenticated
  using (public.is_active_member(couple_id))
  with check (public.is_active_member(couple_id));

-- date_idea_states
create policy date_idea_select on public.date_idea_states for select to authenticated
  using (public.is_active_member(couple_id));
create policy date_idea_insert on public.date_idea_states for insert to authenticated
  with check (public.is_active_member(couple_id) and updated_by = (select auth.uid()));
create policy date_idea_update on public.date_idea_states for update to authenticated
  using (public.is_active_member(couple_id)) with check (public.is_active_member(couple_id));

-- wish_items: partner reads all; owned items writable by owner only; shared by either member
create policy wish_select on public.wish_items for select to authenticated
  using (public.is_active_member(couple_id) and deleted_at is null);
create policy wish_insert on public.wish_items for insert to authenticated
  with check (public.is_active_member(couple_id) and created_by = (select auth.uid())
              and (owner_user_id is null or owner_user_id = (select auth.uid())));
create policy wish_update on public.wish_items for update to authenticated
  using (public.is_active_member(couple_id) and (owner_user_id is null or owner_user_id = (select auth.uid())))
  with check (public.is_active_member(couple_id) and (owner_user_id is null or owner_user_id = (select auth.uid())));

-- calendar_events
create policy event_select on public.calendar_events for select to authenticated
  using (public.is_active_member(couple_id) and deleted_at is null);
create policy event_insert on public.calendar_events for insert to authenticated
  with check (public.is_active_member(couple_id) and created_by = (select auth.uid()));
create policy event_update on public.calendar_events for update to authenticated
  using (public.is_active_member(couple_id)) with check (public.is_active_member(couple_id));

-- event_reminders: own rows only
create policy reminder_own_select on public.event_reminders for select to authenticated
  using (user_id = (select auth.uid()) and public.is_active_member(couple_id));
create policy reminder_own_insert on public.event_reminders for insert to authenticated
  with check (user_id = (select auth.uid()) and public.is_active_member(couple_id));
create policy reminder_own_update on public.event_reminders for update to authenticated
  using (user_id = (select auth.uid()) and public.is_active_member(couple_id))
  with check (user_id = (select auth.uid()) and public.is_active_member(couple_id));
create policy reminder_own_delete on public.event_reminders for delete to authenticated
  using (user_id = (select auth.uid()) and public.is_active_member(couple_id));

-- long distance
create policy ld_zones_select on public.long_distance_zones for select to authenticated
  using (public.is_active_member(couple_id));
create policy ld_zones_insert on public.long_distance_zones for insert to authenticated
  with check (public.is_active_member(couple_id) and updated_by = (select auth.uid()));
create policy ld_zones_update on public.long_distance_zones for update to authenticated
  using (public.is_active_member(couple_id)) with check (public.is_active_member(couple_id));
create policy ld_settings_select on public.long_distance_settings for select to authenticated
  using (public.is_active_member(couple_id));
create policy ld_settings_insert on public.long_distance_settings for insert to authenticated
  with check (public.is_active_member(couple_id) and updated_by = (select auth.uid()));
create policy ld_settings_update on public.long_distance_settings for update to authenticated
  using (public.is_active_member(couple_id)) with check (public.is_active_member(couple_id));
create policy watch_select on public.watch_plans for select to authenticated
  using (public.is_active_member(couple_id) and deleted_at is null);
create policy watch_insert on public.watch_plans for insert to authenticated
  with check (public.is_active_member(couple_id) and created_by = (select auth.uid()));
create policy watch_update on public.watch_plans for update to authenticated
  using (public.is_active_member(couple_id)) with check (public.is_active_member(couple_id));

-- ---------------------------------------------------------------- grants
revoke all on public.bucket_items, public.date_idea_states, public.wish_items, public.calendar_events,
  public.event_reminders, public.long_distance_zones, public.long_distance_settings, public.watch_plans
  from anon, authenticated;
grant select, insert, update on public.bucket_items, public.date_idea_states, public.wish_items,
  public.calendar_events, public.long_distance_zones, public.long_distance_settings, public.watch_plans
  to authenticated;
grant select, insert, update, delete on public.event_reminders to authenticated;

-- Trigger functions are not client-callable.
revoke execute on function public.guard_bucket_items(), public.guard_owned_row(), public.guard_wish_items(),
  public.guard_date_idea_states(), public.guard_event_reminders(), public.guard_long_distance()
  from public, anon, authenticated;

-- Realtime (postgres_changes honours RLS): shared lists and calendar update live for the partner.
alter publication supabase_realtime add table public.bucket_items, public.wish_items,
  public.calendar_events, public.date_idea_states;

-- ---------------------------------------------------------------- soft delete RPC
-- Direct UPDATE of deleted_at is impossible under RLS (the select policies hide deleted rows, so the new
-- row fails the policy). Soft delete therefore goes through this RPC, which re-checks the same rules.
-- p_kind: bucket | wish | event | watch_plan. Returns {ok, code?}. Codes: AUTH_REQUIRED, VALIDATION_FAILED,
-- NOT_FOUND (also for rows of other couples), FORBIDDEN (wish owned by the partner).
create function public.delete_shared_item(p_kind text, p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  n int;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if p_id is null or p_kind is null then return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED'); end if;
  if p_kind = 'bucket' then
    update public.bucket_items t set deleted_at = now() where t.id = p_id and t.deleted_at is null
      and exists (select 1 from public.couple_members m where m.couple_id = t.couple_id and m.user_id = uid and m.left_at is null);
  elsif p_kind = 'wish' then
    if exists (select 1 from public.wish_items t where t.id = p_id and t.deleted_at is null and t.owner_user_id is not null
               and t.owner_user_id <> uid
               and exists (select 1 from public.couple_members m where m.couple_id = t.couple_id and m.user_id = uid and m.left_at is null)) then
      return jsonb_build_object('ok', false, 'code', 'FORBIDDEN');
    end if;
    update public.wish_items t set deleted_at = now() where t.id = p_id and t.deleted_at is null
      and exists (select 1 from public.couple_members m where m.couple_id = t.couple_id and m.user_id = uid and m.left_at is null);
  elsif p_kind = 'event' then
    update public.calendar_events t set deleted_at = now() where t.id = p_id and t.deleted_at is null
      and exists (select 1 from public.couple_members m where m.couple_id = t.couple_id and m.user_id = uid and m.left_at is null);
  elsif p_kind = 'watch_plan' then
    update public.watch_plans t set deleted_at = now() where t.id = p_id and t.deleted_at is null
      and exists (select 1 from public.couple_members m where m.couple_id = t.couple_id and m.user_id = uid and m.left_at is null);
  else
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); end if;
  return jsonb_build_object('ok', true);
end $$;
revoke execute on function public.delete_shared_item(text, uuid) from public, anon;
grant execute on function public.delete_shared_item(text, uuid) to authenticated;
