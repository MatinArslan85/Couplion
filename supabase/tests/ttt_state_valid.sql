-- Pure-function checks for public.ttt_state_valid (migration 0016). Run as postgres; every row must have ok = true.
with c(name, old, new, p1, fin, win, expect) as (values
 ('legal first X', '{"board":["","","","","","","","",""]}', '{"board":["X","","","","","","","",""]}', true, false, null, true),
 ('O overwrites X', '{"board":["X","","","","","","","",""]}', '{"board":["O","","","","","","","",""]}', false, false, null, false),
 ('two cells at once', '{"board":["","","","","","","","",""]}', '{"board":["X","X","","","","","","",""]}', true, false, null, false),
 ('wrong mark for mover', '{"board":["","","","","","","","",""]}', '{"board":["O","","","","","","","",""]}', true, false, null, false),
 ('X wins, p1 named', '{"board":["X","X","","O","O","","","",""]}', '{"board":["X","X","X","O","O","","","",""]}', true, true, '11111111-1111-1111-1111-111111111111', true),
 ('win not marked finished', '{"board":["X","X","","O","O","","","",""]}', '{"board":["X","X","X","O","O","","","",""]}', true, false, null, false),
 ('win names wrong player', '{"board":["X","X","","O","O","","","",""]}', '{"board":["X","X","X","O","O","","","",""]}', true, true, '22222222-2222-2222-2222-222222222222', false),
 ('fake win', '{"board":["","","","","","","","",""]}', '{"board":["X","","","","","","","",""]}', true, true, '11111111-1111-1111-1111-111111111111', false),
 ('draw', '{"board":["X","O","X","X","O","O","O","X",""]}', '{"board":["X","O","X","X","O","O","O","X","X"]}', true, true, null, true))
select name, expect = public.ttt_state_valid(old::jsonb, new::jsonb, p1, fin, win::uuid,
  '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222') as ok from c;
