-- 0003_chat: couple-scoped text chat. Not end-to-end encrypted (rule 9): messages are
-- readable by the service operator; do not market it as E2EE.
-- Read receipts / presence (PD-13/14) are NOT stored server-side yet.

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  sender_id uuid not null references auth.users (id),
  body text not null check (char_length(body) between 1 and 4000),
  client_message_id uuid not null,
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  deleted_at timestamptz,
  unique (sender_id, client_message_id)
);
create index messages_couple_created_idx on public.messages (couple_id, created_at desc);

alter table public.messages enable row level security;
create policy messages_select_member on public.messages for select to authenticated
  using (public.is_active_member(couple_id) and deleted_at is null);

revoke all on public.messages from anon, authenticated;
grant select on public.messages to authenticated;

-- Sender and couple are derived from the session; the idempotency key makes retries safe.
create function public.send_message(p_client_message_id uuid, p_body text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  v_couple uuid;
  v_body text := btrim(coalesce(p_body, ''));
  m public.messages;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if p_client_message_id is null or char_length(v_body) not between 1 and 4000 then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  select cm.couple_id into v_couple from public.couple_members cm
    join public.couples c on c.id = cm.couple_id
   where cm.user_id = uid and cm.left_at is null and c.status = 'active';
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;

  select * into m from public.messages where sender_id = uid and client_message_id = p_client_message_id;
  if found then
    return jsonb_build_object('ok', true, 'id', m.id, 'created_at', m.created_at, 'duplicate', true);
  end if;

  if (select count(*) from public.messages where sender_id = uid and created_at > now() - interval '1 minute') >= 30 then
    return jsonb_build_object('ok', false, 'code', 'RATE_LIMITED');
  end if;

  insert into public.messages (couple_id, sender_id, body, client_message_id)
  values (v_couple, uid, v_body, p_client_message_id)
  on conflict (sender_id, client_message_id) do nothing
  returning * into m;
  if m.id is null then
    select * into m from public.messages where sender_id = uid and client_message_id = p_client_message_id;
  end if;
  return jsonb_build_object('ok', true, 'id', m.id, 'created_at', m.created_at);
end $$;

revoke execute on function public.send_message(uuid, text) from public, anon;
grant execute on function public.send_message(uuid, text) to authenticated;

-- Realtime: postgres_changes honours the table's RLS (members only).
alter publication supabase_realtime add table public.messages;
