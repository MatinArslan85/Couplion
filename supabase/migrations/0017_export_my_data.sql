-- 0017: GDPR-style export of the caller's OWN content (no partner content, no token hashes, no deleted rows).
create or replace function public.export_my_data() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  return jsonb_build_object('ok', true, 'exported_at', now(), 'data', jsonb_build_object(
    'profile', (select to_jsonb(p) - 'id' from public.profiles p where p.id = uid),
    'settings', (select to_jsonb(s) from public.user_settings s where s.user_id = uid),
    'notification_prefs', (select to_jsonb(n) from public.notification_prefs n where n.user_id = uid),
    'messages_sent', coalesce((select jsonb_agg(jsonb_build_object('sent_at', m.created_at, 'kind', m.kind, 'body', m.body) order by m.created_at)
        from (select * from public.messages where sender_id = uid and deleted_at is null order by created_at desc limit 50000) m), '[]'),
    'daily_answers', coalesce((select jsonb_agg(jsonb_build_object('answered_at', a.created_at, 'question_id', a.question_id, 'answer', a.answer) order by a.created_at)
        from public.daily_answers a where a.user_id = uid), '[]'),
    'mood_entries', coalesce((select jsonb_agg(jsonb_build_object('day', e.day, 'mood', e.mood, 'note', e.note) order by e.day)
        from public.mood_entries e where e.user_id = uid), '[]'),
    'love_notes', coalesce((select jsonb_agg(jsonb_build_object('created_at', l.created_at, 'title', l.title, 'body', l.body, 'unlock_at', l.unlock_at) order by l.created_at)
        from public.love_notes l where l.author_id = uid and l.deleted_at is null), '[]'),
    'capsule_entries', coalesce((select jsonb_agg(jsonb_build_object('created_at', c.created_at, 'body', c.body) order by c.created_at)
        from public.capsule_entries c where c.author_id = uid and c.deleted_at is null), '[]'),
    'memories', coalesce((select jsonb_agg(jsonb_build_object('date', m.memory_date, 'title', m.title, 'note', m.note) order by m.memory_date)
        from public.memories m where m.created_by = uid and m.deleted_at is null), '[]'),
    'wishlist', coalesce((select jsonb_agg(jsonb_build_object('title', w.title, 'category', w.category, 'price', w.price, 'note', w.note) order by w.created_at)
        from public.wish_items w where w.owner_user_id = uid and w.deleted_at is null), '[]'),
    'savings_contributions', coalesce((select jsonb_agg(jsonb_build_object('date', s.entry_date, 'amount', s.amount, 'note', s.note) order by s.entry_date)
        from public.savings_contributions s where s.contributor_id = uid and s.deleted_at is null), '[]'),
    'expenses_paid', coalesce((select jsonb_agg(jsonb_build_object('date', b.spent_on, 'amount', b.amount, 'category', b.category, 'note', b.note) order by b.spent_on)
        from public.budget_expenses b where b.paid_by = uid and b.deleted_at is null), '[]'),
    'reports_sent', coalesce((select jsonb_agg(jsonb_build_object('created_at', r.created_at, 'kind', r.kind, 'reason', r.reason, 'details', r.details) order by r.created_at)
        from public.reports r where r.reporter_id = uid), '[]')
  ));
end $$;
revoke all on function public.export_my_data() from public, anon;
grant execute on function public.export_my_data() to authenticated;
