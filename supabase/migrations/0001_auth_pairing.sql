-- 0001_auth_pairing: profiles, couples, membership, invitations, RLS and pairing RPCs.
-- Product invariants: a couple has at most two active members; invitations are
-- expiring, single-use and server-validated; raw tokens are never stored.
-- Open decisions (not decided here): PD-07 unpair data policy, PD-08 re-pairing
-- cooldown, PD-17 account deletion. Shared rows are retained on unpair.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------- tables

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 60),
  username text check (username ~ '^[a-z0-9_.]{3,20}$'),
  avatar_path text,
  timezone text not null default 'UTC',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index profiles_username_key on public.profiles (lower(username)) where username is not null;

-- Owner-only data that is never shared with the partner (PD-12: optional DOB).
create table public.profile_private (
  id uuid primary key references public.profiles (id) on delete cascade,
  date_of_birth date,
  age_confirmed_at timestamptz,
  updated_at timestamptz not null default now()
);

create table public.couples (
  id uuid primary key default gen_random_uuid(),
  status text not null default 'pending' check (status in ('pending', 'active', 'ended')),
  relationship_start_date date,
  timezone text,
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- user_id deliberately has no ON DELETE CASCADE: deleting an account must never
-- silently destroy shared data (PD-17 is OPEN).
create table public.couple_members (
  couple_id uuid not null references public.couples (id),
  user_id uuid not null references auth.users (id),
  role text not null default 'member' check (role in ('creator', 'member')),
  joined_at timestamptz not null default now(),
  left_at timestamptz,
  primary key (couple_id, user_id)
);
-- One active membership per user.
create unique index couple_members_one_active_per_user on public.couple_members (user_id) where left_at is null;
create index couple_members_user_idx on public.couple_members (user_id);

create table public.invitations (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  created_by uuid not null references auth.users (id),
  token_hash text not null unique,
  expires_at timestamptz not null,
  consumed_at timestamptz,
  consumed_by uuid references auth.users (id),
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);
create index invitations_couple_idx on public.invitations (couple_id);
create index invitations_creator_idx on public.invitations (created_by, created_at desc);

-- Failed/previewed token attempts, for rate limiting. No policies: server only.
create table public.invite_attempts (
  id bigint generated always as identity primary key,
  user_id uuid not null,
  created_at timestamptz not null default now()
);
create index invite_attempts_user_idx on public.invite_attempts (user_id, created_at desc);

create function public.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end $$;

create trigger profiles_touch before update on public.profiles for each row execute function public.touch_updated_at();
create trigger profile_private_touch before update on public.profile_private for each row execute function public.touch_updated_at();
create trigger couples_touch before update on public.couples for each row execute function public.touch_updated_at();

-- Hard guarantee: never more than two active members, even under races.
create function public.enforce_max_two_members() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.left_at is null then
    perform 1 from public.couples where id = new.couple_id for update;
    if (select count(*) from public.couple_members
         where couple_id = new.couple_id and left_at is null and user_id <> new.user_id) >= 2 then
      raise exception 'COUPLE_FULL';
    end if;
  end if;
  return new;
end $$;
create trigger couple_members_max_two before insert or update of left_at on public.couple_members
  for each row execute function public.enforce_max_two_members();

-- ---------------------------------------------------------------- helpers

create function public.is_active_member(p_couple uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.couple_members m
    where m.couple_id = p_couple and m.user_id = (select auth.uid()) and m.left_at is null
  )
$$;

-- ---------------------------------------------------------------- RLS

alter table public.profiles enable row level security;
alter table public.profile_private enable row level security;
alter table public.couples enable row level security;
alter table public.couple_members enable row level security;
alter table public.invitations enable row level security;
alter table public.invite_attempts enable row level security;

create policy profiles_select_own on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy profiles_insert_own on public.profiles for insert to authenticated with check (id = (select auth.uid()));
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy profile_private_own on public.profile_private for all to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy couples_select_member on public.couples for select to authenticated using (public.is_active_member(id));
create policy couples_update_member on public.couples for update to authenticated
  using (public.is_active_member(id) and status = 'active') with check (public.is_active_member(id) and status = 'active');

create policy couple_members_select on public.couple_members for select to authenticated
  using (user_id = (select auth.uid()) or public.is_active_member(couple_id));

create policy invitations_select_creator on public.invitations for select to authenticated
  using (created_by = (select auth.uid()));

-- Table privileges: nothing for anon; clients can never write couples/members/invitations directly.
revoke all on all tables in schema public from anon;
revoke all on all tables in schema public from authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update on public.profile_private to authenticated;
grant select (id, status, relationship_start_date, timezone, created_at) on public.couples to authenticated;
grant update (relationship_start_date, timezone) on public.couples to authenticated;
grant select on public.couple_members to authenticated;
grant select (id, couple_id, created_by, expires_at, consumed_at, revoked_at, created_at) on public.invitations to authenticated;

-- ---------------------------------------------------------------- pairing RPCs
-- All return jsonb {ok, code?, ...}; failures are returned (not raised) so that
-- rate-limit bookkeeping persists. Stable codes follow API_AND_REALTIME_CONTRACTS.md.

create function public.create_invitation() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  v_couple uuid;
  v_token text;
  v_id uuid;
  v_exp timestamptz := now() + interval '48 hours';
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if not exists (select 1 from public.profiles where id = uid) then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  if exists (select 1 from public.couple_members m join public.couples c on c.id = m.couple_id
             where m.user_id = uid and m.left_at is null and c.status = 'active') then
    return jsonb_build_object('ok', false, 'code', 'USER_ALREADY_PAIRED');
  end if;
  if (select count(*) from public.invitations where created_by = uid and created_at > now() - interval '1 hour') >= 5 then
    return jsonb_build_object('ok', false, 'code', 'RATE_LIMITED');
  end if;

  select c.id into v_couple from public.couples c
    join public.couple_members m on m.couple_id = c.id
   where m.user_id = uid and m.left_at is null and c.status = 'pending' limit 1;
  if v_couple is null then
    insert into public.couples (status, created_by) values ('pending', uid) returning id into v_couple;
    insert into public.couple_members (couple_id, user_id, role) values (v_couple, uid, 'creator');
  end if;

  update public.invitations set revoked_at = now()
   where couple_id = v_couple and consumed_at is null and revoked_at is null;

  v_token := encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.invitations (couple_id, created_by, token_hash, expires_at)
  values (v_couple, uid, encode(extensions.digest(v_token, 'sha256'), 'hex'), v_exp)
  returning id into v_id;

  return jsonb_build_object('ok', true, 'invitation_id', v_id, 'token', v_token, 'expires_at', v_exp);
end $$;

create function public.revoke_invitation(p_invitation_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); inv public.invitations;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select * into inv from public.invitations where id = p_invitation_id and created_by = uid for update;
  if not found then return jsonb_build_object('ok', false, 'code', 'INVITE_INVALID'); end if;
  if inv.consumed_at is not null then return jsonb_build_object('ok', false, 'code', 'INVITE_ALREADY_USED'); end if;
  update public.invitations set revoked_at = coalesce(revoked_at, now()) where id = inv.id;
  return jsonb_build_object('ok', true);
end $$;

-- Shared token check for preview/accept. Returns an error code or null.
create function public._invite_check(p_inv public.invitations, p_uid uuid) returns text
language plpgsql stable set search_path = '' as $$
begin
  if p_inv.id is null or p_inv.created_by = p_uid then return 'INVITE_INVALID'; end if;
  if p_inv.revoked_at is not null then return 'INVITE_REVOKED'; end if;
  if p_inv.consumed_at is not null then return 'INVITE_ALREADY_USED'; end if;
  if p_inv.expires_at <= now() then return 'INVITE_EXPIRED'; end if;
  return null;
end $$;

create function public.preview_invitation(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); inv public.invitations; v_code text; v_name text; v_avatar text;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if (select count(*) from public.invite_attempts where user_id = uid and created_at > now() - interval '1 hour') >= 10 then
    return jsonb_build_object('ok', false, 'code', 'RATE_LIMITED');
  end if;
  select * into inv from public.invitations where token_hash = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex');
  v_code := public._invite_check(inv, uid);
  if v_code is not null then
    insert into public.invite_attempts (user_id) values (uid);
    return jsonb_build_object('ok', false, 'code', v_code);
  end if;
  select display_name, avatar_path into v_name, v_avatar from public.profiles where id = inv.created_by;
  return jsonb_build_object('ok', true, 'inviter_display_name', v_name, 'inviter_avatar_path', v_avatar, 'expires_at', inv.expires_at);
end $$;

create function public.accept_invitation(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  inv public.invitations;
  v_code text;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if not exists (select 1 from public.profiles where id = uid) then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  if (select count(*) from public.invite_attempts where user_id = uid and created_at > now() - interval '1 hour') >= 10 then
    return jsonb_build_object('ok', false, 'code', 'RATE_LIMITED');
  end if;

  select * into inv from public.invitations
   where token_hash = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex') for update;

  -- Idempotent retry: this user already consumed this invitation.
  if inv.id is not null and inv.consumed_by = uid and exists (
       select 1 from public.couple_members where couple_id = inv.couple_id and user_id = uid and left_at is null) then
    return jsonb_build_object('ok', true, 'couple_id', inv.couple_id);
  end if;

  v_code := public._invite_check(inv, uid);
  if v_code is not null then
    insert into public.invite_attempts (user_id) values (uid);
    return jsonb_build_object('ok', false, 'code', v_code);
  end if;

  if exists (select 1 from public.couple_members m join public.couples c on c.id = m.couple_id
             where m.user_id = uid and m.left_at is null and c.status = 'active') then
    return jsonb_build_object('ok', false, 'code', 'USER_ALREADY_PAIRED');
  end if;

  perform 1 from public.couples where id = inv.couple_id for update;
  if not exists (select 1 from public.couples where id = inv.couple_id and status = 'pending')
     or not exists (select 1 from public.couple_members where couple_id = inv.couple_id and user_id = inv.created_by and left_at is null) then
    return jsonb_build_object('ok', false, 'code', 'INVITE_INVALID');
  end if;
  if (select count(*) from public.couple_members where couple_id = inv.couple_id and left_at is null) >= 2 then
    return jsonb_build_object('ok', false, 'code', 'COUPLE_FULL');
  end if;

  -- The invitee's own solo pending space (if any) is closed first.
  update public.invitations set revoked_at = now()
   where created_by = uid and consumed_at is null and revoked_at is null;
  update public.couple_members set left_at = now()
   where user_id = uid and left_at is null;
  update public.couples set status = 'ended'
   where status = 'pending' and id <> inv.couple_id
     and id in (select couple_id from public.couple_members where user_id = uid);

  insert into public.couple_members (couple_id, user_id, role) values (inv.couple_id, uid, 'member');
  update public.couples set status = 'active' where id = inv.couple_id;
  update public.invitations set consumed_at = now(), consumed_by = uid where id = inv.id;

  return jsonb_build_object('ok', true, 'couple_id', inv.couple_id);
end $$;

-- Ends the Couple Space for both members. Shared rows are retained (PD-07 OPEN).
create function public.leave_couple() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select couple_id into v_couple from public.couple_members where user_id = uid and left_at is null;
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;
  update public.couple_members set left_at = now() where couple_id = v_couple and left_at is null;
  update public.invitations set revoked_at = now() where couple_id = v_couple and consumed_at is null and revoked_at is null;
  update public.couples set status = 'ended' where id = v_couple;
  return jsonb_build_object('ok', true);
end $$;

-- One-call pairing state for the client. Exposes only the partner's shareable fields.
create function public.my_pairing_state() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); c public.couples; p public.profiles; inv public.invitations;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select cp.* into c from public.couples cp join public.couple_members m on m.couple_id = cp.id
   where m.user_id = uid and m.left_at is null and cp.status in ('pending', 'active') limit 1;
  if c.id is null then return jsonb_build_object('ok', true, 'status', 'none'); end if;
  if c.status = 'active' then
    select pr.* into p from public.profiles pr join public.couple_members m on m.user_id = pr.id
     where m.couple_id = c.id and m.user_id <> uid and m.left_at is null;
    return jsonb_build_object('ok', true, 'status', 'active', 'couple_id', c.id,
      'relationship_start_date', c.relationship_start_date,
      'partner', jsonb_build_object('id', p.id, 'display_name', p.display_name, 'avatar_path', p.avatar_path, 'timezone', p.timezone));
  end if;
  select i.* into inv from public.invitations i
   where i.couple_id = c.id and i.created_by = uid and i.consumed_at is null and i.revoked_at is null and i.expires_at > now()
   order by i.created_at desc limit 1;
  return jsonb_build_object('ok', true, 'status', 'pending', 'couple_id', c.id,
    'invitation_id', inv.id, 'invitation_expires_at', inv.expires_at);
end $$;

revoke execute on all functions in schema public from public, anon;
grant execute on function public.create_invitation(), public.revoke_invitation(uuid),
  public.preview_invitation(text), public.accept_invitation(text), public.leave_couple(),
  public.my_pairing_state(), public.is_active_member(uuid) to authenticated;
