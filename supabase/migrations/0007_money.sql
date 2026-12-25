-- 0007_money: shared savings goals, contributions/withdrawals, monthly date budget, expenses.
-- Manual entry only (no bank connection). Amounts numeric(14,2); currency is per goal / per budget.
-- Authorization: RLS, active couple members only. created_by is stamped from auth.uid() by trigger.
-- Contributor / paid_by must be a member of the SAME couple (composite FK) and active (trigger).
-- Retention on unpair/account deletion is OPEN (PD-07/PD-17): rows are soft-deleted only.
-- Note: the Swift SavingsStore does NOT prevent a negative saved total, so the DB does not either.

-- ---------------------------------------------------------------- tables

create table public.savings_goals (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  name text not null check (char_length(btrim(name)) between 1 and 80),
  icon text not null default 'house' check (char_length(icon) between 1 and 64),
  target_amount numeric(14,2) not null check (target_amount > 0),
  target_date date,
  currency_code char(3) not null check (currency_code ~ '^[A-Z]{3}$'),
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (couple_id, id)
);
create index savings_goals_couple_idx on public.savings_goals (couple_id) where deleted_at is null;
create index savings_goals_created_by_idx on public.savings_goals (created_by);

create table public.savings_contributions (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  goal_id uuid not null,
  entry_date date not null default current_date,
  amount numeric(14,2) not null check (amount <> 0),       -- negative = withdrawal
  contributor_id uuid not null,
  note text not null default '' check (char_length(note) <= 500),
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (couple_id, goal_id) references public.savings_goals (couple_id, id),
  foreign key (couple_id, contributor_id) references public.couple_members (couple_id, user_id)
);
create index savings_contributions_goal_idx on public.savings_contributions (goal_id, entry_date) where deleted_at is null;
create index savings_contributions_couple_idx on public.savings_contributions (couple_id);
create index savings_contributions_contributor_idx on public.savings_contributions (couple_id, contributor_id);
create index savings_contributions_created_by_idx on public.savings_contributions (created_by);

create table public.monthly_date_budgets (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  monthly_amount numeric(14,2) not null check (monthly_amount > 0),
  currency_code char(3) not null check (currency_code ~ '^[A-Z]{3}$'),
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create unique index monthly_date_budgets_one_per_couple on public.monthly_date_budgets (couple_id) where deleted_at is null;
create index monthly_date_budgets_created_by_idx on public.monthly_date_budgets (created_by);

create table public.budget_expenses (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id),
  spent_on date not null default current_date,
  amount numeric(14,2) not null check (amount > 0),
  category text not null default 'dinner' check (category in ('dinner','activity','trip','gift','other')),
  paid_by uuid not null,
  note text not null default '' check (char_length(note) <= 500),
  linked_title text not null default '' check (char_length(linked_title) <= 120),
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (couple_id, paid_by) references public.couple_members (couple_id, user_id)
);
create index budget_expenses_couple_idx on public.budget_expenses (couple_id, spent_on) where deleted_at is null;
create index budget_expenses_paid_by_idx on public.budget_expenses (couple_id, paid_by);
create index budget_expenses_created_by_idx on public.budget_expenses (created_by);

-- ---------------------------------------------------------------- triggers

-- Stamps created_by from the session, forces immutable columns, validates active member refs.
create function public.money_guard() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_ref uuid;
begin
  if tg_op = 'INSERT' then
    new.created_by := (select auth.uid());
    new.created_at := now();
  else
    if new.couple_id is distinct from old.couple_id or new.created_by is distinct from old.created_by
       or new.created_at is distinct from old.created_at then
      raise exception 'IMMUTABLE_COLUMN' using errcode = '42501';
    end if;
    if tg_table_name = 'savings_contributions' then
      if new.goal_id is distinct from old.goal_id then
        raise exception 'IMMUTABLE_COLUMN' using errcode = '42501';
      end if;
    end if;
  end if;
  new.updated_at := now();

  -- Only (re)validate the member reference when it is new or changed.
  if tg_table_name = 'savings_contributions' then
    v_ref := new.contributor_id;
    if tg_op = 'UPDATE' then
      if new.contributor_id is not distinct from old.contributor_id then v_ref := null; end if;
    end if;
  elsif tg_table_name = 'budget_expenses' then
    v_ref := new.paid_by;
    if tg_op = 'UPDATE' then
      if new.paid_by is not distinct from old.paid_by then v_ref := null; end if;
    end if;
  end if;
  if v_ref is not null then
    if not exists (select 1 from public.couple_members m
                    where m.couple_id = new.couple_id and m.user_id = v_ref and m.left_at is null) then
      raise exception 'NOT_COUPLE_MEMBER' using errcode = '23514';
    end if;
  end if;
  return new;
end $$;
revoke execute on function public.money_guard() from public, anon, authenticated;

create trigger savings_goals_guard before insert or update on public.savings_goals
  for each row execute function public.money_guard();
create trigger savings_contributions_guard before insert or update on public.savings_contributions
  for each row execute function public.money_guard();
create trigger monthly_date_budgets_guard before insert or update on public.monthly_date_budgets
  for each row execute function public.money_guard();
create trigger budget_expenses_guard before insert or update on public.budget_expenses
  for each row execute function public.money_guard();

-- ---------------------------------------------------------------- RLS

alter table public.savings_goals enable row level security;
alter table public.savings_contributions enable row level security;
alter table public.monthly_date_budgets enable row level security;
alter table public.budget_expenses enable row level security;

create policy savings_goals_select on public.savings_goals for select to authenticated
  using (public.is_active_member(couple_id));
create policy savings_goals_insert on public.savings_goals for insert to authenticated
  with check (public.is_active_member(couple_id));
create policy savings_goals_update on public.savings_goals for update to authenticated
  using (public.is_active_member(couple_id))
  with check (public.is_active_member(couple_id));

create policy savings_contributions_select on public.savings_contributions for select to authenticated
  using (public.is_active_member(couple_id));
create policy savings_contributions_insert on public.savings_contributions for insert to authenticated
  with check (public.is_active_member(couple_id));
create policy savings_contributions_update on public.savings_contributions for update to authenticated
  using (public.is_active_member(couple_id))
  with check (public.is_active_member(couple_id));

create policy monthly_date_budgets_select on public.monthly_date_budgets for select to authenticated
  using (public.is_active_member(couple_id));
create policy monthly_date_budgets_insert on public.monthly_date_budgets for insert to authenticated
  with check (public.is_active_member(couple_id));
create policy monthly_date_budgets_update on public.monthly_date_budgets for update to authenticated
  using (public.is_active_member(couple_id))
  with check (public.is_active_member(couple_id));

create policy budget_expenses_select on public.budget_expenses for select to authenticated
  using (public.is_active_member(couple_id));
create policy budget_expenses_insert on public.budget_expenses for insert to authenticated
  with check (public.is_active_member(couple_id));
create policy budget_expenses_update on public.budget_expenses for update to authenticated
  using (public.is_active_member(couple_id))
  with check (public.is_active_member(couple_id));

-- Soft-deleted rows stay visible to members (RLS cannot hide a row from its own UPDATE that sets
-- deleted_at); clients filter `deleted_at is null`, and partners receive the delete via realtime.
-- Column-level grants: no DELETE (soft delete via deleted_at), no changing couple_id/created_by.
revoke all on public.savings_goals, public.savings_contributions,
              public.monthly_date_budgets, public.budget_expenses from anon, authenticated;
grant select on public.savings_goals, public.savings_contributions,
                public.monthly_date_budgets, public.budget_expenses to authenticated;

grant insert (id, couple_id, name, icon, target_amount, target_date, currency_code) on public.savings_goals to authenticated;
grant update (name, icon, target_amount, target_date, currency_code, deleted_at) on public.savings_goals to authenticated;

grant insert (id, couple_id, goal_id, entry_date, amount, contributor_id, note) on public.savings_contributions to authenticated;
grant update (entry_date, amount, contributor_id, note, deleted_at) on public.savings_contributions to authenticated;

grant insert (id, couple_id, monthly_amount, currency_code) on public.monthly_date_budgets to authenticated;
grant update (monthly_amount, currency_code, deleted_at) on public.monthly_date_budgets to authenticated;

grant insert (id, couple_id, spent_on, amount, category, paid_by, note, linked_title) on public.budget_expenses to authenticated;
grant update (spent_on, amount, category, paid_by, note, linked_title, deleted_at) on public.budget_expenses to authenticated;

-- ---------------------------------------------------------------- RPC

-- savings_goal_progress(goal) -> {ok, saved, target, currency_code, contributions, by_contributor:{uid:amount}}
-- Codes: AUTH_REQUIRED, VALIDATION_FAILED (null id), NOT_FOUND (missing, deleted or not your couple).
create function public.savings_goal_progress(p_goal_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  g public.savings_goals;
  v_saved numeric(14,2);
  v_n bigint;
  v_by jsonb;
begin
  if uid is null then return jsonb_build_object('ok', false, 'code', 'AUTH_REQUIRED'); end if;
  if p_goal_id is null then return jsonb_build_object('ok', false, 'code', 'VALIDATION_FAILED'); end if;
  select * into g from public.savings_goals where id = p_goal_id and deleted_at is null;
  if not found or not public.is_active_member(g.couple_id) then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  select coalesce(sum(amount), 0), count(*) into v_saved, v_n
    from public.savings_contributions where goal_id = g.id and deleted_at is null;
  select coalesce(jsonb_object_agg(contributor_id, s), '{}'::jsonb) into v_by from (
    select contributor_id, sum(amount) s from public.savings_contributions
     where goal_id = g.id and deleted_at is null group by contributor_id) t;
  return jsonb_build_object('ok', true, 'saved', v_saved, 'target', g.target_amount,
    'currency_code', g.currency_code, 'contributions', v_n, 'by_contributor', v_by);
end $$;
revoke execute on function public.savings_goal_progress(uuid) from public, anon;
grant execute on function public.savings_goal_progress(uuid) to authenticated;

-- ---------------------------------------------------------------- realtime (honours RLS)
alter publication supabase_realtime add table public.savings_contributions;
alter publication supabase_realtime add table public.budget_expenses;
