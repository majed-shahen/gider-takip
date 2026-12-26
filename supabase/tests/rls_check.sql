-- supabase/tests/rls_check.sql
-- Automatic RLS check. Paste the whole file into the Supabase SQL Editor and
-- run it once (after migrations 0001–0028). The last statement shows a table:
-- check, expected, actual, passed. Row 0 is the total.
--
-- How it works:
--   * Every test step runs inside one block that is ALWAYS undone at the end
--     (a deliberate error rolls it back), so all test rows, groups and invite
--     codes disappear and the database is left exactly as it was.
--   * Results are collected in a variable (variables survive the rollback)
--     and copied into a temp table afterwards.
--   * Each check impersonates a user: request.jwt.claims (what auth.uid()
--     reads) + "set local role authenticated", so RLS applies like in the app.
--   * Each check is its own small block: if it errors, the error is recorded
--     and the next check still runs.
--   * Pass rule: actual = expected. If expected starts with "error: ", the
--     check passes only if the statement failed with that text in the message.
--
-- Test users (must exist in Auth, with profiles). They are looked up by
-- email at the start; if one is missing the script stops with an error
-- naming it, before any check runs:
--   A = a@test.com
--   B = b@test.com
--   C = c@test.com

drop table if exists rls_results;
create temp table rls_results (
  n          int primary key,
  check_name text not null,
  expected   text not null,
  actual     text not null,
  passed     boolean not null
);

do $$
declare
  v_a      uuid;     -- test user A (a@test.com), looked up below
  v_b      uuid;     -- test user B (b@test.com)
  v_c      uuid;     -- test user C (c@test.com)
  v_market uuid;     -- built-in "market" category
  v_g      uuid;     -- the test group
  v_code   text;     -- its invite code
  v_e      uuid;     -- the shared test expense
  v_r      uuid;     -- A's test receipt (one shared item)
  v_item   uuid;     -- its item
  v_bill   uuid;     -- A's test bill (0009 payment functions)
  v_r2     uuid := gen_random_uuid();  -- A's scanned receipt (0010 save_receipt)
  v_rpay   uuid := gen_random_uuid();  -- 0023: A's receipt paid by B
  v_epay   uuid;     -- its group expense
  v_ap1    uuid;     -- 0024: A's manual group expense (B, C must approve)
  v_ap2    uuid;     -- 0024: A's receipt paid by B (B must approve)
  v_aprc   uuid := gen_random_uuid();  -- 0024: that receipt
  v_aple   uuid;     -- 0024: B's manual ledger line about A
  v_apbill uuid;     -- 0024: a group bill paid with Öde
  v_apb0   bigint;   -- 0024: B's net in group 7 before a step
  v_apab0  bigint;   -- 0024: what B owes A (A's my_pair_balances) before
  v_apm0   bigint;   -- 0024: B's market total this month before
  v_e2     uuid;     -- its personal expense
  v_items  jsonb;    -- its items, as the app sends them
  v_g2     uuid;     -- second test group (0011 app flows)
  v_code2  text;
  v_r3     uuid := gen_random_uuid();  -- A's receipt with "Ortak" items (0011)
  v_r4     uuid := gen_random_uuid();  -- A's receipt with only "Ortak" items
  v_e3     uuid;     -- its personal expense
  v_items2 jsonb;    -- its items
  v_bill2  uuid;     -- a group bill (0011 mark_bill_paid)
  v_g3     uuid;     -- third test group (0012 shared recurring)
  v_code3  text;
  v_rec    uuid;     -- its rent, paid by B
  v_rec2   uuid;     -- a second item, paid by C (who is then removed)
  v_rent   uuid;     -- built-in "kira" category
  v_e4     uuid;     -- expense returned for A's "only Ortak" receipt
  v_scans_a bigint;  -- A's / B's scans today before the test (real scans
  v_scans_b bigint;  -- may exist, so the checks count the difference)
  v_temizlik uuid;   -- built-in categories for the 0013 checks
  v_ulasim  uuid;
  v_r5     uuid := gen_random_uuid();  -- 0013 receipts
  v_r6     uuid := gen_random_uuid();
  v_r7     uuid := gen_random_uuid();
  v_m0     bigint;   -- category totals before a 0013 check (real data may
  v_t0     bigint;   -- exist, so the checks count the difference)
  v_base   bigint;   -- A's market total this month before the test
  v_snap_b text;     -- 0014: B's personal rows before A's reset
  v_snap_g text;     -- 0014: A's group data before A's reset
  v_scans0 bigint;   -- 0014: A's receipt_scans rows before the reset
  v_photos text[];   -- 0014: photo paths the reset returned
  v_detail text;     -- 0014: the refused reset's detail (a group name)
  v_btx    uuid;     -- 0017: A's bank transaction
  v_btx_e  uuid;     -- its expense
  v_g4     uuid;     -- 0014: C's groups for reset_everything
  v_g5     uuid;
  v_code4  text;
  v_bill3  uuid;     -- 0015: A's scanned Telefon bill in "TEST Ev 3"
  v_del    uuid;     -- 0018: an expense to delete
  v_g6     uuid;     -- 0018: "TEST Ev 6" (A owner, B)
  v_code6  text;
  v_e6     uuid;     -- 0018: A's group expense there
  v_bill4  uuid;     -- 0018: A's paid bill
  v_rec3   uuid;     -- 0018: A's personal recurring item
  v_r8     uuid := gen_random_uuid();  -- 0018: Ben + Ortak receipt
  v_r9     uuid := gen_random_uuid();  -- 0018: personal-only receipt
  v_g7     uuid;     -- 0019: "TEST Ev 7" (A owner, B, C)
  v_code7  text;
  v_g8     uuid;     -- 0022: "TEST Ev 8" (A owner, B)
  v_code8  text;
  v_e10    uuid;     -- 0022: A's group expense there
  v_le     uuid;     -- 0022: B's manual ledger line
  v_e7     uuid;     -- 0019: A's custom receipt's group expense
  v_r10    uuid := gen_random_uuid();  -- 0019: receipt with "Kişi…" items
  v_r11    uuid := gen_random_uuid();  -- 0019: picks a non-member
  v_cat    uuid;     -- 0020: A's custom category
  v_bud    uuid;     -- 0020: A's combined limit (custom + Temizlik)
  v_e8     uuid;     -- 0020: A's group expense in the custom category
  v_e9     uuid;     -- 0020: A's personal expense in it
  v_r12    uuid := gen_random_uuid();  -- 0020: receipt with an item in it
  v_rec4   uuid;     -- 0020: recurring item in it
  v_diger  uuid;     -- built-in "diger" category
  v_g9     uuid;     -- 0026: "TEST Ev 9" (A owner, B, C)
  v_code9  text;
  v_sbill  uuid;     -- 0026: A's bill there, paid by A
  v_se     uuid;     -- 0026: its expense
  v_srec   uuid;     -- 0026: the rent there
  v_shop   uuid;     -- 0026: a shopping item there
  v_scan   bigint;   -- 0026: A's claimed scan
  v_sr     uuid := gen_random_uuid();  -- 0026: A's private receipt
  v_month  date := date_trunc('month', now() at time zone 'Europe/Istanbul')::date;
  v_rows   bigint;
  v        text;     -- the "actual" value of the current check
  res      jsonb := '[]';  -- collected results: [name, expected, actual]
begin
  -- =========================================================================
  -- Find the test users by email. Outside the test block on purpose: a
  -- missing user stops the whole script with this message instead of being
  -- recorded as one failed check.
  -- =========================================================================
  select u.id into v_a from auth.users u where lower(u.email) = 'a@test.com';
  select u.id into v_b from auth.users u where lower(u.email) = 'b@test.com';
  select u.id into v_c from auth.users u where lower(u.email) = 'c@test.com';

  if v_a is null or v_b is null or v_c is null then
    raise exception 'Missing test user(s) in Auth: %',
      concat_ws(', ',
        case when v_a is null then 'a@test.com (A)' end,
        case when v_b is null then 'b@test.com (B)' end,
        case when v_c is null then 'c@test.com (C)' end)
      using hint = 'Create them in Dashboard > Authentication > Users > Add user, then run this file again.';
  end if;

  -- Profiles are made by the on_auth_user_created trigger (0002); a user
  -- without one can't do anything in the app, so the checks would be wrong.
  if (select count(*) from public.profiles p where p.id in (v_a, v_b, v_c)) <> 3 then
    raise exception 'A test user has no row in public.profiles (expected 3 for a@, b@, c@test.com)'
      using hint = 'Delete the user in Authentication > Users and add it again, so the trigger creates its profile.';
  end if;

  -- =========================================================================
  -- Test block: everything in here is undone at the end.
  -- =========================================================================
  begin

    -- ---- 1. The role switch really works --------------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := current_user || ' | ' || coalesce(auth.uid()::text, 'null');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Role switch works (if this fails, ignore the rest)',
      'authenticated | ' || v_b::text, coalesce(v, 'NULL')));

    -- ---- 2. Setup as A (through RLS, like the app) ----------------------
    begin
      reset role;
      select id into v_market from public.categories where key = 'market';
      -- 0024: the cases before section 13c were written for "everything
      -- counts at once"; they run with the approval triggers off (every row
      -- approved, like existing data). 13c turns them back on. The final
      -- rollback undoes both.
      alter table public.expenses disable trigger expense_approval_on_insert;
      alter table public.expense_shares disable trigger share_approval_on_insert;
      alter table public.ledger_entries disable trigger ledger_approval_on_write;
      -- A real Market limit of A's would refuse the test one (0020).
      delete from public.budgets b
      where b.user_id = v_a
        and exists (select 1 from public.budget_categories bc
                    where bc.budget_id = b.id and bc.category_id = v_market);

      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;

      select coalesce(sum(t.total_kurus), 0) into v_base
      from public.monthly_category_totals t
      where t.category_id = v_market and t.month = v_month;

      insert into public.expenses (user_id, title, amount_kurus, category_id)
      values (v_a, 'TEST A kişisel', 5000, v_market);

      perform public.save_budget(null, null, 400000, array[v_market]);

      -- A scanned receipt with one "Ortak" item. It is linked to the shared
      -- expense in step 8 (the path that had the recursion bug, see 0007).
      insert into public.receipts (user_id, merchant_name, purchased_at, total_kurus)
      values (v_a, 'TEST ŞOK', now(), 10000)
      returning id into v_r;
      -- The item as admin: since 0026 only save_receipt writes items.
      reset role;
      insert into public.receipt_items (receipt_id, position, name, total_kurus, category_id, is_shared)
      values (v_r, 0, 'TEST Deterjan', 10000, v_market, true)
      returning id into v_item;
      set local role authenticated;

      v_g := public.create_group('TEST Evi');
      select g.invite_code into v_code from public.groups g where g.id = v_g;
      v := case when v_g is not null and v_code is not null then 'ok' else 'group not created' end;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Setup: A adds personal expense, budget limit, a receipt and creates "TEST Evi"', 'ok', coalesce(v, 'NULL')));

    -- ---- 3. A sees their own personal expense ---------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v from public.expenses
      where user_id = v_a and group_id is null and title = 'TEST A kişisel';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A sees own personal expense', '1', coalesce(v, 'NULL')));

    -- ---- 4. B can't see A's personal data -------------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v from public.expenses where user_id = v_a and group_id is null;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot see A''s personal expenses', '0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v from public.budgets where user_id = v_a;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot see A''s budget limits', '0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v from public.profiles where id <> v_b;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B sees no other profiles (nobody else''s income)', '0', coalesce(v, 'NULL')));

    -- ---- 5. B can't write A's data --------------------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.expenses (user_id, title, amount_kurus, category_id)
      values (v_a, 'TEST fake', 100, v_market);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot insert an expense in A''s name', 'error: row-level security', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.profiles set display_name = 'TEST hack' where id = v_a;
      get diagnostics v_rows = row_count;
      v := v_rows::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot update A''s profile (rows changed)', '0', coalesce(v, 'NULL')));

    -- 0028: the app language on the profile. A sets their own; an unknown
    -- code is refused; B can't change A's.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.profiles set language = 'en' where id = v_a;
      select p.language into v from public.profiles p where p.id = v_a;
      begin
        update public.profiles set language = 'de' where id = v_a;
        v := v || '|allowed';
      exception when others then v := v || '|refused';
      end;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Language: A sets own to en; ''de'' is refused (value|de)', 'en|refused', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.profiles set language = 'tr' where id = v_a;
      get diagnostics v_rows = row_count;
      v := v_rows::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Language: B cannot change A''s language (rows changed)', '0', coalesce(v, 'NULL')));

    -- ---- 6. B as an outsider (not joined yet) ---------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (select count(*) from public.groups where id = v_g)::text || '|'
          || (select count(*) from public.group_member_profiles(v_g))::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Outsider B sees no group and no members (groups|members)', '0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (select count(*) from public.receipts where id = v_r)::text || '|'
          || (select count(*) from public.receipt_items where receipt_id = v_r)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Outsider B cannot read A''s receipt or its items (receipt|items)', '0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.group_members (group_id, user_id) values (v_g, v_b);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot add themselves to group_members directly', 'error: row-level security', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      -- Contains "0", which invite codes never use, so it can't be real.
      perform public.join_group('XXXXX0');
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Wrong invite code is rejected', 'error: invalid_invite_code', coalesce(v, 'NULL')));

    -- ---- 7. B and C join ------------------------------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := (public.join_group(v_code) = v_g)::text;
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      v := v || '|' || (public.join_group(v_code) = v_g)::text;

      -- Inside one transaction now() never changes, so everyone would have
      -- the same joined_at. Set clear times (as admin): A first, then C,
      -- then B. C has the larger uuid, so if C becomes owner later, the
      -- order really comes from joined_at and not from the uuid tie-break.
      reset role;
      update public.group_members set joined_at = now() - interval '3 days' where group_id = v_g and user_id = v_a;
      update public.group_members set joined_at = now() - interval '2 days' where group_id = v_g and user_id = v_c;
      update public.group_members set joined_at = now() - interval '1 day'  where group_id = v_g and user_id = v_b;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B and C join with the invite code (B|C)', 'true|true', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select string_agg(x.who || ':' || x.role, ', ' order by x.who) into v
      from (
        select case p.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end as who,
               p.role::text as role
        from public.group_member_profiles(v_g) p
      ) x;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'group_member_profiles: B sees the 3 members, A is owner',
      'A:owner, B:member, C:member', coalesce(v, 'NULL')));

    -- ---- 8. Shared expense ----------------------------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_e := public.add_group_expense(v_g, 'TEST ortak market', 10000, v_market,
                                      p_source => 'receipt', p_receipt_id => v_r);
      v := case when v_e is not null then 'ok' else 'no id' end;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A adds a shared ₺100,00 expense linked to the receipt (add_group_expense)', 'ok', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (select count(*) from public.receipts where id = v_r)::text || '|'
          || (select count(*) from public.receipt_items where receipt_id = v_r)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Member B can read the receipt of a group expense and its item (receipt|items)', '1|1', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (select count(*) from public.expenses where id = v_e)::text || '|'
          || (select count(*) from public.expenses where user_id = v_a and group_id is null)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Member B sees the group expense but not A''s personal one (group|personal)',
      '1|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select string_agg(x.who || ':' || x.amount, ', ' order by x.who) into v
      from (
        select case s.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end as who,
               s.share_kurus as amount
        from public.expense_shares s
        where s.expense_id = v_e
      ) x;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Equal split, leftover kuruş to the payer', 'A:3334, B:3333, C:3333', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select string_agg(x.who || ':' || x.net, ', ' order by x.who) into v
      from (
        select case gb.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end as who,
               gb.net_kurus as net
        from public.group_balances gb
        where gb.group_id = v_g
      ) x;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Balances after the expense', 'A:6666, B:-3333, C:-3333', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select coalesce(sum(gb.net_kurus), 0)::text into v
      from public.group_balances gb where gb.group_id = v_g;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Balances sum to 0', '0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (coalesce(sum(t.total_kurus), 0) - v_base)::text into v
      from public.monthly_category_totals t
      where t.category_id = v_market and t.month = v_month;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A''s monthly market total grows by 5000 personal + 3334 share', '8334', coalesce(v, 'NULL')));

    -- ---- 9. Guards ------------------------------------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.expenses set amount_kurus = 1 where id = v_e;
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A group expense''s amount cannot change', 'error: group_expense_amount_cannot_change', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.groups set invite_code = 'AAAAAA' where id = v_g;
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Even the owner cannot change the invite code', 'error: permission denied', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.groups set name = 'TEST hack' where id = v_g;
      get diagnostics v_rows = row_count;
      v := v_rows::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Non-owner B cannot rename the group (rows changed)', '0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.remove_member(v_g, v_c);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Non-owner B cannot remove a member', 'error: only_owner_can_remove', coalesce(v, 'NULL')));

    -- ---- 10. Settlement -------------------------------------------------
    -- Since 0026 only the person who is owed records a payment (✓ in Hesap
    -- defteri): A marks the "Ortak" part of the receipt paid.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.set_line_paid(v_g, v_b, 'e:' || v_e || ':ortak', true);
      select string_agg(x.who || ':' || x.net, ', ' order by x.who) into v
      from (
        select case gb.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end as who,
               gb.net_kurus as net
        from public.group_balances gb
        where gb.group_id = v_g
      ) x;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B pays A back ₺33,33: balances after settlement', 'A:3333, B:0, C:-3333', coalesce(v, 'NULL')));

    -- ---- 10b. Leaving needs a 0 balance (0011) ---------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.leave_group(v_g);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A cannot leave while still owed ₺33,33', 'error: settle_before_leaving', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.set_line_paid(v_g, v_c, 'e:' || v_e || ':ortak', true);
      select string_agg(x.who || ':' || x.net, ', ' order by x.who) into v
      from (
        select case gb.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end as who,
               gb.net_kurus as net
        from public.group_balances gb
        where gb.group_id = v_g
      ) x;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'C pays A back too: everyone at 0', 'A:0, B:0, C:0', coalesce(v, 'NULL')));

    -- ---- 11. Owner leaves -> longest-standing member becomes owner ------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.leave_group(v_g);
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      select string_agg(case p.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end, ', ')
      into v
      from public.group_member_profiles(v_g) p
      where p.role = 'owner';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Owner A leaves: C (joined before B) becomes owner', 'C', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (select count(*) from public.expenses where group_id = v_g)::text || '|'
          || (select count(*) from public.group_member_profiles(v_g))::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A after leaving sees no group expenses and no members (expenses|members)', '0|0', coalesce(v, 'NULL')));

    -- ---- 12. Member leaves ----------------------------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.leave_group(v_g);
      select (select count(*) from public.expenses where group_id = v_g)::text || '|'
          || (select count(*) from public.group_member_profiles(v_g))::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B leaves and loses access (expenses|members)', '0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select string_agg(case p.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end
                        || ':' || p.role::text, ', ')
      into v
      from public.group_member_profiles(v_g) p
      where p.left_at is null;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'C is now the only current member, as owner', 'C:owner', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select string_agg(x.who || ':' || x.state, ', ' order by x.who) into v
      from (
        select case p.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end as who,
               case when p.left_at is null then 'here' else 'left' end as state
        from public.group_member_profiles(v_g) p
      ) x;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'C still sees the names of A and B, marked as left (0011)', 'A:left, B:left, C:here', coalesce(v, 'NULL')));

    -- ---- 13. Last member leaves -> group closed -------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.leave_group(v_g);
      reset role;
      select (closed_at is not null)::text into v from public.groups where id = v_g;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Last member C leaves: group is closed', 'true', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.join_group(v_code);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A closed group cannot be joined again', 'error: invalid_invite_code', coalesce(v, 'NULL')));

    -- ---- 13b. Bill payment functions (0009) -----------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, type, amount_kurus, due_date)
      values (v_a, 'su', 21000, current_date)
      returning id into v_bill;
      perform public.mark_bill_paid(v_bill, 'Su faturası', 'Su');
      perform public.mark_bill_paid(v_bill, 'Su faturası', 'Su'); -- second tap
      select (select count(*) from public.expenses where bill_id = v_bill)::text || '|'
          || (select (paid_at is not null)::text from public.bills where id = v_bill)
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'mark_bill_paid twice: one expense, bill paid (expenses|paid)', '1|true', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.undo_bill_paid(v_bill);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot undo (or pay) A''s bill', 'error: bill_not_found', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.undo_bill_paid(v_bill);
      select (select count(*) from public.expenses where bill_id = v_bill)::text || '|'
          || (select (paid_at is not null)::text from public.bills where id = v_bill)
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'undo_bill_paid: expense gone, bill unpaid (expenses|paid)', '0|false', coalesce(v, 'NULL')));

    -- ---- 13c. Receipt scanning (0010) -----------------------------------
    -- Deterjan ₺129,90 (temizlik) + Süt ₺38,50 (market), ₺5,00 receipt-wide
    -- discount: the expense is ₺163,40 under Temizlik (the dearer item).
    v_items := jsonb_build_array(
      jsonb_build_object('position', 1, 'name', 'Süt 1L', 'normalized_name', 'sut 1l',
                         'quantity', 1, 'total_kurus', 3850, 'category_key', 'market', 'is_shared', false),
      jsonb_build_object('position', 2, 'name', 'Deterjan 3kg', 'normalized_name', 'deterjan 3kg',
                         'quantity', null, 'total_kurus', 12990, 'category_key', 'temizlik', 'is_shared', false));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_e2 := public.save_receipt(v_r2, 'TEST ŞOK Market', 'ŞOK', now(), 16340, 500,
                                  v_a::text || '/' || v_r2::text || '.jpg', 'test-model', v_items);
      select e.amount_kurus::text || '|' || e.source::text || '|' || c.key || '|'
          || (select count(*) from public.receipt_items i where i.receipt_id = v_r2)::text || '|'
          || (select r.discount_kurus::text from public.receipts r where r.id = v_r2)
      into v
      from public.expenses e
      join public.categories c on c.id = e.category_id
      where e.id = v_e2 and e.receipt_id = v_r2;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'save_receipt: one expense = items − discount, top item''s category (amount|source|category|items|discount)',
      '16340|receipt|temizlik|2|500', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := (public.save_receipt(v_r2, 'TEST ŞOK Market', 'ŞOK', now(), 16340, 500,
                                v_a::text || '/' || v_r2::text || '.jpg', 'test-model', v_items) = v_e2)::text
        || '|' || (select count(*) from public.expenses where receipt_id = v_r2)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'save_receipt again (retry): same expense, nothing added (same|expenses)', 'true|1', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_receipt(gen_random_uuid(), 'TEST', null, now(), 3850, 0, null, null,
        jsonb_build_array(jsonb_build_object('position', 1, 'name', 'Süt', 'total_kurus', 3850,
                                             'category_key', 'market', 'is_shared', true)));
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      '"Ortak" items without a group are refused', 'error: shared_items_need_group', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_receipt(gen_random_uuid(), 'TEST', null, now(), 3850, 0,
                                  v_b::text || '/x.jpg', null, v_items);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A receipt cannot point at a photo in B''s folder', 'error: image_not_in_own_folder', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := coalesce((public.save_receipt(v_r2, 'TEST hack', null, now(), 100, 0, null, null, v_items))::text, 'null');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot reuse A''s receipt id', 'error: duplicate key', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_scans_b := public.receipt_scans_today();
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      v_scans_a := public.receipt_scans_today();
      perform public.claim_receipt_scan(v_a::text || '/' || v_r2::text || '.jpg', 'test-model', 200);
      v := (public.receipt_scans_today() - v_scans_a)::text;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      v := v || '|' || (public.receipt_scans_today() - v_scans_b)::text
        || '|' || (select count(*) from public.receipt_scans where user_id = v_a)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Scan log: A''s scan adds 1 to A''s count today, 0 to B''s, and B sees none of A''s (A +|B +|B sees A''s)',
      '1|0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      delete from public.receipt_scans where user_id = v_a;
      get diagnostics v_rows = row_count;
      v := v_rows::text || '|' || (public.receipt_scans_today() - v_scans_a)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A cannot delete own scans to reset the daily limit (deleted|added today)', '0|1', coalesce(v, 'NULL')));

    -- ---- 13d. Groups app flows (0011) ----------------------------------
    -- A second group "TEST Ev 2" with A (owner) and B.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_g2 := public.create_group('TEST Ev 2');
      select g.invite_code into v_code2 from public.groups g where g.id = v_g2;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      v := case when public.join_group(v_code2) = v_g2 then 'ok' else 'join failed' end;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Setup: A creates "TEST Ev 2", B joins', 'ok', coalesce(v, 'NULL')));

    -- Süt ₺38,50 is "Ben"; Deterjan ₺129,90 and Ekmek ₺10,00 are "Ortak";
    -- ₺5,00 receipt-wide discount. Discount split: Ben 500*3850/17840 = 107,
    -- Ortak 392, leftover 1 to the larger side (Ortak) -> 393.
    -- Ben expense 3850 - 107 = 3743; group expense 13990 - 393 = 13597,
    -- under Temizlik (the dearer Ortak item), split A 6799 / B 6798.
    v_items2 := jsonb_build_array(
      jsonb_build_object('position', 1, 'name', 'Süt 1L', 'total_kurus', 3850,
                         'category_key', 'market', 'is_shared', false),
      jsonb_build_object('position', 2, 'name', 'Deterjan 3kg', 'total_kurus', 12990,
                         'category_key', 'temizlik', 'is_shared', true),
      jsonb_build_object('position', 3, 'name', 'Ekmek', 'total_kurus', 1000,
                         'category_key', 'market', 'is_shared', true));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_e3 := public.save_receipt(v_r3, 'TEST Migros', 'MİGR', now(), 17340, 500,
                                  null, 'test-model', v_items2, v_g2);
      select (select e.amount_kurus::text from public.expenses e
              where e.id = v_e3 and e.group_id is null) || '|'
          || (select e.amount_kurus::text || '|' || c.key
              from public.expenses e join public.categories c on c.id = e.category_id
              where e.receipt_id = v_r3 and e.group_id = v_g2) || '|'
          || (select string_agg(x.who || ':' || x.share, ', ' order by x.who)
              from (select case s.user_id when v_a then 'A' when v_b then 'B' else '?' end as who,
                           s.share_kurus as share
                    from public.expense_shares s
                    join public.expenses e on e.id = s.expense_id
                    where e.receipt_id = v_r3 and e.group_id = v_g2) x) || '|'
          || (select count(*) from public.receipt_items i
              where i.receipt_id = v_r3 and i.is_shared)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'save_receipt with Ortak items: personal + group expense in one go (mine|group|category|shares|shared items)',
      '3743|13597|temizlik|A:6799, B:6798|2', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := (public.save_receipt(v_r3, 'TEST Migros', 'MİGR', now(), 17340, 500,
                                null, 'test-model', v_items2, v_g2) = v_e3)::text
        || '|' || (select count(*) from public.expenses where receipt_id = v_r3)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'save_receipt with Ortak items again (retry): same expense, still two (same|expenses)',
      'true|2', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      -- Two statements: one statement doesn't see rows its own function call
      -- inserted (it reads from a snapshot taken when it started).
      v_e4 := public.save_receipt(v_r4, 'TEST BİM', 'BİM', now(), 2000, 0, null, null,
                jsonb_build_array(jsonb_build_object('position', 1, 'name', 'Deterjan',
                  'total_kurus', 2000, 'category_key', 'temizlik', 'is_shared', true)),
                v_g2);
      v := (select e.group_id = v_g2 from public.expenses e where e.id = v_e4)::text
        || '|' || (select count(*) from public.expenses
                   where receipt_id = v_r4 and group_id is null)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Only Ortak items: returns the group expense, no personal one (group|personal)',
      'true|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_receipt(gen_random_uuid(), 'TEST', null, now(), 1000, 0, null, null,
        jsonb_build_array(jsonb_build_object('position', 1, 'name', 'Ekmek', 'total_kurus', 1000,
                                             'category_key', 'market', 'is_shared', true)),
        v_g2);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'C (not in the group) cannot put Ortak items into it', 'error: not_a_member', coalesce(v, 'NULL')));

    -- A group bill: A adds it, B pays it.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, group_id, type, amount_kurus, due_date)
      values (v_a, v_g2, 'internet', 30000, current_date)
      returning id into v_bill2;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.mark_bill_paid(v_bill2, 'İnternet faturası', null);
      perform public.mark_bill_paid(v_bill2, 'İnternet faturası', null); -- second tap
      select (select case e.user_id when v_a then 'A' when v_b then 'B' else '?' end
              from public.expenses e where e.bill_id = v_bill2 and e.group_id = v_g2) || '|'
          || (select count(*) from public.expense_shares s
              join public.expenses e on e.id = s.expense_id where e.bill_id = v_bill2)::text || '|'
          || (select count(*) from public.expenses where bill_id = v_bill2)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B pays a group bill: group expense paid by B, split in 2, once (payer|shares|expenses)',
      'B|2|1', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.undo_bill_paid(v_bill2);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A cannot undo the group bill B paid', 'error: only_payer_can_undo', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.undo_bill_paid(v_bill2);
      select (select count(*) from public.expenses where bill_id = v_bill2)::text || '|'
          || (select (paid_at is not null)::text from public.bills where id = v_bill2)
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B undoes it: expense gone, bill unpaid (expenses|paid)', '0|false', coalesce(v, 'NULL')));

    -- B owes A for the receipts (6798 + 1000).
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.leave_group(v_g2);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot leave while owing', 'error: settle_before_leaving', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.remove_member(v_g2, v_b);
      select string_agg(x.who || ':' || x.state, ', ' order by x.who) into v
      from (
        select case p.user_id when v_a then 'A' when v_b then 'B' else '?' end as who,
               case when p.left_at is null then 'here' else 'left' end as state
        from public.group_member_profiles(v_g2) p
      ) x;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Owner A removes B; A still sees B''s name, as left', 'A:here, B:left', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select -gb.net_kurus into v_rows
      from public.group_balances gb where gb.group_id = v_g2 and gb.user_id = v_b;
      perform public.set_line_paid(v_g2, v_b, l.line_key, true)
      from public.group_ledger(v_g2, v_b) l
      where l.kind <> 'payment' and l.creditor_id = v_a and not l.paid;
      select v_rows::text || '|' || gb.net_kurus::text into v
      from public.group_balances gb where gb.group_id = v_g2 and gb.user_id = v_b;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A marks the removed B''s debt paid (paid|B''s balance)',
      '7798|0', coalesce(v, 'NULL')));

    -- ---- 13e. Shared recurring expenses (0012) -------------------------
    -- "TEST Ev 3": A (owner) and B; C joins later.
    begin
      reset role;
      select id into v_rent from public.categories where key = 'kira';
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_g3 := public.create_group('TEST Ev 3');
      select g.invite_code into v_code3 from public.groups g where g.id = v_g3;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      v := case when public.join_group(v_code3) = v_g3 and v_rent is not null then 'ok' else 'setup failed' end;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Setup: A creates "TEST Ev 3", B joins', 'ok', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.recurring_expenses (user_id, group_id, payer_id, title, amount_kurus, day_of_month, category_id)
      values (v_b, v_g3, v_b, 'TEST Kira', 9000, 1, v_rent);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Member B cannot create a shared recurring item', 'error: row-level security', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.recurring_expenses (user_id, group_id, payer_id, title, amount_kurus, day_of_month, category_id)
      values (v_a, v_g3, v_b, 'TEST Kira', 9000, 1, v_rent)
      returning id into v_rec;
      v := case when v_rec is not null then 'ok' else 'not created' end;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Owner A creates rent ₺90 on day 1, paid by B', 'ok', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.recurring_expenses (user_id, group_id, payer_id, title, amount_kurus, day_of_month, category_id)
      values (v_a, v_g3, v_c, 'TEST Aidat', 5000, 1, v_rent);
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A cannot choose C (not a member) as payer', 'error: row-level security', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v from public.recurring_expenses where group_id = v_g3;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Non-member C cannot see the group''s recurring items', '0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text || '|'
          || coalesce(max(case re.payer_id when v_a then 'A' when v_b then 'B' else '?' end), '-')
      into v
      from public.recurring_expenses re where re.group_id = v_g3;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Member B sees the item and its payer (count|payer)', '1|B', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.recurring_expenses
      set amount_kurus = 1, payer_id = v_a, is_active = false
      where id = v_rec;
      get diagnostics v_rows = row_count;
      select v_rows::text || '|' || re.amount_kurus::text || '|'
          || case re.payer_id when v_a then 'A' when v_b then 'B' else '?' end || '|'
          || re.is_active::text
      into v
      from public.recurring_expenses re where re.id = v_rec;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Member B cannot edit, change the payer or stop it (rows|amount|payer|active)',
      '0|9000|B|true', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.recurring_expenses set amount_kurus = 10000 where id = v_rec;
      select re.amount_kurus::text into v from public.recurring_expenses re where re.id = v_rec;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Owner A changes the amount to ₺100', '10000', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.recurring_expenses set group_id = v_g2 where id = v_rec;
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Owner A cannot move the item to another group', 'error: recurring_owner_cannot_change', coalesce(v, 'NULL')));

    -- C joins, then records the month: one expense paid by B, split 3 ways
    -- with the leftover kuruş to B.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.join_group(v_code3);
      -- Record first, then read in a separate statement (see check above).
      v_rows := public.record_group_recurring();
      v := v_rows::text || '|'
        || (select case e.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end
                   || '|' || e.amount_kurus::text
            from public.expenses e where e.recurring_id = v_rec) || '|'
        || (select string_agg(x.who || ':' || x.share, ', ' order by x.who)
            from (select case s.user_id when v_a then 'A' when v_b then 'B' when v_c then 'C' else '?' end as who,
                         s.share_kurus as share
                  from public.expense_shares s
                  join public.expenses e on e.id = s.expense_id
                  where e.recurring_id = v_rec) x);
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'C joins and records the month: paid by B, split among 3 (recorded|payer|amount|shares)',
      '1|B|10000|A:3333, B:3334, C:3333', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_rows := public.record_group_recurring();
      v := v_rows::text || '|'
        || (select count(*) from public.expenses e where e.recurring_id = v_rec)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A records again: nothing new (recorded|expenses)', '0|1', coalesce(v, 'NULL')));

    -- A second item paid by C; A removes C, so it must not be recorded.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.recurring_expenses (user_id, group_id, payer_id, title, amount_kurus, day_of_month, category_id)
      values (v_a, v_g3, v_c, 'TEST Aidat', 5000, 1, v_rent)
      returning id into v_rec2;
      perform public.remove_member(v_g3, v_c);
      v_rows := public.record_group_recurring();
      v := v_rows::text || '|'
        || (select count(*) from public.expenses e where e.recurring_id = v_rec2)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Payer C removed: their item is not recorded (recorded|expenses)', '0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.recurring_expenses set payer_id = v_c, amount_kurus = 6000 where id = v_rec2;
      v := 'no error';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Owner A cannot keep or choose a payer who left', 'error: row-level security', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.recurring_expenses set is_active = false where id = v_rec2;
      select re.is_active::text into v from public.recurring_expenses re where re.id = v_rec2;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Owner A can stop it although its payer left (active)', 'false', coalesce(v, 'NULL')));

    -- ---- 13f. Item-level category totals (0013) -------------------------
    -- monthly_category_totals splits a receipt by its items' categories;
    -- the discount comes off the largest category. Each check reads the
    -- totals before and after, in separate statements.
    begin
      reset role;
      select id into v_temizlik from public.categories where key = 'temizlik';
      select id into v_ulasim from public.categories where key = 'ulasim';
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select coalesce(sum(t.total_kurus) filter (where t.category_id = v_market), 0),
             coalesce(sum(t.total_kurus) filter (where t.category_id = v_temizlik), 0)
      into v_m0, v_t0
      from public.monthly_category_totals t where t.month = v_month;
      -- Market 100 + 50, Temizlik 80, discount 30 → expense 200.
      perform public.save_receipt(v_r5, 'TEST Market', null, now(), 20000, 3000, null, null,
        jsonb_build_array(
          jsonb_build_object('position', 1, 'name', 'Peynir', 'total_kurus', 10000,
                             'category_key', 'market', 'is_shared', false),
          jsonb_build_object('position', 2, 'name', 'Süt', 'total_kurus', 5000,
                             'category_key', 'market', 'is_shared', false),
          jsonb_build_object('position', 3, 'name', 'Deterjan', 'total_kurus', 8000,
                             'category_key', 'temizlik', 'is_shared', false)),
        null);
      select (coalesce(sum(t.total_kurus) filter (where t.category_id = v_market), 0) - v_m0)::text
          || '|' || (coalesce(sum(t.total_kurus) filter (where t.category_id = v_temizlik), 0) - v_t0)::text
      into v
      from public.monthly_category_totals t where t.month = v_month;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Receipt by item categories, discount on the largest (market +|temizlik +)',
      '12000|8000', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select coalesce(sum(t.total_kurus) filter (where t.category_id = v_market), 0),
             coalesce(sum(t.total_kurus) filter (where t.category_id = v_temizlik), 0)
      into v_m0, v_t0
      from public.monthly_category_totals t where t.month = v_month;
      -- Market 30, Temizlik 20, discount 40 → expense 10: Market 0, Temizlik 10.
      perform public.save_receipt(v_r6, 'TEST Market 2', null, now(), 1000, 4000, null, null,
        jsonb_build_array(
          jsonb_build_object('position', 1, 'name', 'Ekmek', 'total_kurus', 3000,
                             'category_key', 'market', 'is_shared', false),
          jsonb_build_object('position', 2, 'name', 'Sünger', 'total_kurus', 2000,
                             'category_key', 'temizlik', 'is_shared', false)),
        null);
      select (coalesce(sum(t.total_kurus) filter (where t.category_id = v_market), 0) - v_m0)::text
          || '|' || (coalesce(sum(t.total_kurus) filter (where t.category_id = v_temizlik), 0) - v_t0)::text
      into v
      from public.monthly_category_totals t where t.month = v_month;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A discount larger than the largest category moves on to the next (market +|temizlik +)',
      '0|1000', coalesce(v, 'NULL')));

    -- "TEST Ev 3" is now A (owner) and B. A scans Ortak items: Market 60,00
    -- and Temizlik 40,01, discount 0,01 → a ₺100 group expense, ₺50 each.
    -- After the discount Market 59,99 / Temizlik 40,01; B's ₺50: 29,99 and
    -- 20,00 rounded down, the leftover 0,01 to Market → 30,00 / 20,00.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select coalesce(sum(t.total_kurus) filter (where t.category_id = v_market), 0),
             coalesce(sum(t.total_kurus) filter (where t.category_id = v_temizlik), 0)
      into v_m0, v_t0
      from public.monthly_category_totals t where t.month = v_month;
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      perform public.save_receipt(v_r7, 'TEST Ortak', null, now(), 10000, 1, null, null,
        jsonb_build_array(
          jsonb_build_object('position', 1, 'name', 'Pirinç', 'total_kurus', 6000,
                             'category_key', 'market', 'is_shared', true),
          jsonb_build_object('position', 2, 'name', 'Çamaşır suyu', 'total_kurus', 4001,
                             'category_key', 'temizlik', 'is_shared', true)),
        v_g3);
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      select (coalesce(sum(t.total_kurus) filter (where t.category_id = v_market), 0) - v_m0)::text
          || '|' || (coalesce(sum(t.total_kurus) filter (where t.category_id = v_temizlik), 0) - v_t0)::text
      into v
      from public.monthly_category_totals t where t.month = v_month;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B''s share of Ortak items by category (market +|temizlik +)',
      '3000|2000', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select coalesce(sum(t.total_kurus) filter (where t.category_id = v_ulasim), 0)
      into v_m0
      from public.monthly_category_totals t where t.month = v_month;
      insert into public.expenses (user_id, title, amount_kurus, category_id)
      values (v_a, 'TEST otobüs', 700, v_ulasim);
      select (coalesce(sum(t.total_kurus) filter (where t.category_id = v_ulasim), 0) - v_m0)::text
      into v
      from public.monthly_category_totals t where t.month = v_month;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'An expense without a receipt keeps its own category (ulasim +)', '700', coalesce(v, 'NULL')));

    -- ---- 13g. Data reset (0014) -------------------------------------------
    -- Snapshots are taken as admin (no RLS), so they count everything.
    -- A's real rows (if any) are deleted too, but the whole test is undone.
    begin
      reset role;
      select (select count(*) from public.expenses where user_id = v_b and group_id is null)::text || '|'
          || (select count(*) from public.bills where user_id = v_b and group_id is null)::text || '|'
          || (select count(*) from public.recurring_expenses where user_id = v_b and group_id is null)::text || '|'
          || (select count(*) from public.budgets where user_id = v_b)::text || '|'
          || (select count(*) from public.receipts where user_id = v_b)::text || '|'
          || (select monthly_income_kurus from public.profiles where id = v_b)::text
      into v_snap_b;
      select (select count(*) from public.expenses where group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.expense_shares s join public.expenses e on e.id = s.expense_id
              where e.group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.settlements where group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.bills where group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.recurring_expenses where group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.group_members where user_id = v_a and left_at is null)::text
      into v_snap_g;
      select count(*) into v_scans0 from public.receipt_scans where user_id = v_a;
      -- A has a personal budget limit, income and a personal bill to lose.
      with nb as (
        insert into public.budgets (user_id, limit_kurus) values (v_a, 50000) returning id
      )
      insert into public.budget_categories (budget_id, user_id, category_id)
      select nb.id, v_a, v_ulasim from nb
      on conflict do nothing;
      update public.profiles set monthly_income_kurus = 1000000 where id = v_a;

      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_photos := public.reset_personal_data();

      reset role;
      select (select count(*) from public.expenses where user_id = v_a and group_id is null)::text || '|'
          || (select count(*) from public.bills where user_id = v_a and group_id is null)::text || '|'
          || (select count(*) from public.recurring_expenses where user_id = v_a and group_id is null)::text || '|'
          || (select count(*) from public.budgets where user_id = v_a)::text || '|'
          || (select count(*) from public.receipts r where r.user_id = v_a and not exists (
                select 1 from public.expenses e where e.receipt_id = r.id and e.group_id is not null))::text || '|'
          || (select monthly_income_kurus from public.profiles where id = v_a)::text || '|'
          || (select btrim(display_name) <> '' from public.profiles where id = v_a)::text || '|'
          || ((v_a::text || '/' || v_r2::text || '.jpg') = any (v_photos))::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'reset_personal_data: A''s expenses|bills|recurring|limits|receipts|income|name kept|photo returned',
      '0|0|0|0|0|0|true|true', coalesce(v, 'NULL')));

    begin
      reset role;
      select (select count(*) from public.expenses where user_id = v_b and group_id is null)::text || '|'
          || (select count(*) from public.bills where user_id = v_b and group_id is null)::text || '|'
          || (select count(*) from public.recurring_expenses where user_id = v_b and group_id is null)::text || '|'
          || (select count(*) from public.budgets where user_id = v_b)::text || '|'
          || (select count(*) from public.receipts where user_id = v_b)::text || '|'
          || (select monthly_income_kurus from public.profiles where id = v_b)::text
      into v;
      v := (v = v_snap_b)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A''s reset leaves B''s personal data alone (unchanged)', 'true', coalesce(v, 'NULL')));

    begin
      reset role;
      select (select count(*) from public.expenses where group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.expense_shares s join public.expenses e on e.id = s.expense_id
              where e.group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.settlements where group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.bills where group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.recurring_expenses where group_id in (v_g, v_g2, v_g3))::text || '|'
          || (select count(*) from public.group_members where user_id = v_a and left_at is null)::text
      into v;
      v := (v = v_snap_g)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Group data survives reset_personal_data (expenses, shares, settlements, bills, recurring, membership)',
      'true', coalesce(v, 'NULL')));

    -- v_r3 (0011) had Ben and Ortak items with a group expense in "TEST Ev 2";
    -- v_r7 (0013) is A's Ortak receipt in "TEST Ev 3", which B is still in.
    begin
      reset role;
      select (select count(*) from public.receipt_items where receipt_id = v_r3 and not is_shared)::text || '|'
          || (select count(*) from public.receipt_items where receipt_id = v_r3 and is_shared)::text || '|'
          || (select (r.total_kurus = e.amount_kurus)::text
              from public.receipts r join public.expenses e on e.receipt_id = r.id and e.group_id = v_g2
              where r.id = v_r3)
      into v;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := v || '|' || (select count(*) from public.receipts where id = v_r7)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A receipt linked to a group expense is kept, Ortak side only (Ben items|Ortak items|total = group amount|B reads)',
      '0|2|true|1',
      coalesce(v, 'NULL')));

    begin
      reset role;
      select ((select count(*) from public.receipt_scans where user_id = v_a) = v_scans0)::text into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'The reset keeps receipt_scans (daily limit)', 'true', coalesce(v, 'NULL')));

    -- A paid the ₺100 Ortak receipt in "TEST Ev 3": B owes A, so A's
    -- balance isn't 0 and reset_everything must refuse and change nothing.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      begin
        perform public.reset_everything();
        v := 'not refused';
      exception when others then
        get stacked diagnostics v_detail = pg_exception_detail;
        v := sqlerrm || '|' || (coalesce(v_detail, '') <> '')::text;
      end;
      reset role;
      v := v || '|' || (exists (
        select 1 from public.group_members
        where group_id = v_g3 and user_id = v_a and left_at is null))::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'reset_everything with a non-zero balance is refused (error|group named|still a member)',
      'settle_before_reset|true|true', coalesce(v, 'NULL')));

    -- C with balances of 0: earlier test groups (and any real ones) are set
    -- aside as admin first, so only two fresh groups count: "TEST Ev 4"
    -- (C owner, B member) and "TEST Ev 5" (C alone).
    begin
      reset role;
      update public.group_members set left_at = now(), role = 'member'
      where user_id = v_c and left_at is null;
      insert into public.expenses (user_id, title, amount_kurus, category_id)
      values (v_c, 'TEST C kişisel', 500, v_market);

      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_g4 := public.create_group('TEST Ev 4');
      v_g5 := public.create_group('TEST Ev 5');
      select invite_code into v_code4 from public.groups where id = v_g4;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.join_group(v_code4);

      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      perform public.reset_everything();

      reset role;
      select (select count(*) from public.group_members where user_id = v_c and left_at is null)::text || '|'
          || (select role::text from public.group_members where group_id = v_g4 and user_id = v_b) || '|'
          || (select closed_at is not null from public.groups where id = v_g5)::text || '|'
          || (select count(*) from public.expenses where user_id = v_c and group_id is null)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'reset_everything with balances of 0 (C''s groups|new owner|last member closed|personal expenses)',
      '0|owner|true|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', '{"role": "anon"}', true);
      set local role anon;
      perform public.reset_personal_data();
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'anon can''t run the reset functions', 'error: permission denied', coalesce(v, 'NULL')));

    -- ---- 13h. Scanned bills (0015) -----------------------------------------
    -- "TEST Ev 3" is still A (owner) and B.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, group_id, type, amount_kurus, due_date,
                                company, period_month, image_path)
      values (v_a, v_g3, 'telefon', 41230, current_date + 10,
              'Turkcell', date '2026-11-01', v_a::text || '/' || gen_random_uuid()::text || '.jpg')
      returning id into v_bill3;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      select b.type::text || '|' || b.company || '|' || b.period_month::text into v
      from public.bills b where b.id = v_bill3;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A saves a scanned Telefon group bill; B reads its company and period (type|company|period)',
      'telefon|Turkcell|2026-11-01', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, type, amount_kurus, due_date, image_path)
      values (v_a, 'elektrik', 1000, current_date, v_b::text || '/stolen.jpg');
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A bill photo outside the creator''s folder is refused', 'error: bills_image_in_own_folder', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, type, amount_kurus, due_date, period_month)
      values (v_a, 'elektrik', 1000, current_date, date '2026-11-15');
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A bill period that isn''t the 1st of the month is refused', 'error: bills_period_first_day', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, type, amount_kurus, due_date, company)
      values (v_a, 'su', 1000, current_date, 'İSKİ 1234567890');
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A company with a long number in it (an abone/ID no) is refused', 'error: bills_company_clean', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.bills set company = 'Başka' where id = v_bill3;
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B can''t change the company of A''s group bill', 'error: only_creator_can_edit_bill', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, type, amount_kurus, due_date, image_path)
      values (v_a, 'elektrik', 1000, current_date, v_a::text || '/bill-photo-test.jpg');
      v_photos := public.reset_personal_data();
      v := ((v_a::text || '/bill-photo-test.jpg') = any (v_photos))::text;
      -- The group bill (and its photo path) stays.
      reset role;
      v := v || '|' || (select count(*) from public.bills where id = v_bill3)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'reset_personal_data returns a personal bill''s photo; the group bill stays (photo returned|group bill)',
      'true|1', coalesce(v, 'NULL')));

    -- ---- 13i. AI monthly report (0016) ---------------------------------------
    -- Real runs may exist today, so A's are removed first (undone at the end).
    begin
      reset role;
      delete from public.ai_report_runs where user_id = v_a;
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.claim_ai_report_run(date '2026-11-01');
      perform public.save_ai_report(date '2026-11-01', jsonb_build_array(
        jsonb_build_object('kind', 'trend', 'title', 'Test.', 'text', 'Bir.'),
        jsonb_build_object('kind', 'saving', 'title', 'Test.', 'text', 'İki.')));
      v := (select count(*) from public.ai_insights
            where user_id = v_a and month = date '2026-11-01')::text;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      v := v || '|' || (select count(*) from public.ai_insights where user_id = v_a)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A saves a 2-card report; B reads none of A''s cards (A sees|B sees)', '2|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.ai_insights (user_id, month, kind, position, text)
      values (v_a, date '2026-10-01', 'trend', 0, 'Kendi yazdığım.');
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A can''t insert AI cards directly (only through save_ai_report)', 'error: row-level security', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      -- The first check used 1 of today's 3.
      perform public.claim_ai_report_run(date '2026-11-01');
      perform public.claim_ai_report_run(date '2026-11-01');
      perform public.claim_ai_report_run(date '2026-11-01');
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'The 4th AI report of the day is refused', 'error: ai_report_daily_limit', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      begin
        perform public.claim_ai_report_run(
          (date_trunc('month', now() at time zone 'Europe/Istanbul') + interval '1 month')::date);
        v := 'allowed';
      exception when others then v := sqlerrm;
      end;
      begin
        perform public.claim_ai_report_run(date '2026-11-15');
        v := v || '|allowed';
      exception when others then v := v || '|' || sqlerrm;
      end;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'An AI report for a future month or a day other than the 1st is refused (future|15th)',
      'bad_month|bad_month', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_ai_report(date '2020-01-01', jsonb_build_array(
        jsonb_build_object('kind', 'trend', 'title', 'Test.', 'text', 'Bir.')));
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Saving an AI report without a counted run is refused', 'error: ai_report_not_claimed', coalesce(v, 'NULL')));

    begin
      set local role anon;
      perform public.claim_ai_report_run(date '2026-11-01');
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'anon can''t start an AI report', 'error: permission denied', coalesce(v, 'NULL')));

    -- ---- 13j. Bank SMS suggestions (0017) ------------------------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bank_transactions (user_id, bank_name, merchant_raw, amount_kurus,
                                            occurred_at, fingerprint, kind)
      values (v_a, 'Ziraat Bankası', 'TEST KENT KART', 10500, now(),
              'ziraat|online_otp|TEST KENT KART|10500|test', 'online_otp')
      returning id into v_btx;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      v := (select count(*) from public.bank_transactions where id = v_btx)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B can''t read A''s bank transaction', '0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bank_transactions (user_id, bank_name, merchant_raw, amount_kurus,
                                            occurred_at, fingerprint, kind)
      values (v_a, 'Ziraat Bankası', 'TEST KENT KART', 10500, now(),
              'ziraat|online_otp|TEST KENT KART|10500|test', 'online_otp');
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'The same SMS (fingerprint) twice is refused', 'error: bank_transactions_fingerprint_unique', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bank_transactions (user_id, bank_name, merchant_raw, amount_kurus,
                                            occurred_at, fingerprint)
      values (v_a, 'Banka', 'MARKET 5412345678901234', 1000, now(), 'test|card');
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A merchant with a long number (a card / account no) is refused', 'error: bank_transactions_merchant_clean', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_btx_e := public.save_bank_expense(v_btx, 'TEST Kent Kart', v_market);
      select e.source::text || '|' || e.amount_kurus::text || '|' || t.status::text into v
      from public.bank_transactions t
      join public.expenses e on e.id = t.expense_id
      where t.id = v_btx and t.expense_id = v_btx_e;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'save_bank_expense makes a bank expense and links it (source|amount|status)',
      'bank|10500|added', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := (public.save_bank_expense(v_btx, 'TEST Kent Kart', v_market) = v_btx_e)::text;
      v := v || '|' || (select count(*) from public.expenses
                        where user_id = v_a and title = 'TEST Kent Kart')::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Saving the same bank transaction again returns the same expense (same|expenses)',
      'true|1', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_bank_expense(v_btx, 'Çalıntı', v_market);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B can''t save A''s bank transaction', 'error: bank_tx_not_found', coalesce(v, 'NULL')));

    -- ---- 13k. Deleting expenses + AI report refunds (0018) ------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.expenses (user_id, title, amount_kurus, category_id)
      values (v_a, 'TEST silinecek', 1500, v_market)
      returning id into v_del;
      -- Two statements: one statement keeps its starting snapshot, so it
      -- would still see the row its own delete_expense call removed.
      v := coalesce(public.delete_expense(v_del), 'null');
      v := v || '|' || (select count(*) from public.expenses where id = v_del)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A deletes a personal expense with delete_expense (photo|left)', 'null|0', coalesce(v, 'NULL')));

    -- "TEST Ev 6": A (owner) and B; A pays a ₺100 group expense.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_g6 := public.create_group('TEST Ev 6');
      select g.invite_code into v_code6 from public.groups g where g.id = v_g6;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.join_group(v_code6);
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      v_e6 := public.add_group_expense(v_g6, 'TEST ortak silme', 10000, v_market);
      v := case when v_e6 is not null then 'ok' else 'setup failed' end;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Setup: A creates "TEST Ev 6", B joins, A pays a group expense', 'ok', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.delete_expense(v_e6);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B can''t delete A''s group expense (delete_expense)', 'error: not_expense_payer', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      delete from public.expenses where id = v_e6;
      get diagnostics v_rows = row_count;
      reset role;
      v := v_rows::text || '|' || (select count(*) from public.expenses where id = v_e6)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B can''t delete A''s group expense directly either (deleted|still there)', '0|1', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.delete_expense(v_e6);
      reset role;
      v := (select count(*) from public.expenses where id = v_e6)::text || '|'
        || (select count(*) from public.expense_shares where expense_id = v_e6)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A (the payer) deletes the group expense; its shares go too (expense|shares)', '0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, type, amount_kurus, due_date)
      values (v_a, 'su', 9000, current_date)
      returning id into v_bill4;
      perform public.mark_bill_paid(v_bill4, 'TEST Su faturası', 'Su');
      perform public.delete_expense((select id from public.expenses where bill_id = v_bill4));
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A paid bill''s expense can''t be deleted (Geri al instead)', 'error: bill_expense_use_undo', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.recurring_expenses (user_id, title, amount_kurus, day_of_month, category_id)
      values (v_a, 'TEST Spor salonu', 30000, 1, v_market)
      returning id into v_rec3;
      insert into public.expenses (user_id, title, amount_kurus, category_id, recurring_id, recurring_month)
      values (v_a, 'TEST Spor salonu', 30000, v_market, v_rec3, v_month)
      returning id into v_del;
      perform public.delete_expense(v_del);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A recurring item''s expense can''t be deleted', 'error: recurring_expense_cannot_delete', coalesce(v, 'NULL')));

    -- The 0011 receipt again (Süt Ben; Deterjan + Ekmek Ortak; ₺5 discount),
    -- now in "TEST Ev 6". Deleting the personal side keeps the Ortak side.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_del := public.save_receipt(v_r8, 'TEST Migros', 'MİGR', now(), 17340, 500,
                                   v_a::text || '/' || v_r8::text || '.jpg', 'test-model', v_items2, v_g6);
      v := coalesce(public.delete_expense(v_del), 'null');
      v := v || '|' || (select count(*) from public.receipt_items where receipt_id = v_r8 and not is_shared)::text
        || '|' || (select count(*) from public.receipt_items where receipt_id = v_r8 and is_shared)::text
        || '|' || (select r.total_kurus::text || '/' || r.discount_kurus::text
                   from public.receipts r where r.id = v_r8)
        || '|' || (select count(*) from public.expenses where receipt_id = v_r8 and group_id = v_g6)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Deleting the Ben side of a Ben + Ortak receipt keeps the Ortak side (photo|Ben items|Ortak items|total/discount|group expense)',
      'null|0|2|13597/393|1', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_del := public.save_receipt(v_r9, 'TEST A101', null, now(), 2500, 0,
                 v_a::text || '/' || v_r9::text || '.jpg', 'test-model',
                 jsonb_build_array(jsonb_build_object('position', 1, 'name', 'Peynir',
                   'total_kurus', 2500, 'category_key', 'market', 'is_shared', false)),
                 null);
      v := (public.delete_expense(v_del) = v_a::text || '/' || v_r9::text || '.jpg')::text;
      reset role;
      v := v || '|' || (select count(*) from public.receipts where id = v_r9)::text
        || '|' || (select count(*) from public.receipt_items where receipt_id = v_r9)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Deleting a personal-only receipt expense deletes the receipt and returns its photo (photo|receipt|items)',
      'true|0|0', coalesce(v, 'NULL')));

    begin
      set local role anon;
      perform public.delete_expense(gen_random_uuid());
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'anon can''t delete expenses', 'error: permission denied', coalesce(v, 'NULL')));

    -- AI refunds. A has 1 counted run today (13i, saved for November).
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.claim_ai_report_run(date '2026-10-01');
      perform public.claim_ai_report_run(date '2026-10-01');
      v := public.refund_ai_report_run(date '2026-10-01')::text;
      perform public.claim_ai_report_run(date '2026-10-01');
      v := v || '|allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A failed AI report is refunded, so a 4th try today is allowed (refunded|4th)', 'true|allowed', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := public.refund_ai_report_run(date '2026-11-01')::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A saved (successful) AI report can''t be refunded', 'false', coalesce(v, 'NULL')));

    -- A now has 3 counted + 1 refunded. Refund-and-retry stops at 6 attempts.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.refund_ai_report_run(date '2026-10-01');
      perform public.claim_ai_report_run(date '2026-10-01');   -- 5th attempt
      perform public.refund_ai_report_run(date '2026-10-01');
      perform public.claim_ai_report_run(date '2026-10-01');   -- 6th attempt
      perform public.refund_ai_report_run(date '2026-10-01');
      perform public.claim_ai_report_run(date '2026-10-01');   -- 7th: refused
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'At most 6 AI report attempts a day, even when they are refunded', 'error: ai_report_daily_limit', coalesce(v, 'NULL')));

    begin
      reset role;
      delete from public.ai_report_runs where user_id = v_b;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.claim_ai_report_run(date '2026-09-01');
      if not public.refund_ai_report_run(date '2026-09-01') then
        raise exception 'refund failed';
      end if;
      perform public.save_ai_report(date '2026-09-01', jsonb_build_array(
        jsonb_build_object('kind', 'trend', 'title', 'Test.', 'text', 'Bir.')));
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A refunded run can''t be used to save a report', 'error: ai_report_not_claimed', coalesce(v, 'NULL')));

    -- ---- 13l. Split between chosen members (0019) ---------------------------
    -- "TEST Ev 7": A, B, C. A's receipt (March 2020, discount ₺3):
    --   Şampuan 40,00 for B · Pizza 30,01 for A+B · Deterjan 30,00 Ortak ·
    --   Ekmek 10,00 Ben. Ben 973; group 9728 → A 2434, B 6322, C 972.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_g7 := public.create_group('TEST Ev 7');
      select g.invite_code into v_code7 from public.groups g where g.id = v_g7;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.join_group(v_code7);
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      perform public.join_group(v_code7);
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      perform public.save_receipt(v_r10, 'TEST Kişi', null, '2020-03-15 12:00+03', 10701, 300, null, null,
        jsonb_build_array(
          jsonb_build_object('position', 1, 'name', 'Şampuan', 'total_kurus', 4000,
                             'category_key', 'kisiselBakim', 'is_shared', true,
                             'shared_with', jsonb_build_array(v_b)),
          jsonb_build_object('position', 2, 'name', 'Pizza', 'total_kurus', 3001,
                             'category_key', 'yemeIcme', 'is_shared', true,
                             'shared_with', jsonb_build_array(v_a, v_b)),
          jsonb_build_object('position', 3, 'name', 'Deterjan', 'total_kurus', 3000,
                             'category_key', 'temizlik', 'is_shared', true),
          jsonb_build_object('position', 4, 'name', 'Ekmek', 'total_kurus', 1000,
                             'category_key', 'market', 'is_shared', false)),
        v_g7);
      select e.id into v_e7 from public.expenses e where e.receipt_id = v_r10 and e.group_id is not null;
      select (select e.amount_kurus from public.expenses e where e.receipt_id = v_r10 and e.group_id is null)::text
          || '|' || (select e.amount_kurus from public.expenses e where e.id = v_e7)::text
          || '|' || (select s.share_kurus from public.expense_shares s where s.expense_id = v_e7 and s.user_id = v_a)::text
          || '|' || (select s.share_kurus from public.expense_shares s where s.expense_id = v_e7 and s.user_id = v_b)::text
          || '|' || (select s.share_kurus from public.expense_shares s where s.expense_id = v_e7 and s.user_id = v_c)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Kişi… receipt: Ben|group|A|B|C shares (discount split per item)', '973|9728|2434|6322|972', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_receipt(v_r11, 'TEST Kişi 2', null, now(), 1000, 0, null, null,
        jsonb_build_array(
          jsonb_build_object('position', 1, 'name', 'Kalem', 'total_kurus', 1000,
                             'category_key', 'diger', 'is_shared', true,
                             'shared_with', jsonb_build_array(gen_random_uuid()))),
        v_g7);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A can''t pick a non-member for a Kişi… item', 'error: member_not_in_group', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.add_group_expense_shares(v_g7, 'TEST yanlış', 1000, v_market,
        jsonb_build_object(v_a::text, 500, v_b::text, 400));
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Custom shares must add up to the amount', 'error: shares_must_sum_to_amount', coalesce(v, 'NULL')));

    -- Gider Ekle "Kişiye özel": ₺10,01 for A + B (leftover to A, C 0).
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_del := public.add_group_expense_shares(v_g7, 'TEST kişiye özel', 1001, v_market,
        jsonb_build_object(v_a::text, 501, v_b::text, 500));
      select string_agg(s.share_kurus::text, '|' order by
               case s.user_id when v_a then 1 when v_b then 2 else 3 end)
      into v
      from public.expense_shares s where s.expense_id = v_del;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Kişiye özel expense: A|B|C shares', '501|500|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select string_agg(c.key || ':' || t.total_kurus, ',' order by c.key collate "C") into v
      from public.monthly_category_totals t
      join public.categories c on c.id = t.category_id
      where t.month = '2020-03-01';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B''s budget counts only the items B is on', 'kisiselBakim:3822,temizlik:1000,yemeIcme:1500', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select string_agg(c.key || ':' || t.total_kurus, ',' order by c.key collate "C") into v
      from public.monthly_category_totals t
      join public.categories c on c.id = t.category_id
      where t.month = '2020-03-01';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'C''s budget: only the Ortak item', 'temizlik:972', coalesce(v, 'NULL')));

    -- ---- 13m. Custom categories + combined limits (0020) ---------------------
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_cat := public.save_category(null, '  TEST Kırtasiye ', 'school_outlined', 'kira');
      select c.name || '|' || c.icon || '|' || c.color || '|' || (c.user_id = v_a)::text into v
      from public.categories c where c.id = v_cat;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A creates a custom category (save_category, name trimmed)',
      'TEST Kırtasiye|school_outlined|kira|true', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v from public.categories where id = v_cat;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot read A''s custom category', '0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.expenses (user_id, title, amount_kurus, category_id)
      values (v_b, 'TEST B kırtasiye', 100, v_cat);
      v := 'inserted';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot use A''s custom category in an expense', 'error: row-level security', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_category(null, 'test kırtasiye', 'school_outlined', 'kira');
      v := 'saved';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A''s duplicate name (other case) is refused', 'error: category_name_taken', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_category(null, 'market', 'school_outlined', 'kira');
      v := 'saved';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A built-in''s name (Market) is refused', 'error: category_name_taken', coalesce(v, 'NULL')));

    -- Built-ins: edit and delete refused, a direct update changes nothing.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      begin
        perform public.save_category(v_market, 'TEST Market', 'school_outlined', 'kira');
        v := 'saved';
      exception when others then v := sqlerrm;
      end;
      begin
        perform public.delete_category(v_market);
        v := v || '|deleted';
      exception when others then v := v || '|' || sqlerrm;
      end;
      update public.categories set name = 'TEST Market' where id = v_market;
      get diagnostics v_rows = row_count;
      v := v || '|' || v_rows::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Built-ins can''t be edited or deleted (save|delete|direct update rows)',
      'category_not_found|category_not_found|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select id into v_temizlik from public.categories where key = 'temizlik';
      v_bud := public.save_budget(null, null, 100000, array[v_cat, v_temizlik]);
      select (select count(*) from public.budget_categories where budget_id = v_bud)::text || '|'
          || (select coalesce(name, 'null') || '|' || limit_kurus from public.budgets where id = v_bud)
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A saves one limit for 2 categories (categories|name|amount)', '2|null|100000', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (select count(*) from public.budgets where id = v_bud)::text || '|'
          || (select count(*) from public.budget_categories where budget_id = v_bud)::text
      into v;
      delete from public.budgets where id = v_bud;
      get diagnostics v_rows = row_count;
      v := v || '|' || v_rows::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot read or delete A''s limit (budgets|categories|deleted)', '0|0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_budget(null, null, 1000, array[v_cat]);
      v := 'saved';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B cannot save a limit with A''s category', 'error: invalid_category', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_budget(null, null, 5000, array[v_temizlik]);
      v := 'saved';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'save_budget refuses a category already in a limit', 'error: category_already_limited', coalesce(v, 'NULL')));

    -- The database itself (no function): a second limit row for Temizlik.
    begin
      reset role;
      with nb as (
        insert into public.budgets (user_id, limit_kurus) values (v_a, 5000) returning id
      )
      insert into public.budget_categories (budget_id, user_id, category_id)
      select nb.id, v_a, v_temizlik from nb;
      v := 'inserted';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'The DB refuses a category in two limits (primary key)', 'error: duplicate key', coalesce(v, 'NULL')));

    -- A's group expense in the custom category (April 2020, ₺10 / 3):
    -- B can't read the category, so B's budget counts it as Diğer.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_e8 := public.add_group_expense(v_g7, 'TEST ortak kırtasiye', 1000, v_cat, '2020-04-15 12:00+03');
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      select string_agg(c.key || ':' || t.total_kurus, ',' order by c.key collate "C") into v
      from public.monthly_category_totals t
      join public.categories c on c.id = t.category_id
      where t.month = '2020-04-01';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B''s budget shows A''s custom category as Diğer', 'diger:333', coalesce(v, 'NULL')));

    -- delete_category: expenses (personal + group), the receipt item and the
    -- recurring item move to Diğer; the limit keeps only Temizlik.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.expenses (user_id, title, amount_kurus, category_id, spent_at)
      values (v_a, 'TEST kişisel kırtasiye', 500, v_cat, '2020-04-16 12:00+03')
      returning id into v_e9;
      insert into public.receipts (id, user_id, merchant_name, purchased_at, total_kurus)
      values (v_r12, v_a, 'TEST Kırtasiyeci', '2020-04-16 12:00+03', 500);
      reset role;   -- items are written only by save_receipt (0026)
      insert into public.receipt_items (receipt_id, position, name, total_kurus, category_id)
      values (v_r12, 0, 'TEST Defter', 500, v_cat);
      set local role authenticated;
      insert into public.recurring_expenses (user_id, title, amount_kurus, day_of_month, category_id)
      values (v_a, 'TEST Kurs', 500, 5, v_cat)
      returning id into v_rec4;

      v := public.delete_category(v_cat)::text;

      reset role;
      select id into v_diger from public.categories where key = 'diger';
      select v || '|'
          || ((select count(*) from public.expenses where category_id = v_cat)
              + (select count(*) from public.receipt_items where category_id = v_cat)
              + (select count(*) from public.recurring_expenses where category_id = v_cat)
              + (select count(*) from public.budget_categories where category_id = v_cat)
              + (select count(*) from public.categories where id = v_cat))::text || '|'
          || ((select count(*) from public.expenses where id in (v_e8, v_e9) and category_id = v_diger)
              + (select count(*) from public.receipt_items where receipt_id = v_r12 and category_id = v_diger)
              + (select count(*) from public.recurring_expenses where id = v_rec4 and category_id = v_diger))::text || '|'
          || (select string_agg(c.key, ',') from public.budget_categories bc
              join public.categories c on c.id = bc.category_id where bc.budget_id = v_bud)
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'delete_category: moved|refs left|now Diğer|limit keeps', '2|0|4|temizlik', coalesce(v, 'NULL')));

    -- ---- 13n. Reminder settings (0021) -----------------------------------
    -- A saves their own settings (the app's direct update).
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.profiles
      set reminder_days_before = 10, reminder_every_days = 2, reminder_times = '{540,1200}'
      where id = v_a;
      select reminder_days_before::text || '|' || reminder_every_days::text || '|' || reminder_times::text
      into v from public.profiles where id = v_a;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'A saves reminder settings (days|every|times)', '10|2|{540,1200}', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v from public.profiles
      where id = v_a and reminder_times is not null;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B can''t read A''s reminder settings', '0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.profiles
      set reminder_days_before = 1, reminder_every_days = 1, reminder_times = '{0}'
      where id = v_a;
      reset role;
      select reminder_days_before::text || '|' || reminder_every_days::text || '|' || reminder_times::text
      into v from public.profiles where id = v_a;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'B can''t change A''s reminder settings (A''s unchanged)', '10|2|{540,1200}', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.profiles set reminder_days_before = 15 where id = v_a;
      v := 'saved';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Reminder days before 15 is refused', 'error: profiles_reminder_days_check', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.profiles set reminder_days_before = 3, reminder_every_days = 4 where id = v_a;
      v := 'saved';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Reminder "every" above "days before" is refused', 'error: profiles_reminder_every_check', coalesce(v, 'NULL')));

    -- Empty, 4 times, a duplicate, 09:07: each must fail on its own.
    declare
      bad  text[] := array['{}', '{540,600,660,720}', '{540,540}', '{547}'];
      t    text;
      out  text[] := '{}';
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      foreach t in array bad loop
        begin
          update public.profiles set reminder_times = t::smallint[] where id = v_a;
          out := out || 'saved'::text;
        exception when check_violation then
          out := out || (case when sqlerrm like '%profiles_reminder_times_check%'
                              then 'refused' else sqlerrm end);
        end;
      end loop;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Bad reminder times refused (empty|4 times|duplicate|09:07)', 'refused|refused|refused|refused',
      coalesce(v, 'NULL')));

    -- ---- 13o. Hesap defteri (0022) ---------------------------------------
    -- "TEST Ev 8": A (owner) and B; C is an outsider. A pays "TEST Elektrik"
    -- ₺10 split equally: B owes A ₺5 (one 'all' line).
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_g8 := public.create_group('TEST Ev 8');
      select g.invite_code into v_code8 from public.groups g where g.id = v_g8;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.join_group(v_code8);
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      v_e10 := public.add_group_expense(v_g8, 'TEST Elektrik', 1000, v_market);

      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      select string_agg(l.kind || '|' || l.label || '|' || l.amount_kurus || '|'
                        || (l.creditor_id = v_a)::text || '|' || l.paid::text, ',')
      into v
      from public.group_ledger(v_g8, v_a) l;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: B sees the line with A (kind|label|amount|A is owed|paid)',
      'expense|TEST Elektrik|500|true|false', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v from public.group_ledger(v_g8, v_a);
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: an outsider sees no lines', 'error: not_a_member', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.set_line_paid(v_g8, v_a, 'e:' || v_e10 || ':all', true);
      v := 'marked';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: the debtor can''t mark their line paid', 'error: not_creditor', coalesce(v, 'NULL')));

    -- Paid: B's net 0 and A's pair balance with B 0; unpaid again: −500.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.set_line_paid(v_g8, v_b, 'e:' || v_e10 || ':all', true);
      select (select l.paid from public.group_ledger(v_g8, v_b) l)::text || '|'
          || (select gb.net_kurus from public.group_balances gb where gb.group_id = v_g8 and gb.user_id = v_b)::text || '|'
          || (select p.balance_kurus from public.my_pair_balances(v_g8) p where p.user_id = v_b)::text
      into v;
      perform public.set_line_paid(v_g8, v_b, 'e:' || v_e10 || ':all', false);
      select v || '|'
          || (select l.paid from public.group_ledger(v_g8, v_b) l)::text || '|'
          || (select gb.net_kurus from public.group_balances gb where gb.group_id = v_g8 and gb.user_id = v_b)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: the creditor marks paid then unpaid (paid|B net|pair|paid|B net)',
      'true|0|0|false|-500', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.settlements
        (group_id, from_user_id, to_user_id, amount_kurus, created_by, expense_id, line_part)
      values (v_g8, v_b, v_a, 500, v_b, v_e10, 'all');
      v := 'inserted';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: a linked settlement can''t be inserted directly', 'error: row-level security', coalesce(v, 'NULL')));

    -- B writes "Ben ona borçluyum ₺3"; A can't edit it. A's attempt has its
    -- own inner block: a PL/pgSQL exception rolls back everything done in
    -- the block that catches it, so with one block B's insert was undone
    -- too and checks 146–147 found no entry.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_le := public.save_ledger_entry(null, v_g8, v_a, false, 300, 'TEST ödünç', current_date);
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      begin
        perform public.save_ledger_entry(v_le, v_g8, v_b, true, 999, 'TEST hack', current_date);
        v := 'edited';
      exception when others then v := 'ERROR: ' || sqlerrm;
      end;
    exception when others then v := 'ERROR (B''s save): ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: only the creator edits a manual line', 'error: not_entry_creator', coalesce(v, 'NULL')));

    -- B owes A 500 (expense) + 300 (entry); B's pairs add up to B's net.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (select gb.net_kurus from public.group_balances gb where gb.group_id = v_g8 and gb.user_id = v_b)::text || '|'
          || (select sum(p.balance_kurus) from public.my_pair_balances(v_g8) p)::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: a manual line moves the balance (B net|sum of B''s pairs)', '-800|-800', coalesce(v, 'NULL')));

    -- A (owed) marks it paid; then B can neither edit nor delete it.
    declare
      out text[] := '{}';
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.set_line_paid(v_g8, v_b, 'm:' || v_le, true);
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      begin
        perform public.save_ledger_entry(v_le, v_g8, v_a, false, 100, 'TEST', current_date);
        out := out || 'edited'::text;
      exception when others then out := out || sqlerrm;
      end;
      begin
        perform public.delete_ledger_entry(v_le);
        out := out || 'deleted'::text;
      exception when others then out := out || sqlerrm;
      end;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: a paid manual line can''t be edited or deleted', 'line_paid|line_paid', coalesce(v, 'NULL')));

    -- The 0019 Kişi… receipt (TEST Ev 7): B's 3 lines (Ortak, Şampuan,
    -- Pizza) add up to B's share 6322; C has only the Ortak line, 972.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text || '|' || sum(l.amount_kurus)::text into v
      from public.group_ledger(v_g7, v_a) l where l.expense_id = v_e7;
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      select v || '|' || count(*)::text || '|' || sum(l.amount_kurus)::text into v
      from public.group_ledger(v_g7, v_a) l where l.expense_id = v_e7;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Ledger: a receipt''s lines add up to the share (B lines|sum|C lines|sum)',
      '3|6322|1|972', coalesce(v, 'NULL')));

    -- ---- 13b. Receipt paid by another member (0023) -----------------------
    -- A scans, B paid. Peynir is B's own ("Ben" = the payer's item),
    -- Deterjan Ortak (A|B|C 1000 each, leftover 1 to B), Kalem only A.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_epay := public.save_receipt(v_rpay, 'TEST Ödeyen B', null, now(), 7001, 0, null, null,
        jsonb_build_array(
          jsonb_build_object('position', 1, 'name', 'Peynir', 'total_kurus', 3000,
                             'category_key', 'market', 'is_shared', false),
          jsonb_build_object('position', 2, 'name', 'Deterjan', 'total_kurus', 3001,
                             'category_key', 'temizlik', 'is_shared', true),
          jsonb_build_object('position', 3, 'name', 'Kalem', 'total_kurus', 1000,
                             'category_key', 'diger', 'is_shared', true,
                             'shared_with', jsonb_build_array(v_a))),
        v_g7, p_paid_by => v_b);
      select (select count(*) from public.expenses e where e.receipt_id = v_rpay and e.group_id is null)::text
          || '|' || (e.user_id = v_b)::text || '|' || (e.created_by = v_a)::text
          || '|' || e.amount_kurus::text
          || '|' || (select s.share_kurus from public.expense_shares s where s.expense_id = v_epay and s.user_id = v_a)::text
          || '|' || (select s.share_kurus from public.expense_shares s where s.expense_id = v_epay and s.user_id = v_b)::text
          || '|' || (select s.share_kurus from public.expense_shares s where s.expense_id = v_epay and s.user_id = v_c)::text
      into v
      from public.expenses e where e.id = v_epay;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Receipt paid by B: one group expense, payer B, creator A (personal|payer|creator|amount|A|B|C)',
      '0|true|true|7001|2000|4001|1000', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_receipt(gen_random_uuid(), 'TEST yabancı', null, now(), 1000, 0, null, null,
        jsonb_build_array(
          jsonb_build_object('position', 1, 'name', 'Kalem', 'total_kurus', 1000,
                             'category_key', 'diger', 'is_shared', true)),
        v_g7, p_paid_by => gen_random_uuid());
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'The payer must be a current member', 'error: payer_not_in_group', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.delete_expense(v_epay);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'C (neither payer nor creator) can''t delete it', 'error: not_expense_payer', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v := coalesce(public.delete_expense(v_epay), 'null');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    begin
      select v || '|' || count(*)::text into v from public.expenses e where e.id = v_epay;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'The payer (B) deletes it; A''s receipt photo isn''t returned to B (photo|left)',
      'null|0', coalesce(v, 'NULL')));

    -- ---- 13c. Approval (0024) --------------------------------------------
    -- Group 7 (A, B, C). Balances there aren't 0 from earlier checks, so the
    -- checks compare before / after.
    begin
      reset role;
      alter table public.expenses enable trigger expense_approval_on_insert;
      alter table public.expense_shares enable trigger share_approval_on_insert;
      alter table public.ledger_entries enable trigger ledger_approval_on_write;

      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select coalesce(sum(t.total_kurus), 0) into v_apm0
      from public.monthly_category_totals t
      where t.category_id = v_market and t.month = v_month;

      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      select coalesce(sum(gb.net_kurus), 0) into v_apb0
      from public.group_balances gb where gb.group_id = v_g7 and gb.user_id = v_b;
      select coalesce(sum(pb.balance_kurus), 0) into v_apab0
      from public.my_pair_balances(v_g7) pb where pb.user_id = v_b;

      -- ₺30 split equally: A, B, C ₺10 each.
      v_ap1 := public.add_group_expense(v_g7, 'TEST onay', 3000, v_market);
      select string_agg(s.approval, '|' order by
               case s.user_id when v_a then 1 when v_b then 2 else 3 end)
          || '|' || (select e.approval from public.expenses e where e.id = v_ap1)
      into v
      from public.expense_shares s where s.expense_id = v_ap1;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: a manual group expense waits for B and C (A|B|C|expense)',
      'approved|pending|pending|approved', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select (coalesce(sum(gb.net_kurus), 0) - v_apb0)::text into v
      from public.group_balances gb where gb.group_id = v_g7 and gb.user_id = v_b;
      select v || '|' || (coalesce(sum(pb.balance_kurus), 0) - v_apab0)::text into v
      from public.my_pair_balances(v_g7) pb where pb.user_id = v_b;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      select v || '|' || (coalesce(sum(t.total_kurus), 0) - v_apm0)::text into v
      from public.monthly_category_totals t
      where t.category_id = v_market and t.month = v_month;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: a pending part counts nowhere (B net|A pair B|B market)',
      '0|0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.respond_approval('expense', v_ap1, true);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: the creator can''t approve for B or C', 'error: nothing_to_approve', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.respond_approval('expense', v_ap1, true);
      select string_agg(s.approval, '|' order by
               case s.user_id when v_b then 1 else 2 end)
      into v
      from public.expense_shares s where s.expense_id = v_ap1 and s.user_id <> v_a;
      select v || '|' || (coalesce(sum(t.total_kurus), 0) - v_apm0)::text into v
      from public.monthly_category_totals t
      where t.category_id = v_market and t.month = v_month;
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      select v || '|' || (coalesce(sum(gb.net_kurus), 0) - v_apb0)::text into v
      from public.group_balances gb where gb.group_id = v_g7 and gb.user_id = v_b;
      select v || '|' || (coalesce(sum(pb.balance_kurus), 0) - v_apab0)::text into v
      from public.my_pair_balances(v_g7) pb where pb.user_id = v_b;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: B approves only B''s part, which then counts (B|C|B market|B net|A pair B)',
      'approved|pending|1000|-1000|1000', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.respond_approval('expense', v_ap1, false, '  TEST yanlış tutar ');
      select s.approval || '|' || coalesce(s.reject_reason, 'null') into v
      from public.expense_shares s where s.expense_id = v_ap1 and s.user_id = v_c;
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      perform public.resubmit_expense(v_ap1);
      select v || '|' || s.approval into v
      from public.expense_shares s where s.expense_id = v_ap1 and s.user_id = v_c;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: C rejects with a reason; A sends it again (state|reason|after resubmit)',
      'rejected|TEST yanlış tutar|pending', coalesce(v, 'NULL')));

    -- A scans, B paid: the whole expense waits for B (0023 + 0024).
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select coalesce(sum(gb.net_kurus), 0) into v_apb0
      from public.group_balances gb where gb.group_id = v_g7 and gb.user_id = v_b;
      v_ap2 := public.save_receipt(v_aprc, 'TEST Ödeyen onay', null, now(), 3000, 0, null, null,
        jsonb_build_array(
          jsonb_build_object('position', 1, 'name', 'Su', 'total_kurus', 3000,
                             'category_key', 'market', 'is_shared', true)),
        v_g7, p_paid_by => v_b);
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      perform public.respond_approval('expense', v_ap2, true);
      select e.approval || '|' || (
               select (coalesce(sum(gb.net_kurus), 0) - v_apb0)::text
               from public.group_balances gb where gb.group_id = v_g7 and gb.user_id = v_b)
      into v
      from public.expenses e where e.id = v_ap2;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.respond_approval('expense', v_ap2, true);
      select v || '|' || e.approval || '|' || (
               select (coalesce(sum(gb.net_kurus), 0) - v_apb0)::text
               from public.group_balances gb where gb.group_id = v_g7 and gb.user_id = v_b)
      into v
      from public.expenses e where e.id = v_ap2;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: paid by B, entered by A: pending until B approves (state|B net, after B: state|B net)',
      'pending|0|approved|2000', coalesce(v, 'NULL')));

    -- B adds "A owes me ₺5"; A approves; B edits it → pending again.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select coalesce(sum(pb.balance_kurus), 0) into v_apab0
      from public.my_pair_balances(v_g7) pb where pb.user_id = v_b;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      v_aple := public.save_ledger_entry(null, v_g7, v_a, true, 500, 'TEST borç', current_date);
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      select (select le.approval from public.ledger_entries le where le.id = v_aple)
          || '|' || (coalesce(sum(pb.balance_kurus), 0) - v_apab0)::text
      into v
      from public.my_pair_balances(v_g7) pb where pb.user_id = v_b;
      perform public.respond_approval('ledger', v_aple, true);
      select v || '|' || (select le.approval from public.ledger_entries le where le.id = v_aple)
          || '|' || (coalesce(sum(pb.balance_kurus), 0) - v_apab0)::text
      into v
      from public.my_pair_balances(v_g7) pb where pb.user_id = v_b;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.save_ledger_entry(v_aple, v_g7, v_a, true, 600, 'TEST borç', current_date);
      select v || '|' || le.approval into v
      from public.ledger_entries le where le.id = v_aple;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: B''s ledger line waits for A; an edit sends it back (state|A pair B|state|A pair B|after edit)',
      'pending|0|approved|-500|pending', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.set_line_paid(v_g7, v_a, 'm:' || v_aple, true);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: a pending line can''t be marked paid', 'error: line_not_approved', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, group_id, type, amount_kurus, due_date)
      values (v_a, v_g7, 'elektrik', 3000, current_date)
      returning id into v_apbill;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.mark_bill_paid(v_apbill, 'Elektrik', null);
      select count(*) filter (where s.approval <> 'approved')::text || '|' || max(e.approval)
      into v
      from public.expenses e
      join public.expense_shares s on s.expense_id = e.id
      where e.bill_id = v_apbill;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: a group bill paid with Öde counts at once (not approved|expense)',
      '0|approved', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.expenses set approval = 'pending' where id = v_ap1;
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: the app can''t change approval directly', 'error: approval_cannot_change', coalesce(v, 'NULL')));

    -- C still has a pending part (A's resubmitted expense).
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.leave_group(v_g7);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Approval: leaving with a pending approval is refused',
      'error: pending_approvals_before_leaving', coalesce(v, 'NULL')));

    -- ---- 13d. Notification center (0025) ----------------------------------
    -- C's share of A's expense waits again (A resent it in 13c): C rejects.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.respond_approval('expense', v_ap1, false, 'TEST bildirim');
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      select count(*)::text into v
      from public.my_notifications() n
      where n.kind = 'approval_rejected' and n.expense_id = v_ap1 and n.other_id = v_c
        and n.reason = 'TEST bildirim' and n.event_at is not null;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      select v || '|' || count(*)::text into v
      from public.my_notifications() n
      where n.kind = 'approval_rejected' and n.expense_id = v_ap1;
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      select v || '|' || count(*)::text into v
      from public.my_notifications() n
      where n.kind = 'approval_rejected' and n.expense_id = v_ap1;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Notifications: a rejection reaches only its creator (A|B|C)', '1|0|0', coalesce(v, 'NULL')));

    -- B approved B's part of the same expense in 13c.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      select count(*)::text into v
      from public.my_notifications() n
      where n.kind = 'approval_approved' and n.expense_id = v_ap1 and n.other_id = v_b
        and n.event_at is not null and n.amount_kurus = 1000;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Notifications: A sees that B approved, with the time', '1', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      -- Two statements: a sub-select in the same statement as the call
      -- reads the snapshot from before the function's UPDATE (the old
      -- NULL). now() is the transaction's start, same as in the function.
      v := public.mark_notifications_seen()::text;
      select (v is not null and p.notifications_seen_at = now())::text
      into v
      from public.profiles p where p.id = v_a;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Notifications: A marks own notifications seen', 'true', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      with changed as (
        update public.profiles set notifications_seen_at = now() - interval '1 day'
        where id = v_a
        returning 1
      )
      select count(*)::text into v from changed;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Notifications: B can''t change A''s last-seen time (rows)', '0', coalesce(v, 'NULL')));

    -- ---- 13p. Security fixes (0026, docs/security-audit.md) ---------------
    -- Each case tries an attack from the audit. Approval triggers are on
    -- (13c). A new group "TEST Ev 9": A (owner), B, C, with a ₺30 electricity
    -- bill, a rent paid by A and one shopping item, all added by A.
    --
    -- Attacks that must fail one by one each get an inner block, and their
    -- results are collected in "out".
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_g9 := public.create_group('TEST Ev 9');
      select g.invite_code into v_code9 from public.groups g where g.id = v_g9;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.join_group(v_code9);
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      perform public.join_group(v_code9);
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      insert into public.bills (user_id, group_id, type, amount_kurus, due_date)
      values (v_a, v_g9, 'elektrik', 3000, current_date)
      returning id into v_sbill;
      insert into public.recurring_expenses (user_id, group_id, payer_id, title, amount_kurus, day_of_month, category_id)
      values (v_a, v_g9, v_a, 'TEST Kira 9', 9000, 1, v_rent)
      returning id into v_srec;
      insert into public.shopping_list_items (group_id, name, added_by)
      values (v_g9, 'TEST Süt', v_a)
      returning id into v_shop;

      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      begin
        insert into public.settlements (group_id, from_user_id, to_user_id, amount_kurus, created_by)
        values (v_g9, v_b, v_a, 1000, v_b);
        v := 'inserted';
      exception when others then v := 'ERROR: ' || sqlerrm;
      end;
    exception when others then v := 'SETUP FAILED: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-01: the debtor can''t record a payment themselves', 'error: row-level security', coalesce(v, 'NULL')));

    declare
      out text[] := '{}';
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      begin
        perform public.add_group_expense(v_g9, 'TEST hack', 999900, v_market, p_bill_id => v_sbill);
        out := out || 'added'::text;
      exception when others then out := out || sqlerrm;
      end;
      begin
        perform public.add_group_expense(v_g9, 'TEST hack', 999900, v_market,
                                         p_recurring_id => v_srec, p_recurring_month => v_month);
        out := out || 'added'::text;
      exception when others then out := out || sqlerrm;
      end;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-02: add_group_expense takes no bill or recurring id (bill|recurring)',
      'bill_or_recurring_not_allowed|bill_or_recurring_not_allowed', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.create_group_expense(v_g9, 'TEST hack', 999900, v_market, now(),
                                          null, null, 'manual', null, v_sbill);
      v := 'added';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-02: the app can''t call the private create_group_expense',
      'error: permission denied for function create_group_expense', coalesce(v, 'NULL')));

    -- A added the bill and pays it: like a manual expense, it waits for B
    -- and C. (A bill paid by someone else counts at once: last case of 13c.)
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_se := public.mark_bill_paid(v_sbill, 'TEST Elektrik 9', null);
      select string_agg(s.approval, '|' order by
               case s.user_id when v_a then 1 when v_b then 2 else 3 end)
      into v
      from public.expense_shares s where s.expense_id = v_se;
      select v || '|' || gb.net_kurus::text into v
      from public.group_balances gb where gb.group_id = v_g9 and gb.user_id = v_b;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      perform public.respond_approval('expense', v_se, true);
      select v || '|' || gb.net_kurus::text into v
      from public.group_balances gb where gb.group_id = v_g9 and gb.user_id = v_b;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-02: a bill paid by the person who added it waits for the others (A|B|C|B net|B net after B approves)',
      'approved|pending|pending|0|-1000', coalesce(v, 'NULL')));

    -- 0027: C rejects it. A sees the rejected row with the bill's id; B
    -- (not the payer) can't undo; A can (expense gone, bill unpaid). Then A
    -- pays again, so the cases below still have a paid bill.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.respond_approval('expense', v_se, false, 'TEST hayır');
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      select string_agg(x.approval || ':' || (x.bill_id = v_sbill)::text, ',') into v
      from public.my_approvals() x where x.id = v_se and x.direction = 'outgoing';
      begin
        perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
        perform public.undo_bill_paid(v_sbill);
        v := v || '|allowed';
      exception when others then v := v || '|' || sqlerrm;
      end;
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      perform public.undo_bill_paid(v_sbill);
      select v || '|' || count(*)::text into v from public.expenses e where e.bill_id = v_sbill;
      select v || '|' || (b.paid_at is null)::text into v from public.bills b where b.id = v_sbill;
      v_se := public.mark_bill_paid(v_sbill, 'TEST Elektrik 9', null);
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Task 50: the payer undoes a rejected self-paid bill (A sees|B undo|expenses|unpaid)',
      'rejected:true|only_payer_can_undo|0|true', coalesce(v, 'NULL')));

    -- B points an own group expense at A's private receipt (group members can
    -- read a linked receipt), then at A's bill and rent.
    declare
      out text[] := '{}';
      v_mine uuid;
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_receipt(v_sr, 'TEST gizli', null, now(), 1000, 0, null, null,
        jsonb_build_array(jsonb_build_object('position', 1, 'name', 'TEST gizli ürün',
          'total_kurus', 1000, 'category_key', 'market', 'is_shared', false)));
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      v_mine := public.add_group_expense(v_g9, 'TEST B kendi', 300, v_market);
      begin
        update public.expenses set receipt_id = v_sr where id = v_mine;
        out := out || 'changed'::text;
      exception when others then out := out || sqlerrm;
      end;
      begin
        update public.expenses set bill_id = v_sbill where id = v_mine;
        out := out || 'changed'::text;
      exception when others then out := out || sqlerrm;
      end;
      begin
        update public.expenses set recurring_id = v_srec, recurring_month = v_month where id = v_mine;
        out := out || 'changed'::text;
      exception when others then out := out || sqlerrm;
      end;
      out := out || (select count(*) from public.receipts r where r.id = v_sr)::text;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-03: an expense''s links can''t be changed (receipt|bill|recurring|A''s receipt visible to B)',
      'expense_links_cannot_change|expense_links_cannot_change|expense_links_cannot_change|0', coalesce(v, 'NULL')));

    -- Bill of "TEST Ev 9" is paid from here on.
    declare
      out text[] := '{}';
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      begin
        update public.bills set paid_at = null, paid_by = null where id = v_sbill;
        out := out || 'changed'::text;
      exception when others then out := out || sqlerrm;
      end;
      begin
        update public.bills set amount_kurus = 1 where id = v_sbill;
        out := out || 'changed'::text;
      exception when others then out := out || sqlerrm;
      end;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-08: a paid bill can''t be marked unpaid or change its amount directly (paid|amount)',
      'bill_paid_state_cannot_change|paid_bill_amount_cannot_change', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.bills (user_id, group_id, type, amount_kurus, due_date, paid_at, paid_by)
      values (v_b, v_g9, 'su', 1000, current_date, now(), v_b);
      v := 'inserted';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-08: a bill can''t be added as already paid', 'error: row-level security', coalesce(v, 'NULL')));

    -- Two direct deletes by A, the payer: the bill's expense and the rent's.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.record_group_recurring();
      select count(*)::text into v from public.expenses e
      where e.recurring_id = v_srec or e.id = v_se;
      delete from public.expenses where id = v_se;
      get diagnostics v_rows = row_count;
      v := v || '|' || v_rows::text;
      delete from public.expenses where recurring_id = v_srec;
      get diagnostics v_rows = row_count;
      v := v || '|' || v_rows::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-17: a bill''s or a rent''s expense can''t be deleted directly (there|bill rows|rent rows)',
      '2|0|0', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      delete from public.bills where id = v_sbill;
      get diagnostics v_rows = row_count;
      v := v_rows::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-04: a paid bill can''t be deleted (rows)', '0', coalesce(v, 'NULL')));

    -- Even when the bill does go (its creator's account is deleted), the
    -- expense stays, without the link.
    begin
      reset role;
      delete from public.bills where id = v_sbill;
      select count(*)::text || '|' || bool_and(e.bill_id is null)::text into v
      from public.expenses e where e.id = v_se;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-04: the expense outlives its bill (expenses|link empty)', '1|true', coalesce(v, 'NULL')));

    -- The limit is "one more than today's count", whatever A scanned today.
    declare
      out text[] := '{}';
      v_limit integer;
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      v_limit := public.receipt_scans_today() + 1;
      v_scan := public.claim_receipt_scan(v_a::text || '/test.jpg', 'test-model', v_limit);
      out := out || 'claimed'::text;
      begin
        perform public.claim_receipt_scan(v_a::text || '/test2.jpg', 'test-model', v_limit);
        out := out || 'claimed'::text;
      exception when others then out := out || sqlerrm;
      end;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-05: a scan is counted when it starts; the next one is over the limit (1st|2nd)',
      'claimed|scan_daily_limit', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      insert into public.receipt_scans (image_path, model, status)
      values (v_a::text || '/test.jpg', 'test-model', 'ok');
      v := 'inserted';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-05: the scan log can''t be written directly', 'error: row-level security', coalesce(v, 'NULL')));

    -- B can't finish A's scan; A can, once.
    declare
      out text[] := '{}';
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      begin
        perform public.finish_receipt_scan(v_scan, 'failed', 1);
        out := out || 'finished'::text;
      exception when others then out := out || sqlerrm;
      end;
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      perform public.finish_receipt_scan(v_scan, 'ok', 1200, 10, 20);
      out := out || (select s.status from public.receipt_scans s where s.id = v_scan);
      begin
        perform public.finish_receipt_scan(v_scan, 'failed', 1);
        out := out || 'finished'::text;
      exception when others then out := out || sqlerrm;
      end;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-05: only the owner finishes a scan, once (B|A|A again)',
      'scan_not_found|ok|scan_not_found', coalesce(v, 'NULL')));

    -- A changes the items of a receipt already split with B and C.
    declare
      out text[] := '{}';
      v_shared uuid := gen_random_uuid();
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.save_receipt(v_shared, 'TEST ortak fiş', null, now(), 3000, 0, null, null,
        jsonb_build_array(jsonb_build_object('position', 1, 'name', 'TEST Deterjan',
          'total_kurus', 3000, 'category_key', 'temizlik', 'is_shared', true)),
        v_g9);
      begin
        insert into public.receipt_items (receipt_id, position, name, total_kurus, category_id, is_shared)
        values (v_shared, 2, 'TEST hack', 100, v_market, true);
        out := out || 'inserted'::text;
      exception when others then
        out := out || case when sqlerrm like '%row-level security%' then 'refused' else sqlerrm end;
      end;
      update public.receipt_items set total_kurus = 1 where receipt_id = v_shared;
      get diagnostics v_rows = row_count;
      out := out || v_rows::text;
      delete from public.receipt_items where receipt_id = v_shared;
      get diagnostics v_rows = row_count;
      out := out || v_rows::text;
      delete from public.receipts where id = v_shared;
      get diagnostics v_rows = row_count;
      out := out || v_rows::text;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-07: a saved receipt''s items are fixed (insert|rows updated|rows deleted|receipts deleted)',
      'refused|0|0|0', coalesce(v, 'NULL')));

    -- B saves a report, wipes B's data and asks for the refund.
    declare
      out text[] := '{}';
      v_report jsonb := jsonb_build_array(
        jsonb_build_object('kind', 'trend', 'title', 'Test.', 'text', 'Bir.'));
    begin
      reset role;
      delete from public.ai_report_runs where user_id = v_b;
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.claim_ai_report_run(date '2026-08-01');
      perform public.save_ai_report(date '2026-08-01', v_report);
      perform public.reset_personal_data();
      out := out || public.refund_ai_report_run(date '2026-08-01')::text;
      begin
        perform public.save_ai_report(date '2026-08-01', v_report);
        out := out || 'saved'::text;
      exception when others then out := out || sqlerrm;
      end;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-09: no refund for a saved report after a data reset; one claim saves once (refunded|2nd save)',
      'false|ai_report_not_claimed', coalesce(v, 'NULL')));

    declare
      out text[] := '{}';
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_b, 'role', 'authenticated')::text, true);
      set local role authenticated;
      begin
        update public.shopping_list_items set added_by = v_b where id = v_shop;
        out := out || 'changed'::text;
      exception when others then out := out || sqlerrm;
      end;
      begin
        update public.shopping_list_items set group_id = v_g7 where id = v_shop;
        out := out || 'changed'::text;
      exception when others then out := out || sqlerrm;
      end;
      update public.shopping_list_items set is_done = true, done_by = v_b where id = v_shop;
      get diagnostics v_rows = row_count;
      out := out || v_rows::text;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-14: a shopping item keeps its group and who added it; ticking works (added_by|group|ticked)',
      'shopping_item_owner_cannot_change|shopping_item_owner_cannot_change|1', coalesce(v, 'NULL')));

    -- One session can't race itself, so this reads the function bodies
    -- (without comments): the group lock comes before the membership check.
    begin
      reset role;
      select count(*) filter (where x.lock_at > 0 and x.check_at > x.lock_at)::text
          || '/' || count(*)::text
      into v
      from (
        select strpos(s.src, 'for update') as lock_at,
               (regexp_instr(s.src, 'is_group_(member|owner)')) as check_at
        from (
          select regexp_replace(p.prosrc, '--[^\n]*', '', 'g') as src
          from pg_proc p
          where p.pronamespace = 'public'::regnamespace
            and p.proname in ('create_group_expense', 'add_group_expense_shares', 'remove_member',
                              'mark_bill_paid', 'undo_bill_paid',
                              'save_ledger_entry', 'delete_ledger_entry')
        ) s
      ) x;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-15: money functions lock the group before checking membership', '7/7', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      update public.receipts set image_path = v_a::text || '/other.jpg' where id = v_sr;
      v := 'changed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-21: a saved receipt''s photo path can''t change', 'error: permission denied for table receipts', coalesce(v, 'NULL')));

    declare
      out text[] := '{}';
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      begin
        perform public.save_receipt(gen_random_uuid(), 'TEST', null, now(), 3850, 0,
                                    v_a::text || '/../' || v_b::text || '/x.jpg', null, v_items);
        out := out || 'saved'::text;
      exception when others then out := out || sqlerrm;
      end;
      begin
        insert into public.bills (user_id, type, amount_kurus, due_date, image_path)
        values (v_a, 'su', 1000, current_date, v_a::text || '/../' || v_b::text || '/x.jpg');
        out := out || 'saved'::text;
      exception when check_violation then out := out || 'refused'::text;
      end;
      v := array_to_string(out, '|');
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-21: a photo path with ".." is refused (receipt|bill)',
      'image_not_in_own_folder|refused', coalesce(v, 'NULL')));

    begin
      reset role;
      perform set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
      set local role anon;
      perform public.valid_reminder_times('{540}'::smallint[]);
      v := 'allowed';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-21: a signed-out caller can''t run valid_reminder_times',
      'error: permission denied for function valid_reminder_times', coalesce(v, 'NULL')));

    -- The owner deletes the group while B owes A.
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      delete from public.groups where id = v_g9;
      get diagnostics v_rows = row_count;
      v := v_rows::text || '|' || (select count(*) from public.groups g where g.id = v_g9)::text;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-13: the owner can''t delete a group (and its debts) directly (rows|still there)',
      '0|1', coalesce(v, 'NULL')));

    begin
      perform set_config('request.jwt.claims', json_build_object('sub', v_a, 'role', 'authenticated')::text, true);
      set local role authenticated;
      perform public.remove_member(v_g9, v_c);
      perform set_config('request.jwt.claims', json_build_object('sub', v_c, 'role', 'authenticated')::text, true);
      perform public.join_group(v_code9);
      v := 'joined again';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'SEC-13: a removed member can''t come back with the old invite code', 'error: invalid_invite_code', coalesce(v, 'NULL')));

    -- ---- 14. Admin checks -----------------------------------------------
    begin
      reset role;
      select count(*) filter (where cl.relrowsecurity)::text || '/' || count(*)::text into v
      from pg_class cl
      join pg_namespace ns on ns.oid = cl.relnamespace
      where ns.nspname = 'public' and cl.relkind = 'r';
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'RLS is on for every public table (on/total)', '19/19', coalesce(v, 'NULL')));

    begin
      reset role;
      select count(*)::text into v from public.categories where user_id is null;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Built-in categories seeded', '10', coalesce(v, 'NULL')));

    begin
      reset role;
      select coalesce((select public::text from storage.buckets where id = 'receipts'), 'missing') || '|'
          || (select count(*) from pg_policies
              where schemaname = 'storage' and policyname like 'receipts bucket:%')::text
      into v;
    exception when others then v := 'ERROR: ' || sqlerrm;
    end;
    res := res || jsonb_build_array(jsonb_build_array(
      'Receipts bucket is private and has 4 policies (public|policies)', 'false|4', coalesce(v, 'NULL')));

    -- ---- Undo everything above ------------------------------------------
    raise exception using errcode = 'RLSRB', message = 'undo test data';

  exception when others then
    -- RLSRB is our own "undo" error. Anything else means the script itself
    -- stopped early; record it so it shows in the results.
    if sqlstate <> 'RLSRB' then
      res := res || jsonb_build_array(jsonb_build_array(
        'Script stopped early', 'no error', 'ERROR: ' || sqlerrm));
    end if;
  end;

  -- =========================================================================
  -- Back to admin (the rollback also undid the role switch). Store results.
  -- =========================================================================
  insert into rls_results (n, check_name, expected, actual, passed)
  select r.ord::int,
         r.item ->> 0,
         r.item ->> 1,
         r.item ->> 2,
         case
           when r.item ->> 1 like 'error: %' then
             (r.item ->> 2) like 'ERROR: %'
             and (r.item ->> 2) ilike '%' || substr(r.item ->> 1, 8) || '%'
           else (r.item ->> 2) = (r.item ->> 1)
         end
  from jsonb_array_elements(res) with ordinality as r(item, ord);

  insert into rls_results (n, check_name, expected, actual, passed)
  select 0,
         'TOTAL',
         count(*)::text || ' passed',
         count(*) filter (where passed)::text || ' passed',
         bool_and(passed)
  from rls_results;
end $$;

select n, check_name, expected, actual, passed
from rls_results
order by n;
