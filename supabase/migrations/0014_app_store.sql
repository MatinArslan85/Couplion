-- 0014_app_store: StoreKit 2 verification support (ADR-007 couple-level entitlement).
-- Edge Functions verify-purchase and app-store-notifications call the service_role-only RPCs below.
-- Signature verification happens in the Edge Function; these RPCs only apply already-verified facts.

create table public.app_store_notifications (
  notification_uuid text primary key,
  notification_type text not null,
  subtype text,
  original_transaction_id text,
  result text not null,
  processed_at timestamptz not null default now()
);
alter table public.app_store_notifications enable row level security;
revoke all on public.app_store_notifications from anon, authenticated;

-- Caller's couple is resolved from p_user (the JWT user), never from request input.
create function public.app_store_grant(p_user uuid, p_original_transaction_id text, p_expires_at timestamptz)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_couple uuid; v_other uuid; e public.couple_entitlements;
begin
  if p_user is null or p_original_transaction_id is null or length(p_original_transaction_id) = 0 then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  if p_expires_at is not null and p_expires_at <= now() then
    return jsonb_build_object('ok', false, 'code', 'TRANSACTION_NOT_ACTIVE');
  end if;
  select cm.couple_id into v_couple from public.couple_members cm
    join public.couples c on c.id = cm.couple_id
   where cm.user_id = p_user and cm.left_at is null and c.status = 'active';
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;

  select couple_id into v_other from public.couple_entitlements
   where original_transaction_id = p_original_transaction_id;
  if v_other is not null and v_other <> v_couple then
    return jsonb_build_object('ok', false, 'code', 'TRANSACTION_ALREADY_USED');
  end if;

  select * into e from public.couple_entitlements where couple_id = v_couple for update;
  if found and e.plan = 'premium' and (e.expires_at is null or e.expires_at > now())
     and e.original_transaction_id is distinct from p_original_transaction_id then
    -- another active subscription already unlocks this couple (e.g. the partner bought too): keep it.
    return jsonb_build_object('ok', true, 'premium', true, 'expires_at', e.expires_at, 'unchanged', true);
  end if;
  begin
    insert into public.couple_entitlements (couple_id, plan, purchased_by, expires_at, source, original_transaction_id)
    values (v_couple, 'premium', p_user, p_expires_at, 'app_store', p_original_transaction_id)
    on conflict (couple_id) do update set plan = 'premium', purchased_by = excluded.purchased_by,
      expires_at = excluded.expires_at, source = 'app_store',
      original_transaction_id = excluded.original_transaction_id;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'code', 'TRANSACTION_ALREADY_USED');
  end;
  return jsonb_build_object('ok', true, 'premium', true, 'expires_at', p_expires_at);
end $$;

-- Idempotent via app_store_notifications.notification_uuid.
create function public.app_store_apply_notification(p_uuid text, p_type text, p_subtype text,
  p_original_transaction_id text, p_expires_at timestamptz, p_app_account_token uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_couple uuid; v_grant boolean; v_downgrade boolean; v_result text; n integer;
begin
  if p_uuid is null or length(p_uuid) = 0 or p_type is null then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  insert into public.app_store_notifications (notification_uuid, notification_type, subtype, original_transaction_id, result)
  values (p_uuid, p_type, p_subtype, p_original_transaction_id, 'pending')
  on conflict do nothing;
  get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('ok', true, 'duplicate', true); end if;

  v_grant := p_type in ('SUBSCRIBED', 'DID_RENEW');
  v_downgrade := p_type in ('EXPIRED', 'GRACE_PERIOD_EXPIRED', 'REFUND', 'REVOKE');

  select couple_id into v_couple from public.couple_entitlements
   where original_transaction_id = p_original_transaction_id;
  if v_couple is null and p_app_account_token is not null
     and exists (select 1 from public.couples c where c.id = p_app_account_token and c.status = 'active') then
    -- link by appAccountToken (= couple id) only when the couple has no other subscription recorded
    if not exists (select 1 from public.couple_entitlements
                    where couple_id = p_app_account_token and original_transaction_id is not null) then
      v_couple := p_app_account_token;
      if v_grant and p_original_transaction_id is not null then
        insert into public.couple_entitlements (couple_id, plan, expires_at, source, original_transaction_id)
        values (v_couple, 'free', null, 'app_store', p_original_transaction_id)
        on conflict (couple_id) do update set source = 'app_store',
          original_transaction_id = excluded.original_transaction_id
          where public.couple_entitlements.original_transaction_id is null;
      else
        v_couple := null;
      end if;
    end if;
  end if;

  if v_couple is null then
    v_result := 'ignored_unknown_transaction';
  elsif v_grant then
    update public.couple_entitlements set plan = 'premium', expires_at = p_expires_at, source = 'app_store'
     where couple_id = v_couple;
    v_result := 'premium';
  elsif v_downgrade then
    update public.couple_entitlements set plan = 'free', expires_at = coalesce(least(p_expires_at, now()), now())
     where couple_id = v_couple;
    v_result := 'free';
  elsif p_type = 'DID_CHANGE_RENEWAL_STATUS' then
    -- auto-renew toggled: access continues until expiry; only refresh the expiry date.
    update public.couple_entitlements set expires_at = coalesce(p_expires_at, expires_at)
     where couple_id = v_couple and plan = 'premium';
    v_result := 'renewal_status_updated';
  else
    v_result := 'ignored_type';
  end if;
  update public.app_store_notifications set result = v_result where notification_uuid = p_uuid;
  return jsonb_build_object('ok', true, 'result', v_result, 'couple_id', v_couple);
end $$;

revoke execute on function public.app_store_grant(uuid, text, timestamptz),
  public.app_store_apply_notification(text, text, text, text, timestamptz, uuid) from public, anon, authenticated;
grant execute on function public.app_store_grant(uuid, text, timestamptz),
  public.app_store_apply_notification(text, text, text, text, timestamptz, uuid) to service_role;

-- Client-facing: entitlement of the caller's couple.
create function public.get_entitlement() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid()); v_couple uuid; e public.couple_entitlements;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select cm.couple_id into v_couple from public.couple_members cm
    join public.couples c on c.id = cm.couple_id
   where cm.user_id = uid and cm.left_at is null and c.status = 'active';
  if v_couple is null then
    return jsonb_build_object('ok', true, 'premium', false, 'expires_at', null, 'purchased_by_me', false);
  end if;
  select * into e from public.couple_entitlements where couple_id = v_couple;
  return jsonb_build_object('ok', true,
    'premium', public.couple_is_premium(v_couple),
    'expires_at', e.expires_at,
    'purchased_by_me', coalesce(e.purchased_by = uid, false));
end $$;
revoke execute on function public.get_entitlement() from public, anon;
grant execute on function public.get_entitlement() to authenticated;
