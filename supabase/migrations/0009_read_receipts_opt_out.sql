-- 0009: mark_read honours the caller's send_read_receipts setting (PD-13, user_settings from 0006).
-- Opt-out is silent: no receipt is stored and the call still returns ok.
create or replace function public.mark_read(p_up_to_message_id uuid) returns jsonb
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
  if not coalesce((select us.send_read_receipts from public.user_settings us where us.user_id = uid), false) then
    return jsonb_build_object('ok', true, 'marked', 0, 'suppressed', true);
  end if;
  insert into public.message_receipts (message_id, user_id, couple_id)
  select x.id, uid, x.couple_id from public.messages x
   where x.couple_id = m.couple_id and x.sender_id <> uid and x.deleted_at is null
     and x.created_at <= m.created_at
  on conflict do nothing;
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'marked', n);
end $$;
