-- 0004_chat_media: voice notes, images and video in chat (PD-15 decided by owner, 2026-11-02).
-- Private bucket; objects live under "<couple_id>/<uuid>.<ext>". No server-side media
-- scanning yet (see SECURITY_AND_PRIVACY.md: define abuse handling before wide release).
-- Objects are retained on unpair (PD-07 OPEN); clients lose access via RLS.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-media', 'chat-media', false, 52428800,
  array['image/jpeg','image/png','image/webp','video/mp4','video/quicktime','audio/mp4','audio/x-m4a','audio/aac','audio/mpeg'])
on conflict (id) do nothing;

-- Safe uuid cast of the first path segment (null when malformed).
create function public.chat_media_couple(p_name text) returns uuid
language plpgsql immutable set search_path = '' as $$
begin
  return ((storage.foldername(p_name))[1])::uuid;
exception when others then
  return null;
end $$;

create policy chat_media_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-media' and public.is_active_member(public.chat_media_couple(name)));
create policy chat_media_select on storage.objects for select to authenticated
  using (bucket_id = 'chat-media' and public.is_active_member(public.chat_media_couple(name)));

alter table public.messages
  add column kind text not null default 'text' check (kind in ('text','image','video','voice')),
  add column media_path text,
  add column media_mime text,
  add column media_size bigint,
  add column media_duration_ms integer,
  add column media_width integer,
  add column media_height integer,
  add column thumbnail_path text;
alter table public.messages alter column body drop not null;
alter table public.messages drop constraint messages_body_check;
alter table public.messages add constraint messages_content_check check (
  (kind = 'text' and body is not null and char_length(body) between 1 and 4000 and media_path is null)
  or (kind <> 'text' and media_path is not null and (body is null or char_length(body) <= 1000))
);

create function public.send_media_message(
  p_client_message_id uuid, p_kind text, p_media_path text, p_mime text, p_size bigint,
  p_duration_ms integer default null, p_width integer default null, p_height integer default null,
  p_thumbnail_path text default null, p_caption text default null
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  v_couple uuid;
  v_caption text := nullif(btrim(coalesce(p_caption, '')), '');
  v_max bigint;
  m public.messages;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  select cm.couple_id into v_couple from public.couple_members cm
    join public.couples c on c.id = cm.couple_id
   where cm.user_id = uid and cm.left_at is null and c.status = 'active';
  if v_couple is null then return jsonb_build_object('ok', false, 'code', 'NOT_COUPLE_MEMBER'); end if;

  select * into m from public.messages where sender_id = uid and client_message_id = p_client_message_id;
  if found then return jsonb_build_object('ok', true, 'id', m.id, 'created_at', m.created_at, 'duplicate', true); end if;

  v_max := case p_kind when 'image' then 10485760 when 'voice' then 10485760 when 'video' then 52428800 else null end;
  if p_client_message_id is null or v_max is null or p_media_path is null or p_size is null or p_size <= 0 or p_size > v_max
     or (v_caption is not null and char_length(v_caption) > 1000)
     or (p_kind = 'image' and p_mime not in ('image/jpeg','image/png','image/webp'))
     or (p_kind = 'video' and p_mime not in ('video/mp4','video/quicktime'))
     or (p_kind = 'voice' and p_mime not in ('audio/mp4','audio/x-m4a','audio/aac','audio/mpeg'))
     or (p_kind = 'voice' and (p_duration_ms is null or p_duration_ms not between 500 and 300000))
     or (p_kind = 'video' and (p_duration_ms is null or p_duration_ms not between 500 and 120000)) then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;
  -- The object must be inside this couple's folder and actually exist in storage.
  if public.chat_media_couple(p_media_path) is distinct from v_couple
     or not exists (select 1 from storage.objects where bucket_id = 'chat-media' and name = p_media_path)
     or (p_thumbnail_path is not null and (public.chat_media_couple(p_thumbnail_path) is distinct from v_couple
         or not exists (select 1 from storage.objects where bucket_id = 'chat-media' and name = p_thumbnail_path))) then
    return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED');
  end if;

  if (select count(*) from public.messages where sender_id = uid and created_at > now() - interval '1 minute') >= 30 then
    return jsonb_build_object('ok', false, 'code', 'RATE_LIMITED');
  end if;

  insert into public.messages (couple_id, sender_id, kind, body, client_message_id, media_path, media_mime,
                               media_size, media_duration_ms, media_width, media_height, thumbnail_path)
  values (v_couple, uid, p_kind, v_caption, p_client_message_id, p_media_path, p_mime, p_size,
          p_duration_ms, p_width, p_height, p_thumbnail_path)
  on conflict (sender_id, client_message_id) do nothing
  returning * into m;
  if m.id is null then
    select * into m from public.messages where sender_id = uid and client_message_id = p_client_message_id;
  end if;
  return jsonb_build_object('ok', true, 'id', m.id, 'created_at', m.created_at);
end $$;

revoke execute on function public.send_media_message(uuid, text, text, text, bigint, integer, integer, integer, text, text) from public, anon;
grant execute on function public.send_media_message(uuid, text, text, text, bigint, integer, integer, integer, text, text) to authenticated;
revoke execute on function public.chat_media_couple(text) from public, anon;
grant execute on function public.chat_media_couple(text) to authenticated;
