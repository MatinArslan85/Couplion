-- 0008_games_entitlement_receipts: turn-based games, premium entitlement, read receipts,
-- push tokens/prefs, account deletion requests.
-- Open decisions respected: PD-17 (retention/deletion) is NOT implemented; requests are only recorded.
-- PD-13 read receipts: receipts are stored; honouring user_settings.send_read_receipts
-- (migration 0006, created separately) is a TODO, currently decided by the client.
-- Presence (online/typing) is NOT stored in the DB: use Supabase Realtime Presence on the client.

-- ================================================================ games
create table public.game_sessions (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  game_type text not null check (game_type in ('tic_tac_toe', 'short_nardy', 'long_nardy')),
  status text not null default 'waiting' check (status in ('waiting', 'active', 'finished', 'abandoned')),
  player1_id uuid not null references auth.users (id),
  player2_id uuid not null references auth.users (id),
  state jsonb not null default '{}'::jsonb check (pg_column_size(state) <= 32768),
  last_move jsonb check (last_move is null or pg_column_size(last_move) <= 8192),
  turn_user_id uuid references auth.users (id),
  version integer not null default 0,
  winner_id uuid references auth.users (id),
  resigned_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  finished_at timestamptz,
  check (player1_id <> player2_id),
  check (turn_user_id is null or turn_user_id in (player1_id, player2_id)),
  check (winner_id is null or winner_id in (player1_id, player2_id))
);
create index game_sessions_couple_idx on public.game_sessions (couple_id, created_at desc);
create index game_sessions_p1_idx on public.game_sessions (player1_id);
create index game_sessions_p2_idx on public.game_sessions (player2_id);
create index game_sessions_turn_idx on public.game_sessions (turn_user_id);
create index game_sessions_winner_idx on public.game_sessions (winner_id);
create index game_sessions_resigned_idx on public.game_sessions (resigned_by);
-- at most one unfinished game per type per couple
create unique index game_sessions_one_open_per_type on public.game_sessions (couple_id, game_type)
  where status in ('waiting', 'active');

create trigger game_sessions_touch before update on public.game_sessions
  for each row execute function public.touch_updated_at();

alter table public.game_sessions enable row level security;
create policy game_sessions_select_member on public.game_sessions for select to authenticated
  using (public.is_active_member(couple_id));
revoke all on public.game_sessions from anon, authenticated;
grant select on public.game_sessions to authenticated;

-- Known limit: nardy/tic-tac-toe move LEGALITY is validated by the client only
-- (rules are not re-run in SQL). The server enforces membership, turn, version
-- (optimistic concurrency), game status and size limits.

create function public.create_game(p_game_type text, p_initial_state jsonb default '{}'::jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  v_couple uuid; v_partner uuid; g public.game_sessions;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if p_game_type not in ('tic_tac_toe', 'short_nardy', 'long_nardy')
     or p_initial_state is null or jsonb_typeof(p_initial_state) <> 'object'
     or pg_column_size(p_initial_state) > 32768 then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  select cm.couple_id into v_couple from public.couple_members cm
    join public.couples c on c.id = cm.couple_id
   where cm.user_id = uid and cm.left_at is null and c.status = 'active';
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  select user_id into v_partner from public.couple_members
   where couple_id = v_couple and left_at is null and user_id <> uid;
  if v_partner is null then return jsonb_build_object('ok', false, 'code', 'NO_PARTNER'); end if;
  begin
    insert into public.game_sessions (couple_id, game_type, player1_id, player2_id, state, turn_user_id)
    values (v_couple, p_game_type, uid, v_partner, p_initial_state, uid) returning * into g;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'code', 'GAME_ALREADY_OPEN');
  end;
  return jsonb_build_object('ok', true, 'id', g.id, 'status', g.status, 'version', g.version);
end $$;

-- The invited partner (player2) accepts; waiting -> active.
create function public.join_game(p_game_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); g public.game_sessions;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select * into g from public.game_sessions where id = p_game_id for update;
  if not found or not public.is_active_member(g.couple_id) or uid <> g.player2_id then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if g.status <> 'waiting' then return jsonb_build_object('ok', false, 'code', 'GAME_NOT_JOINABLE'); end if;
  update public.game_sessions set status = 'active', version = version + 1 where id = g.id
    returning * into g;
  return jsonb_build_object('ok', true, 'status', g.status, 'version', g.version);
end $$;

-- p_finished/p_winner: client-computed outcome (winner null + finished = draw).
-- p_keep_turn: caller moves again (e.g. nardy double / no-op turn); else turn passes to the other player.
create function public.submit_move(p_game_id uuid, p_expected_version integer, p_move jsonb, p_new_state jsonb,
  p_finished boolean default false, p_winner uuid default null, p_keep_turn boolean default false) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid()); g public.game_sessions; v_next uuid;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if p_move is null or p_new_state is null or jsonb_typeof(p_new_state) <> 'object'
     or pg_column_size(p_new_state) > 32768 or pg_column_size(p_move) > 8192 then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  select * into g from public.game_sessions where id = p_game_id for update;
  if not found or not public.is_active_member(g.couple_id) or uid not in (g.player1_id, g.player2_id) then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if g.status <> 'active' then return jsonb_build_object('ok', false, 'code', 'GAME_NOT_ACTIVE'); end if;
  if g.turn_user_id is distinct from uid then return jsonb_build_object('ok', false, 'code', 'NOT_YOUR_TURN'); end if;
  if g.version <> p_expected_version then
    return jsonb_build_object('ok', false, 'code', 'VERSION_CONFLICT', 'version', g.version);
  end if;
  if p_winner is not null and (not p_finished or p_winner not in (g.player1_id, g.player2_id)) then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  v_next := case when p_keep_turn then uid
                 when uid = g.player1_id then g.player2_id else g.player1_id end;
  update public.game_sessions set
    state = p_new_state, last_move = p_move, version = version + 1,
    status = case when p_finished then 'finished' else 'active' end,
    winner_id = case when p_finished then p_winner end,
    turn_user_id = case when p_finished then null else v_next end,
    finished_at = case when p_finished then now() end
  where id = g.id returning * into g;
  return jsonb_build_object('ok', true, 'version', g.version, 'status', g.status, 'turn_user_id', g.turn_user_id);
end $$;

-- Resign (active) or cancel (waiting): the other player wins / game abandoned.
create function public.resign_game(p_game_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); g public.game_sessions;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select * into g from public.game_sessions where id = p_game_id for update;
  if not found or not public.is_active_member(g.couple_id) or uid not in (g.player1_id, g.player2_id) then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if g.status not in ('waiting', 'active') then return jsonb_build_object('ok', false, 'code', 'GAME_NOT_ACTIVE'); end if;
  update public.game_sessions set
    status = case when g.status = 'waiting' then 'abandoned' else 'finished' end,
    resigned_by = uid,
    winner_id = case when g.status = 'active' then (case when uid = g.player1_id then g.player2_id else g.player1_id end) end,
    turn_user_id = null, finished_at = now(), version = version + 1
  where id = g.id returning * into g;
  return jsonb_build_object('ok', true, 'status', g.status, 'winner_id', g.winner_id, 'version', g.version);
end $$;

revoke execute on function public.create_game(text, jsonb), public.join_game(uuid),
  public.submit_move(uuid, integer, jsonb, jsonb, boolean, uuid, boolean), public.resign_game(uuid) from public, anon;
grant execute on function public.create_game(text, jsonb), public.join_game(uuid),
  public.submit_move(uuid, integer, jsonb, jsonb, boolean, uuid, boolean), public.resign_game(uuid) to authenticated;

alter publication supabase_realtime add table public.game_sessions;

-- ================================================================ entitlements
-- Written only by an Edge Function (service role) after receipt validation. No client write policy.
create table public.couple_entitlements (
  couple_id uuid primary key references public.couples (id),
  plan text not null default 'free' check (plan in ('free', 'premium')),
  purchased_by uuid references auth.users (id),
  expires_at timestamptz,
  source text check (source in ('app_store', 'promo', 'manual')),
  original_transaction_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index couple_entitlements_purchased_by_idx on public.couple_entitlements (purchased_by);
create unique index couple_entitlements_txn_key on public.couple_entitlements (original_transaction_id)
  where original_transaction_id is not null;
create trigger couple_entitlements_touch before update on public.couple_entitlements
  for each row execute function public.touch_updated_at();

alter table public.couple_entitlements enable row level security;
create policy couple_entitlements_select_member on public.couple_entitlements for select to authenticated
  using (public.is_active_member(couple_id));
revoke all on public.couple_entitlements from anon, authenticated;
grant select on public.couple_entitlements to authenticated;

-- Callable by members (own couple) and service role (auth.uid() null); others get false.
create function public.couple_is_premium(p_couple uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select e.plan = 'premium' and (e.expires_at is null or e.expires_at > now())
      from public.couple_entitlements e
     where e.couple_id = p_couple
       and ((select auth.uid()) is null or public.is_active_member(p_couple))
  ), false)
$$;
revoke execute on function public.couple_is_premium(uuid) from public, anon;
grant execute on function public.couple_is_premium(uuid) to authenticated, service_role;

-- ================================================================ read receipts
create table public.message_receipts (
  message_id uuid not null references public.messages (id) on delete cascade,
  user_id uuid not null references auth.users (id),
  couple_id uuid not null references public.couples (id),
  read_at timestamptz not null default now(),
  primary key (message_id, user_id)
);
create index message_receipts_couple_idx on public.message_receipts (couple_id);
create index message_receipts_user_idx on public.message_receipts (user_id);

alter table public.message_receipts enable row level security;
create policy message_receipts_select_member on public.message_receipts for select to authenticated
  using (public.is_active_member(couple_id));
revoke all on public.message_receipts from anon, authenticated;
grant select on public.message_receipts to authenticated;

-- TODO(PD-13): once user_settings (0006) exists, skip writing when the caller has
-- send_read_receipts = false. Until then the client decides whether to call this.
create function public.mark_read(p_up_to_message_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid()); m public.messages; n integer;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if p_up_to_message_id is null then return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED'); end if;
  select * into m from public.messages where id = p_up_to_message_id;
  if not found or not public.is_active_member(m.couple_id) then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  insert into public.message_receipts (message_id, user_id, couple_id)
  select x.id, uid, x.couple_id from public.messages x
   where x.couple_id = m.couple_id and x.sender_id <> uid and x.deleted_at is null
     and x.created_at <= m.created_at
  on conflict do nothing;
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'marked', n);
end $$;
revoke execute on function public.mark_read(uuid) from public, anon;
grant execute on function public.mark_read(uuid) to authenticated;

-- ================================================================ push
create table public.device_tokens (
  user_id uuid not null references auth.users (id) on delete cascade,
  apns_token text not null check (char_length(apns_token) between 16 and 512),
  environment text not null check (environment in ('sandbox', 'production')),
  created_at timestamptz not null default now(),
  primary key (user_id, apns_token)
);
alter table public.device_tokens enable row level security;
create policy device_tokens_own on public.device_tokens for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
revoke all on public.device_tokens from anon, authenticated;
grant select, insert, delete on public.device_tokens to authenticated;

create table public.notification_prefs (
  user_id uuid primary key references auth.users (id) on delete cascade,
  messages_enabled boolean not null default true,
  daily_question_enabled boolean not null default true,
  dates_enabled boolean not null default true,
  games_enabled boolean not null default true,
  quiet_hours_start time,
  quiet_hours_end time,
  updated_at timestamptz not null default now(),
  check ((quiet_hours_start is null) = (quiet_hours_end is null))
);
create trigger notification_prefs_touch before update on public.notification_prefs
  for each row execute function public.touch_updated_at();
alter table public.notification_prefs enable row level security;
create policy notification_prefs_own on public.notification_prefs for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
revoke all on public.notification_prefs from anon, authenticated;
grant select, insert, update on public.notification_prefs to authenticated;

-- ================================================================ account deletion requests
-- Only records the request. Processing/retention is undecided (PD-17); nothing is deleted here.
create table public.account_deletion_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id),
  requested_at timestamptz not null default now(),
  status text not null default 'requested' check (status in ('requested', 'cancelled', 'completed'))
);
create index account_deletion_requests_user_idx on public.account_deletion_requests (user_id);
create unique index account_deletion_one_open on public.account_deletion_requests (user_id) where status = 'requested';
alter table public.account_deletion_requests enable row level security;
create policy account_deletion_select_own on public.account_deletion_requests for select to authenticated
  using (user_id = (select auth.uid()));
create policy account_deletion_insert_own on public.account_deletion_requests for insert to authenticated
  with check (user_id = (select auth.uid()) and status = 'requested');
revoke all on public.account_deletion_requests from anon, authenticated;
grant select, insert (user_id) on public.account_deletion_requests to authenticated;
