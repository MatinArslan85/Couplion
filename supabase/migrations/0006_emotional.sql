-- 0006_emotional: love notes, time capsules, mood, per-user privacy settings, daily questions,
-- couple settings and memories. Reveal logic (time gates, both-answered, reciprocal sharing)
-- is enforced in the database: hidden data is either excluded by RLS or only returned by RPCs.
-- Retention (PD-07 / PD-17) is OPEN: rows are soft-deleted via RPC (deleted_at), never hard-deleted by clients.
-- Storage objects are retained; clients lose access via RLS when they leave the couple.

-- ---------------------------------------------------------------- helpers (internal, not callable by clients)

create function public._my_couple_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select cm.couple_id from public.couple_members cm
    join public.couples c on c.id = cm.couple_id
   where cm.user_id = (select auth.uid()) and cm.left_at is null and c.status = 'active'
$$;
revoke execute on function public._my_couple_id() from public, anon, authenticated;

-- Today's date in the couple's timezone (falls back to UTC on null/invalid tz).
create function public._couple_today(p_couple uuid) returns date
language plpgsql stable security definer set search_path = '' as $$
declare tz text; d date;
begin
  select timezone into tz from public.couples where id = p_couple;
  begin
    d := (now() at time zone coalesce(tz, 'UTC'))::date;
  exception when others then
    d := (now() at time zone 'UTC')::date;
  end;
  return d;
end $$;
revoke execute on function public._couple_today(uuid) from public, anon, authenticated;

-- Media path must live in this row's couple folder and exist in the named bucket.
create function public._validate_media_path() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p text := to_jsonb(new)->>'media_path';
begin
  if p is not null then
    if public.chat_media_couple(p) is distinct from new.couple_id
       or not exists (select 1 from storage.objects where bucket_id = tg_argv[0] and name = p) then
      raise exception 'VALIDATION_FAILED: media_path' using errcode = '23514';
    end if;
  end if;
  return new;
end $$;
revoke execute on function public._validate_media_path() from public, anon, authenticated;

-- ---------------------------------------------------------------- love notes

create table public.love_notes (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  author_id uuid not null default auth.uid() references auth.users (id),
  title text not null check (char_length(btrim(title)) between 1 and 120),
  body text not null check (char_length(btrim(body)) between 1 and 5000),
  unlock_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index love_notes_couple_idx on public.love_notes (couple_id, created_at desc);
create index love_notes_author_idx on public.love_notes (author_id);

create function public._love_note_guard() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.unlock_at is not null and (tg_op = 'INSERT' or new.unlock_at is distinct from old.unlock_at)
     and new.unlock_at < now() - interval '1 minute' then
    raise exception 'VALIDATION_FAILED: unlock_at' using errcode = '23514';
  end if;
  return new;
end $$;
revoke execute on function public._love_note_guard() from public, anon, authenticated;
create trigger love_notes_guard before insert or update on public.love_notes for each row execute function public._love_note_guard();
create trigger love_notes_touch before update on public.love_notes for each row execute function public.touch_updated_at();

alter table public.love_notes enable row level security;
-- Direct table access is author-only (the partner reads through list_love_notes(), which withholds locked bodies).
create policy love_notes_select_author on public.love_notes for select to authenticated
  using (author_id = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null);
create policy love_notes_insert_author on public.love_notes for insert to authenticated
  with check (author_id = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null);
-- Editable only while still locked in the future.
create policy love_notes_update_author on public.love_notes for update to authenticated
  using (author_id = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null
         and unlock_at is not null and unlock_at > now())
  with check (author_id = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null);

-- ---------------------------------------------------------------- time capsules

create table public.time_capsules (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  created_by uuid not null default auth.uid() references auth.users (id),
  title text not null check (char_length(btrim(title)) between 1 and 120),
  open_at timestamptz not null,
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (id, couple_id)
);
create index time_capsules_couple_idx on public.time_capsules (couple_id, open_at);
create index time_capsules_creator_idx on public.time_capsules (created_by);

create function public._capsule_guard() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.open_at < now() + interval '7 days' - interval '1 hour' then
    raise exception 'VALIDATION_FAILED: open_at' using errcode = '23514';
  end if;
  return new;
end $$;
revoke execute on function public._capsule_guard() from public, anon, authenticated;
create trigger time_capsules_guard before insert on public.time_capsules for each row execute function public._capsule_guard();

create table public.capsule_entries (
  id uuid primary key default gen_random_uuid(),
  capsule_id uuid not null,
  couple_id uuid not null references public.couples (id),
  author_id uuid not null default auth.uid() references auth.users (id),
  body text not null default '' check (char_length(body) <= 4000),
  media_path text,
  media_mime text check (media_mime in ('image/jpeg','image/png','image/webp')),
  media_size bigint check (media_size is null or media_size between 1 and 10485760),
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (capsule_id, couple_id) references public.time_capsules (id, couple_id),
  check (char_length(btrim(body)) > 0 or media_path is not null),
  check ((media_path is null) = (media_mime is null))
);
create index capsule_entries_capsule_idx on public.capsule_entries (capsule_id);
create index capsule_entries_couple_idx on public.capsule_entries (couple_id);
create index capsule_entries_author_idx on public.capsule_entries (author_id);
create unique index capsule_entries_media_path_key on public.capsule_entries (media_path) where media_path is not null;
create trigger capsule_entries_media before insert on public.capsule_entries
  for each row execute function public._validate_media_path('capsule-media');

alter table public.time_capsules enable row level security;
alter table public.capsule_entries enable row level security;

create policy time_capsules_select on public.time_capsules for select to authenticated
  using (public.is_active_member(couple_id) and deleted_at is null);
create policy time_capsules_insert on public.time_capsules for insert to authenticated
  with check (created_by = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null);

-- Author always sees own entries; the partner's entries appear only once the capsule is open.
create policy capsule_entries_select on public.capsule_entries for select to authenticated
  using (public.is_active_member(couple_id) and deleted_at is null and (
    author_id = (select auth.uid())
    or exists (select 1 from public.time_capsules c where c.id = capsule_id and c.open_at <= now())));
create policy capsule_entries_insert on public.capsule_entries for insert to authenticated
  with check (author_id = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null
    and exists (select 1 from public.time_capsules c where c.id = capsule_id and c.couple_id = capsule_entries.couple_id
                 and c.open_at > now() and c.deleted_at is null));

-- ---------------------------------------------------------------- mood + user settings

create table public.user_settings (
  user_id uuid primary key references auth.users (id),
  share_mood boolean not null default false,
  send_read_receipts boolean not null default false,
  show_online_presence boolean not null default false,
  updated_at timestamptz not null default now()
);
create trigger user_settings_touch before update on public.user_settings for each row execute function public.touch_updated_at();
alter table public.user_settings enable row level security;
create policy user_settings_own on public.user_settings for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create table public.mood_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id),
  couple_id uuid not null references public.couples (id),
  day date not null,
  mood text not null check (mood in ('great','good','okay','low','stressed')),
  note text not null default '' check (char_length(note) <= 140),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, day)
);
create index mood_entries_couple_idx on public.mood_entries (couple_id, day desc);
alter table public.mood_entries enable row level security;
-- Private to the owner. Partner access is only through get_partner_mood().
create policy mood_entries_select_own on public.mood_entries for select to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------- couple settings + daily questions

create table public.couple_settings (
  couple_id uuid primary key references public.couples (id),
  active_pack_id text not null default 'classics' check (active_pack_id ~ '^[a-z0-9-]{1,40}$'),
  updated_by uuid references auth.users (id),
  updated_at timestamptz not null default now()
);
alter table public.couple_settings enable row level security;
create policy couple_settings_select on public.couple_settings for select to authenticated
  using (public.is_active_member(couple_id));

-- The question text lives in the app's pack catalog; the server fixes pack + number so both partners see the same one.
create table public.daily_questions (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  day date not null,
  question_number integer not null check (question_number >= 1),
  pack_id text not null check (pack_id ~ '^[a-z0-9-]{1,40}$'),
  created_at timestamptz not null default now(),
  unique (couple_id, day),
  unique (couple_id, question_number),
  unique (id, couple_id)
);
alter table public.daily_questions enable row level security;
create policy daily_questions_select on public.daily_questions for select to authenticated
  using (public.is_active_member(couple_id));

create table public.daily_answers (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null,
  couple_id uuid not null references public.couples (id),
  user_id uuid not null references auth.users (id),
  answer text not null check (char_length(btrim(answer)) between 1 and 2000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (question_id, couple_id) references public.daily_questions (id, couple_id),
  unique (question_id, user_id)
);
create index daily_answers_couple_idx on public.daily_answers (couple_id);
create index daily_answers_user_idx on public.daily_answers (user_id);
alter table public.daily_answers enable row level security;
-- Own answers only; the partner's answer is returned by RPC once BOTH have answered.
create policy daily_answers_select_own on public.daily_answers for select to authenticated
  using (user_id = (select auth.uid()) and public.is_active_member(couple_id));

-- ---------------------------------------------------------------- memories

create table public.memories (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  created_by uuid not null default auth.uid() references auth.users (id),
  title text not null check (char_length(btrim(title)) between 1 and 120),
  note text not null default '' check (char_length(note) <= 4000),
  memory_date date not null default current_date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (id, couple_id)
);
create index memories_couple_idx on public.memories (couple_id, memory_date desc);
create index memories_creator_idx on public.memories (created_by);
create trigger memories_touch before update on public.memories for each row execute function public.touch_updated_at();

create table public.memory_media (
  id uuid primary key default gen_random_uuid(),
  memory_id uuid not null,
  couple_id uuid not null references public.couples (id),
  media_path text not null,
  media_mime text not null check (media_mime in ('image/jpeg','image/png','image/webp')),
  media_size bigint not null check (media_size between 1 and 10485760),
  width integer check (width > 0),
  height integer check (height > 0),
  position smallint not null default 0 check (position between 0 and 9),
  created_at timestamptz not null default now(),
  foreign key (memory_id, couple_id) references public.memories (id, couple_id),
  unique (memory_id, position),
  unique (media_path)
);
create index memory_media_couple_idx on public.memory_media (couple_id);
create trigger memory_media_path before insert on public.memory_media
  for each row execute function public._validate_media_path('memory-media');

alter table public.memories enable row level security;
alter table public.memory_media enable row level security;
-- Shared by both partners; only the creator edits (soft-delete via delete_memory()).
create policy memories_select on public.memories for select to authenticated
  using (public.is_active_member(couple_id) and deleted_at is null);
create policy memories_insert on public.memories for insert to authenticated
  with check (created_by = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null);
create policy memories_update on public.memories for update to authenticated
  using (created_by = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null)
  with check (created_by = (select auth.uid()) and public.is_active_member(couple_id) and deleted_at is null);
create policy memory_media_select on public.memory_media for select to authenticated
  using (public.is_active_member(couple_id)
    and exists (select 1 from public.memories m where m.id = memory_id and m.deleted_at is null));
create policy memory_media_insert on public.memory_media for insert to authenticated
  with check (public.is_active_member(couple_id)
    and exists (select 1 from public.memories m where m.id = memory_id and m.created_by = (select auth.uid()) and m.deleted_at is null));

-- ---------------------------------------------------------------- storage buckets

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('capsule-media', 'capsule-media', false, 10485760, array['image/jpeg','image/png','image/webp']),
  ('memory-media', 'memory-media', false, 10485760, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

create policy capsule_media_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'capsule-media' and public.is_active_member(public.chat_media_couple(name)));
-- Uploader can always read their own object; the partner only via a visible (i.e. opened) entry, by entries' RLS.
create policy capsule_media_select on storage.objects for select to authenticated
  using (bucket_id = 'capsule-media' and public.is_active_member(public.chat_media_couple(name))
    and (owner_id = (select auth.uid())::text
         or exists (select 1 from public.capsule_entries e where e.media_path = storage.objects.name)));
create policy capsule_media_delete_own on storage.objects for delete to authenticated
  using (bucket_id = 'capsule-media' and owner_id = (select auth.uid())::text
         and not exists (select 1 from public.capsule_entries e where e.media_path = storage.objects.name));

create policy memory_media_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'memory-media' and public.is_active_member(public.chat_media_couple(name)));
create policy memory_media_select on storage.objects for select to authenticated
  using (bucket_id = 'memory-media' and public.is_active_member(public.chat_media_couple(name)));
create policy memory_media_delete_own on storage.objects for delete to authenticated
  using (bucket_id = 'memory-media' and owner_id = (select auth.uid())::text
         and not exists (select 1 from public.memory_media mm where mm.media_path = storage.objects.name));

-- ---------------------------------------------------------------- table privileges

revoke all on public.love_notes, public.time_capsules, public.capsule_entries, public.user_settings,
  public.mood_entries, public.couple_settings, public.daily_questions, public.daily_answers,
  public.memories, public.memory_media from anon, authenticated;
grant select on public.love_notes to authenticated;
grant insert (couple_id, title, body, unlock_at) on public.love_notes to authenticated;
grant update (title, body, unlock_at) on public.love_notes to authenticated;
grant select on public.time_capsules, public.capsule_entries, public.mood_entries, public.couple_settings,
  public.daily_questions, public.daily_answers, public.memories, public.memory_media to authenticated;
grant insert (couple_id, title, open_at) on public.time_capsules to authenticated;
grant insert (capsule_id, couple_id, body, media_path, media_mime, media_size) on public.capsule_entries to authenticated;
grant select, insert (user_id, share_mood, send_read_receipts, show_online_presence),
  update (share_mood, send_read_receipts, show_online_presence) on public.user_settings to authenticated;
grant insert (couple_id, title, note, memory_date) on public.memories to authenticated;
grant update (title, note, memory_date) on public.memories to authenticated;
grant insert (memory_id, couple_id, media_path, media_mime, media_size, width, height, position) on public.memory_media to authenticated;

-- ---------------------------------------------------------------- RPCs

-- Love notes visible to the couple; body is null for the partner until unlock_at.
create function public.list_love_notes() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  return jsonb_build_object('ok', true, 'notes', coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', n.id, 'title', n.title, 'author_id', n.author_id, 'created_at', n.created_at,
      'unlock_at', n.unlock_at, 'is_mine', n.author_id = uid,
      'unlocked', (n.unlock_at is null or n.unlock_at <= now()),
      'body', case when n.author_id = uid or n.unlock_at is null or n.unlock_at <= now() then n.body end)
      order by n.created_at desc)
    from public.love_notes n where n.couple_id = v_couple and n.deleted_at is null), '[]'::jsonb));
end $$;

-- Author may delete only while the note is still locked in the future.
create function public.delete_love_note(p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); n public.love_notes;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if public._my_couple_id() is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  select * into n from public.love_notes where id = p_id and author_id = uid and couple_id = public._my_couple_id() and deleted_at is null;
  if not found then return jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); end if;
  if n.unlock_at is null or n.unlock_at <= now() then return jsonb_build_object('ok', false, 'code', 'LOCKED'); end if;
  update public.love_notes set deleted_at = now() where id = p_id;
  return jsonb_build_object('ok', true);
end $$;

-- Capsules with entry counts (always) and open state; entries themselves come from capsule_entries (RLS-gated).
create function public.list_time_capsules() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_couple uuid;
begin
  if (select auth.uid()) is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  return jsonb_build_object('ok', true, 'capsules', coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', c.id, 'title', c.title, 'open_at', c.open_at, 'created_at', c.created_at,
      'is_open', c.open_at <= now(),
      'entry_count', (select count(*) from public.capsule_entries e where e.capsule_id = c.id and e.deleted_at is null))
      order by c.created_at desc)
    from public.time_capsules c where c.couple_id = v_couple and c.deleted_at is null), '[]'::jsonb));
end $$;

-- Author may remove own entry before the capsule opens.
create function public.delete_capsule_entry(p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); e public.capsule_entries;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if public._my_couple_id() is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  select * into e from public.capsule_entries where id = p_id and author_id = uid and couple_id = public._my_couple_id() and deleted_at is null;
  if not found then return jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); end if;
  if exists (select 1 from public.time_capsules c where c.id = e.capsule_id and c.open_at <= now()) then
    return jsonb_build_object('ok', false, 'code', 'LOCKED');
  end if;
  update public.capsule_entries set deleted_at = now() where id = p_id;
  return jsonb_build_object('ok', true);
end $$;

create function public.delete_memory(p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if public._my_couple_id() is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  update public.memories set deleted_at = now()
   where id = p_id and created_by = uid and couple_id = public._my_couple_id() and deleted_at is null;
  if not found then return jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); end if;
  return jsonb_build_object('ok', true);
end $$;

-- Mood: one entry per user per day (day within +-1 of the couple's today to tolerate timezones).
create function public.check_in_mood(p_day date, p_mood text, p_note text default '') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid; v_note text := left(btrim(coalesce(p_note, '')), 140); v_today date; m public.mood_entries;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  v_today := public._couple_today(v_couple);
  if p_day is null or p_day not between v_today - 1 and v_today + 1
     or p_mood is null or p_mood not in ('great','good','okay','low','stressed') then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  insert into public.mood_entries (user_id, couple_id, day, mood, note)
  values (uid, v_couple, p_day, p_mood, v_note)
  on conflict (user_id, day) do update set mood = excluded.mood, note = excluded.note, couple_id = excluded.couple_id, updated_at = now()
  returning * into m;
  return jsonb_build_object('ok', true, 'id', m.id, 'day', m.day, 'mood', m.mood);
end $$;

-- Partner's mood only when BOTH partners enabled share_mood. Never returns the note.
create function public.get_partner_mood(p_day date default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid; v_partner uuid; v_day date; v_mood text;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  select user_id into v_partner from public.couple_members where couple_id = v_couple and left_at is null and user_id <> uid;
  v_day := coalesce(p_day, public._couple_today(v_couple));
  if v_partner is null
     or not coalesce((select share_mood from public.user_settings where user_id = uid), false)
     or not coalesce((select share_mood from public.user_settings where user_id = v_partner), false) then
    return jsonb_build_object('ok', true, 'visible', false, 'mood', null);
  end if;
  select mood into v_mood from public.mood_entries where user_id = v_partner and couple_id = v_couple and day = v_day;
  return jsonb_build_object('ok', true, 'visible', true, 'mood', v_mood, 'day', v_day);
end $$;

-- Derived, reciprocal view of the partner's privacy toggles (PD-13/14): nothing is shown unless BOTH opted in.
create function public.get_partner_privacy() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid; v_partner uuid; me public.user_settings; pt public.user_settings;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  select user_id into v_partner from public.couple_members where couple_id = v_couple and left_at is null and user_id <> uid;
  select * into me from public.user_settings where user_id = uid;
  select * into pt from public.user_settings where user_id = v_partner;
  return jsonb_build_object('ok', true,
    'partner_shows_presence', coalesce(pt.show_online_presence, false),
    'partner_sends_read_receipts', coalesce(pt.send_read_receipts, false),
    'partner_shares_mood', coalesce(pt.share_mood, false),
    'can_show_presence', coalesce(me.show_online_presence, false) and coalesce(pt.show_online_presence, false),
    'can_show_read_receipts', coalesce(me.send_read_receipts, false) and coalesce(pt.send_read_receipts, false),
    'can_show_mood', coalesce(me.share_mood, false) and coalesce(pt.share_mood, false));
end $$;

create function public.set_active_pack(p_pack_id text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  if p_pack_id is null or p_pack_id !~ '^[a-z0-9-]{1,40}$' then return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED'); end if;
  insert into public.couple_settings (couple_id, active_pack_id, updated_by) values (v_couple, p_pack_id, uid)
  on conflict (couple_id) do update set active_pack_id = excluded.active_pack_id, updated_by = uid, updated_at = now();
  return jsonb_build_object('ok', true, 'active_pack_id', p_pack_id);
end $$;

-- Shared state of one daily question for the caller; partner answer only when both answered.
create function public._daily_state(p_question public.daily_questions, p_uid uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare mine public.daily_answers; theirs public.daily_answers;
begin
  select * into mine from public.daily_answers where question_id = p_question.id and user_id = p_uid;
  select * into theirs from public.daily_answers where question_id = p_question.id and user_id <> p_uid;
  return jsonb_build_object(
    'question', jsonb_build_object('id', p_question.id, 'day', p_question.day,
                                   'question_number', p_question.question_number, 'pack_id', p_question.pack_id),
    'my_answer', case when mine.id is not null then jsonb_build_object('text', mine.answer, 'answered_at', mine.updated_at) end,
    'partner_answered', theirs.id is not null,
    'revealed', (mine.id is not null and theirs.id is not null),
    'partner_answer', case when mine.id is not null and theirs.id is not null
                           then jsonb_build_object('text', theirs.answer, 'answered_at', theirs.updated_at) end);
end $$;
revoke execute on function public._daily_state(public.daily_questions, uuid) from public, anon, authenticated;

-- Creates (idempotently) today's question for the couple, then returns its state.
create function public.get_daily_question() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid; v_day date; q public.daily_questions; v_pack text;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  v_day := public._couple_today(v_couple);
  select * into q from public.daily_questions where couple_id = v_couple and day = v_day;
  if not found then
    perform pg_advisory_xact_lock(hashtextextended(v_couple::text, 6));
    select * into q from public.daily_questions where couple_id = v_couple and day = v_day;
    if not found then
      insert into public.couple_settings (couple_id) values (v_couple) on conflict do nothing;
      select active_pack_id into v_pack from public.couple_settings where couple_id = v_couple;
      insert into public.daily_questions (couple_id, day, question_number, pack_id)
      values (v_couple, v_day, coalesce((select max(question_number) from public.daily_questions where couple_id = v_couple), 0) + 1, v_pack)
      returning * into q;
    end if;
  end if;
  return jsonb_build_object('ok', true) || public._daily_state(q, uid);
end $$;

-- Answer (or edit own answer until the partner has answered too).
create function public.submit_daily_answer(p_question_id uuid, p_answer text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid; q public.daily_questions; v_ans text := btrim(coalesce(p_answer, ''));
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  if p_question_id is null or char_length(v_ans) not between 1 and 2000 then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  select * into q from public.daily_questions where id = p_question_id and couple_id = v_couple;
  if not found then return jsonb_build_object('ok', false, 'code', 'NOT_FOUND'); end if;
  if exists (select 1 from public.daily_answers where question_id = q.id and user_id = uid)
     and exists (select 1 from public.daily_answers where question_id = q.id and user_id <> uid) then
    return jsonb_build_object('ok', false, 'code', 'LOCKED');
  end if;
  insert into public.daily_answers (question_id, couple_id, user_id, answer) values (q.id, v_couple, uid, v_ans)
  on conflict (question_id, user_id) do update set answer = excluded.answer, updated_at = now();
  return jsonb_build_object('ok', true) || public._daily_state(q, uid);
end $$;

-- Past questions where BOTH have answered (nothing unrevealed is ever listed with answers).
create function public.list_daily_history(p_limit integer default 30) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  v_couple := public._my_couple_id();
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  return jsonb_build_object('ok', true, 'items', coalesce((
    select jsonb_agg(public._daily_state(q, uid) order by q.day desc)
    from (select * from public.daily_questions dq
           where dq.couple_id = v_couple
             and (select count(*) from public.daily_answers a where a.question_id = dq.id) = 2
           order by dq.day desc limit least(greatest(coalesce(p_limit, 30), 1), 100)) q), '[]'::jsonb));
end $$;

revoke execute on function
  public.list_love_notes(), public.delete_love_note(uuid), public.list_time_capsules(), public.delete_capsule_entry(uuid),
  public.delete_memory(uuid), public.check_in_mood(date, text, text), public.get_partner_mood(date),
  public.get_partner_privacy(), public.set_active_pack(text), public.get_daily_question(),
  public.submit_daily_answer(uuid, text), public.list_daily_history(integer) from public, anon;
grant execute on function
  public.list_love_notes(), public.delete_love_note(uuid), public.list_time_capsules(), public.delete_capsule_entry(uuid),
  public.delete_memory(uuid), public.check_in_mood(date, text, text), public.get_partner_mood(date),
  public.get_partner_privacy(), public.set_active_pack(text), public.get_daily_question(),
  public.submit_daily_answer(uuid, text), public.list_daily_history(integer) to authenticated;

-- Realtime: shared memories (RLS applies). Hidden-until-reveal tables are intentionally not published.
alter publication supabase_realtime add table public.memories, public.memory_media;
