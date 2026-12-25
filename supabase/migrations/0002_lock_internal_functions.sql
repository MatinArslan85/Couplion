-- Internal helpers must not be callable through the API; triggers and the
-- SECURITY DEFINER RPCs (owner privileges) keep working.
revoke execute on function public.enforce_max_two_members(), public.touch_updated_at(),
  public._invite_check(public.invitations, uuid) from public, anon, authenticated;

-- invite_attempts is server-only: explicit deny-all policy for clients.
create policy invite_attempts_no_client_access on public.invite_attempts for all to authenticated using (false) with check (false);
