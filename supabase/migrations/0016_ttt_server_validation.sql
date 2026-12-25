-- 0016: server-authoritative Tic-Tac-Toe moves.
-- submit_move previously trusted the client's new state and winner. For tic_tac_toe the server now checks that exactly
-- one empty cell was filled with the mover's mark, and that finished/winner match the board. Nardy stays client-validated.

create or replace function public.ttt_state_valid(p_old jsonb, p_new jsonb, p_mover_is_p1 boolean,
                                                   p_finished boolean, p_winner uuid, p_p1 uuid, p_p2 uuid)
returns boolean language plpgsql immutable set search_path = '' as $$
declare
  ob text[]; nb text[]; i int; changed int := 0; mark text := case when p_mover_is_p1 then 'X' else 'O' end;
  lines int[][] := array[[1,2,3],[4,5,6],[7,8,9],[1,4,7],[2,5,8],[3,6,9],[1,5,9],[3,5,7]];
  l int; w text := null; is_full boolean;
begin
  if jsonb_typeof(p_old->'board') <> 'array' or jsonb_typeof(p_new->'board') <> 'array'
     or jsonb_array_length(p_old->'board') <> 9 or jsonb_array_length(p_new->'board') <> 9 then return false; end if;
  select array_agg(v order by o) into ob from jsonb_array_elements_text(p_old->'board') with ordinality t(v, o);
  select array_agg(v order by o) into nb from jsonb_array_elements_text(p_new->'board') with ordinality t(v, o);
  for i in 1..9 loop
    if nb[i] not in ('', 'X', 'O') then return false; end if;
    if ob[i] <> nb[i] then
      if ob[i] <> '' or nb[i] <> mark then return false; end if;
      changed := changed + 1;
    end if;
  end loop;
  if changed <> 1 then return false; end if;
  for l in 1..8 loop
    if nb[lines[l][1]] <> '' and nb[lines[l][1]] = nb[lines[l][2]] and nb[lines[l][2]] = nb[lines[l][3]] then
      w := nb[lines[l][1]];
    end if;
  end loop;
  is_full := not ('' = any(nb));
  if p_finished <> (w is not null or is_full) then return false; end if;
  if w is null then return p_winner is null; end if;
  return p_winner is not distinct from (case when w = 'X' then p_p1 else p_p2 end);
end $$;
revoke all on function public.ttt_state_valid(jsonb, jsonb, boolean, boolean, uuid, uuid, uuid) from public, anon, authenticated;

create or replace function public.submit_move(p_game_id uuid, p_expected_version integer, p_move jsonb, p_new_state jsonb,
                                              p_finished boolean default false, p_winner uuid default null,
                                              p_keep_turn boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $$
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
  if g.game_type = 'tic_tac_toe' then
    if p_keep_turn or not public.ttt_state_valid(g.state, p_new_state, uid = g.player1_id, p_finished, p_winner, g.player1_id, g.player2_id) then
      return jsonb_build_object('ok', false, 'code', 'ILLEGAL_MOVE');
    end if;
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
revoke all on function public.submit_move(uuid, integer, jsonb, jsonb, boolean, uuid, boolean) from public, anon;
grant execute on function public.submit_move(uuid, integer, jsonb, jsonb, boolean, uuid, boolean) to authenticated;

-- create_game: a Tic-Tac-Toe game must start from an empty board.
create or replace function public.create_game(p_game_type text, p_initial_state jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  v_couple uuid; v_partner uuid; g public.game_sessions;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if p_game_type not in ('tic_tac_toe', 'short_nardy', 'long_nardy')
     or p_initial_state is null or jsonb_typeof(p_initial_state) <> 'object'
     or pg_column_size(p_initial_state) > 32768
     or (p_game_type = 'tic_tac_toe' and (p_initial_state->'board') is distinct from
         '["","","","","","","","",""]'::jsonb) then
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
revoke all on function public.create_game(text, jsonb) from public, anon;
grant execute on function public.create_game(text, jsonb) to authenticated;
