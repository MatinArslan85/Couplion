-- 0015: daily storage-janitor run. No-op until the owner stores the shared secret in vault:
--   select vault.create_secret('<same value as the JANITOR_SECRET function secret>', 'janitor_secret');
create function public.run_storage_janitor() returns void
language plpgsql security definer set search_path = '' as $$
declare s text;
begin
  select decrypted_secret into s from vault.decrypted_secrets where name = 'janitor_secret' limit 1;
  if s is null then return; end if;
  perform net.http_post(
    url := 'https://mzfzlulzutxwzlhgohbq.supabase.co/functions/v1/storage-janitor',
    headers := jsonb_build_object('content-type', 'application/json', 'x-janitor-secret', s),
    body := '{}'::jsonb);
exception when others then
  null;   -- never raise from a cron job
end $$;
revoke all on function public.run_storage_janitor() from public, anon, authenticated;
select cron.schedule('storage-janitor', '45 3 * * *', 'select public.run_storage_janitor()');
