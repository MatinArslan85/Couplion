-- 0013 push notification triggers (APNs via Edge Function `send-push`).
-- Privacy: only {kind, recipient_id} is sent to the function. No message text, names or answers ever leave the DB here.
-- Triggers never block or fail the originating write (all errors swallowed) and no-op if vault secret 'push_shared_secret' is missing.
-- Owner setup (once): select vault.create_secret('<same value as PUSH_SHARED_SECRET>', 'push_shared_secret');
-- Optional override of the function URL: select vault.create_secret('https://.../functions/v1/send-push', 'push_function_url');

create extension if not exists pg_net;

-- ---------------------------------------------------------------- throttle (service role only)
create table if not exists public.push_throttle (
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('message', 'daily_answer', 'game_turn')),
  last_sent_at timestamptz not null default now(),
  primary key (user_id, kind)
);
alter table public.push_throttle enable row level security;
revoke all on public.push_throttle from anon, authenticated;

-- Atomically claims a send slot: true if >= p_seconds since the last push of this kind to this user.
create or replace function public.claim_push_slot(p_user uuid, p_kind text, p_seconds integer default 30)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
declare v_claimed boolean;
begin
  insert into public.push_throttle (user_id, kind, last_sent_at) values (p_user, p_kind, now())
  on conflict (user_id, kind) do update set last_sent_at = now()
    where public.push_throttle.last_sent_at <= now() - make_interval(secs => p_seconds)
  returning true into v_claimed;
  return coalesce(v_claimed, false);
end $$;
revoke all on function public.claim_push_slot(uuid, text, integer) from public, anon, authenticated;
grant execute on function public.claim_push_slot(uuid, text, integer) to service_role;

-- ---------------------------------------------------------------- enqueue helper
create or replace function public.push_notify(p_kind text, p_recipient uuid)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
declare v_secret text; v_url text;
begin
  if p_recipient is null or p_kind not in ('message', 'daily_answer', 'game_turn') then return false; end if;
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'push_shared_secret' limit 1;
  if v_secret is null or v_secret = '' then return false; end if;
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'push_function_url' limit 1;
  v_url := coalesce(nullif(v_url, ''), 'https://mzfzlulzutxwzlhgohbq.supabase.co/functions/v1/send-push');
  perform net.http_post(
    url := v_url,
    body := jsonb_build_object('kind', p_kind, 'recipient_id', p_recipient),
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', v_secret),
    timeout_milliseconds := 5000);
  return true;
exception when others then
  return false;
end $$;
revoke all on function public.push_notify(text, uuid) from public, anon, authenticated;

create or replace function public.push_partner_of(p_couple uuid, p_user uuid)
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select cm.user_id from public.couple_members cm
   where cm.couple_id = p_couple and cm.left_at is null and cm.user_id <> p_user limit 1;
$$;
revoke all on function public.push_partner_of(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- trigger functions
create or replace function public.trg_push_message() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  begin
    if new.deleted_at is null then
      perform public.push_notify('message', public.push_partner_of(new.couple_id, new.sender_id));
    end if;
  exception when others then null;
  end;
  return null;
end $$;

create or replace function public.trg_push_daily_answer() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  begin
    perform public.push_notify('daily_answer', public.push_partner_of(new.couple_id, new.user_id));
  exception when others then null;
  end;
  return null;
end $$;

create or replace function public.trg_push_game_turn() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  begin
    if new.status = 'active' and new.turn_user_id is not null
       and new.turn_user_id is distinct from old.turn_user_id then
      perform public.push_notify('game_turn', new.turn_user_id);
    end if;
  exception when others then null;
  end;
  return null;
end $$;
revoke all on function public.trg_push_message(), public.trg_push_daily_answer(), public.trg_push_game_turn() from public, anon, authenticated;

drop trigger if exists push_on_message on public.messages;
create trigger push_on_message after insert on public.messages
  for each row execute function public.trg_push_message();
drop trigger if exists push_on_daily_answer on public.daily_answers;
create trigger push_on_daily_answer after insert on public.daily_answers
  for each row execute function public.trg_push_daily_answer();
drop trigger if exists push_on_game_turn on public.game_sessions;
create trigger push_on_game_turn after update of turn_user_id on public.game_sessions
  for each row execute function public.trg_push_game_turn();
