-- Proves each role sees only what it should, for EVERY table in public.
-- Self-contained fixtures (org A + org B) inside a rolled-back transaction;
-- independent of seed.sql. All data is synthetic.
begin;
select no_plan();

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
-- Count rows of a table as a given auth user (role authenticated + JWT claims).
create function pg_temp.count_as(p_user uuid, p_table text)
returns bigint
language plpgsql
as $$
declare n bigint;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  execute format('select count(*) from public.%I', p_table) into n;
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', null, true);
  return n;
end;
$$;

-- Run a statement as a given auth user; returns rows affected.
create function pg_temp.exec_as(p_user uuid, p_sql text)
returns bigint
language plpgsql
as $$
declare n bigint;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  begin
    execute p_sql;
    get diagnostics n = row_count;
  exception when others then
    perform set_config('role', 'none', true);
    perform set_config('request.jwt.claims', null, true);
    raise;
  end;
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', null, true);
  return n;
end;
$$;

-- Same as exec_as, but returns a single scalar from a query.
create function pg_temp.scalar_as(p_user uuid, p_sql text)
returns text
language plpgsql
as $$
declare v text;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  execute p_sql into v;
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', null, true);
  return v;
end;
$$;

-- ---------------------------------------------------------------------------
-- Fixtures
-- ---------------------------------------------------------------------------
insert into public.orgs (id, slug, name) values
  ('aaaaaaaa-0000-4000-8000-000000000000', 'test-a', 'Test Org A'),
  ('bbbbbbbb-0000-4000-8000-000000000000', 'test-b', 'Test Org B');

create temp table t_users (key text primary key, uid uuid, pid uuid, org uuid, role public.user_role);
insert into t_users values
  ('owner',     'aaaaaaaa-0000-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000101', 'aaaaaaaa-0000-4000-8000-000000000000', 'owner'),
  ('admin',     'aaaaaaaa-0000-4000-8000-000000000002', 'aaaaaaaa-0000-4000-8000-000000000102', 'aaaaaaaa-0000-4000-8000-000000000000', 'admin'),
  ('ops',       'aaaaaaaa-0000-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000103', 'aaaaaaaa-0000-4000-8000-000000000000', 'ops'),
  ('rep1',      'aaaaaaaa-0000-4000-8000-000000000004', 'aaaaaaaa-0000-4000-8000-000000000104', 'aaaaaaaa-0000-4000-8000-000000000000', 'rep'),
  ('rep2',      'aaaaaaaa-0000-4000-8000-000000000005', 'aaaaaaaa-0000-4000-8000-000000000105', 'aaaaaaaa-0000-4000-8000-000000000000', 'rep'),
  ('installer', 'aaaaaaaa-0000-4000-8000-000000000006', 'aaaaaaaa-0000-4000-8000-000000000106', 'aaaaaaaa-0000-4000-8000-000000000000', 'installer'),
  ('agent',     'aaaaaaaa-0000-4000-8000-000000000007', 'aaaaaaaa-0000-4000-8000-000000000107', 'aaaaaaaa-0000-4000-8000-000000000000', 'agent'),
  ('merchant',  'aaaaaaaa-0000-4000-8000-000000000008', 'aaaaaaaa-0000-4000-8000-000000000108', 'aaaaaaaa-0000-4000-8000-000000000000', 'merchant'),
  ('other_ops', 'bbbbbbbb-0000-4000-8000-000000000003', 'bbbbbbbb-0000-4000-8000-000000000103', 'bbbbbbbb-0000-4000-8000-000000000000', 'ops');
grant select on t_users to authenticated;

insert into auth.users (id, aud, role, email, created_at, updated_at)
select uid, 'authenticated', 'authenticated', key || '@rls.test', now(), now() from t_users;
insert into public.profiles (id, org_id, user_id, full_name, role)
select pid, org, uid, 'RLS ' || key, role from t_users;

insert into public.settings (org_id, key, value) values ('aaaaaaaa-0000-4000-8000-000000000000', 'reps_see_all_merchants', 'false');
insert into public.agents (id, org_id, profile_id) values
  ('aaaaaaaa-0000-4000-8000-0000000a0001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-000000000107');

insert into public.business_types (org_id, key, label) values ('aaaaaaaa-0000-4000-8000-000000000000', 'retail', 'Retail');
insert into public.banks (id, org_id, name, kind, app_type) values
  ('aaaaaaaa-0000-4000-8000-0000000b0001', 'aaaaaaaa-0000-4000-8000-000000000000', 'Test Bank', 'acquirer', 'online');
insert into public.document_types (org_id, key, label) values ('aaaaaaaa-0000-4000-8000-000000000000', 'voided_check', 'Voided check');
insert into public.routing_rules (org_id, priority) values ('aaaaaaaa-0000-4000-8000-000000000000', 1);
insert into public.bank_document_requirements (org_id, bank_id, document_type_key)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000b0001', 'voided_check');
insert into public.bank_pdf_templates (org_id, bank_id, storage_path)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000b0001', 'templates/test.pdf');
insert into public.voice_profiles (id, org_id) values ('aaaaaaaa-0000-4000-8000-0000000c0001', 'aaaaaaaa-0000-4000-8000-000000000000');
insert into public.templates (org_id, key, channel, body) values ('aaaaaaaa-0000-4000-8000-000000000000', 't1', 'email', 'Hello');
insert into public.ladders (org_id, key) values ('aaaaaaaa-0000-4000-8000-000000000000', 'missing_docs');

-- Merchants: M1 (rep1, via agent, has the merchant login), M2 (rep2), M3 (unassigned)
insert into public.merchants (id, org_id, dba, rep_profile_id, agent_id) values
  ('aaaaaaaa-0000-4000-8000-0000000d0001', 'aaaaaaaa-0000-4000-8000-000000000000', 'RLS Merchant One', 'aaaaaaaa-0000-4000-8000-000000000104', 'aaaaaaaa-0000-4000-8000-0000000a0001'),
  ('aaaaaaaa-0000-4000-8000-0000000d0002', 'aaaaaaaa-0000-4000-8000-000000000000', 'RLS Merchant Two', 'aaaaaaaa-0000-4000-8000-000000000105', null),
  ('aaaaaaaa-0000-4000-8000-0000000d0003', 'aaaaaaaa-0000-4000-8000-000000000000', 'RLS Merchant Three', null, null);
insert into public.merchant_contacts (org_id, merchant_id, name, role, user_id) values
  ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0001', 'Contact One', 'owner', 'aaaaaaaa-0000-4000-8000-000000000008'),
  ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0002', 'Contact Two', 'owner', null),
  ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0003', 'Contact Three', 'owner', null);
insert into public.applications (id, org_id, merchant_id, stage) values
  ('aaaaaaaa-0000-4000-8000-0000000e0001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0001', 'in_progress'),
  ('aaaaaaaa-0000-4000-8000-0000000e0002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0002', 'in_progress'),
  ('aaaaaaaa-0000-4000-8000-0000000e0003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0003', 'in_progress');
insert into public.application_banks (org_id, application_id, bank_id)
select 'aaaaaaaa-0000-4000-8000-000000000000', a.id, 'aaaaaaaa-0000-4000-8000-0000000b0001' from public.applications a where a.org_id = 'aaaaaaaa-0000-4000-8000-000000000000';
insert into public.document_requests (id, org_id, application_id, document_type_key, status, ai_result) values
  ('aaaaaaaa-0000-4000-8000-0000000f0001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000e0001', 'voided_check', 'ai_checked', '{"verdict": "warn"}'),
  ('aaaaaaaa-0000-4000-8000-0000000f0002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000e0002', 'voided_check', 'missing', null),
  ('aaaaaaaa-0000-4000-8000-0000000f0003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000e0003', 'voided_check', 'missing', null);
insert into public.documents (org_id, document_request_id, storage_path, filename, mime, size)
select 'aaaaaaaa-0000-4000-8000-000000000000', d.id, 'org/test/' || d.id, 'file.pdf', 'application/pdf', 10
from public.document_requests d where d.org_id = 'aaaaaaaa-0000-4000-8000-000000000000';
insert into public.application_form_data (org_id, application_id)
select 'aaaaaaaa-0000-4000-8000-000000000000', a.id from public.applications a where a.org_id = 'aaaaaaaa-0000-4000-8000-000000000000';
insert into public.stipulations (org_id, application_id) values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000e0001');
insert into public.ladder_enrollments (org_id, application_id, ladder_key)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000e0001', 'missing_docs');

-- Threads: one per merchant + one bank-only thread
insert into public.threads (id, org_id, merchant_id, bank_id) values
  ('aaaaaaaa-0000-4000-8000-000000100001', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0001', null),
  ('aaaaaaaa-0000-4000-8000-000000100002', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0002', null),
  ('aaaaaaaa-0000-4000-8000-000000100003', 'aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0003', null),
  ('aaaaaaaa-0000-4000-8000-000000100004', 'aaaaaaaa-0000-4000-8000-000000000000', null, 'aaaaaaaa-0000-4000-8000-0000000b0001');
insert into public.messages (id, org_id, thread_id, direction, channel, status)
select ('aaaaaaaa-0000-4000-8000-0000002' || right(t.id::text, 5))::uuid, 'aaaaaaaa-0000-4000-8000-000000000000', t.id, 'in', 'email', 'received'
from public.threads t where t.org_id = 'aaaaaaaa-0000-4000-8000-000000000000';
insert into public.message_attachments (org_id, message_id, storage_path, filename)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-000000200001', 'org/test/att', 'att.pdf');
insert into public.unmatched_inbound (org_id, channel) values ('aaaaaaaa-0000-4000-8000-000000000000', 'email');
insert into public.approvals (org_id, kind, ref_table, ref_id)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'message', 'messages', 'aaaaaaaa-0000-4000-8000-000000200001');
insert into public.processing_snapshots (org_id, merchant_id, period_start, period_end, source)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0001', current_date - 7, current_date, 'fake');
insert into public.activation_status (org_id, merchant_id, state)
  values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0001', 'healthy');
insert into public.surveys (org_id, merchant_id) values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0001');
insert into public.referrals (org_id, from_merchant_id, name) values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0001', 'Ref');
insert into public.journeys (org_id, merchant_id, key) values ('aaaaaaaa-0000-4000-8000-000000000000', 'aaaaaaaa-0000-4000-8000-0000000d0001', 'day7');
insert into public.fake_outbox (org_id, adapter, operation) values ('aaaaaaaa-0000-4000-8000-000000000000', 'sms', 'send');
-- audit_log rows are written by triggers on the inserts above.

-- ---------------------------------------------------------------------------
-- Expected visible row counts per table and role. -1 means "at least one".
-- Columns: owner admin ops rep1 rep2 installer agent merchant other_org_ops
-- ---------------------------------------------------------------------------
create temp table t_expect (tbl text primary key, e int[]);
insert into t_expect values
  ('orgs',                       '{1,1,1,1,1,1,1,1,1}'),
  ('profiles',                   '{8,8,8,8,8,8,1,1,1}'),
  ('settings',                   '{1,1,1,1,1,1,0,0,0}'),
  ('agents',                     '{1,1,1,1,1,1,1,0,0}'),
  ('business_types',             '{1,1,1,1,1,1,0,0,0}'),
  ('banks',                      '{1,1,1,1,1,1,0,0,0}'),
  ('document_types',             '{1,1,1,1,1,1,0,0,0}'),
  ('routing_rules',              '{1,1,1,1,1,1,0,0,0}'),
  ('bank_document_requirements', '{1,1,1,1,1,1,0,0,0}'),
  ('bank_pdf_templates',         '{1,1,1,1,1,1,0,0,0}'),
  ('voice_profiles',             '{1,1,1,1,1,1,0,0,0}'),
  ('templates',                  '{1,1,1,1,1,1,0,0,0}'),
  ('ladders',                    '{1,1,1,1,1,1,0,0,0}'),
  ('merchants',                  '{3,3,3,1,1,3,0,1,0}'),
  ('merchant_contacts',          '{3,3,3,1,1,3,0,1,0}'),
  ('applications',               '{3,3,3,1,1,3,0,1,0}'),
  ('application_banks',          '{3,3,3,1,1,3,0,0,0}'),
  ('document_requests',          '{3,3,3,1,1,0,0,0,0}'),
  ('documents',                  '{3,3,3,1,1,0,0,1,0}'),
  ('application_form_data',      '{3,3,3,1,1,0,0,1,0}'),
  ('stipulations',               '{1,1,1,1,0,0,0,0,0}'),
  ('ladder_enrollments',         '{1,1,1,1,0,1,0,0,0}'),
  ('threads',                    '{4,4,4,1,1,0,0,0,0}'),
  ('messages',                   '{4,4,4,1,1,0,0,0,0}'),
  ('message_attachments',        '{1,1,1,1,0,0,0,0,0}'),
  ('unmatched_inbound',          '{1,1,1,0,0,0,0,0,0}'),
  ('approvals',                  '{1,1,1,0,0,0,0,0,0}'),
  ('processing_snapshots',       '{1,1,1,1,0,1,0,0,0}'),
  ('activation_status',          '{1,1,1,1,0,1,0,0,0}'),
  ('surveys',                    '{1,1,1,1,0,1,0,0,0}'),
  ('referrals',                  '{1,1,1,1,0,1,0,0,0}'),
  ('journeys',                   '{1,1,1,1,0,1,0,0,0}'),
  ('audit_log',                  '{-1,-1,0,0,0,0,0,0,0}'),
  ('fake_outbox',                '{1,1,1,0,0,0,0,0,0}');

-- Every public table must have an expectation row (adding a table without a test fails here).
select set_eq(
  $$ select c.relname::text from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public' and c.relkind in ('r', 'p') $$,
  $$ select tbl from t_expect $$,
  'every public table has a role-visibility expectation'
);

create temp table t_roles (idx int, key text);
insert into t_roles values
  (1, 'owner'), (2, 'admin'), (3, 'ops'), (4, 'rep1'), (5, 'rep2'),
  (6, 'installer'), (7, 'agent'), (8, 'merchant'), (9, 'other_ops');

select case
         when e.e[r.idx] = -1 then
           ok(pg_temp.count_as(u.uid, e.tbl) > 0, format('%s sees rows in %s', r.key, e.tbl))
         else
           is(pg_temp.count_as(u.uid, e.tbl), e.e[r.idx]::bigint,
              format('%s sees %s row(s) in %s', r.key, e.e[r.idx], e.tbl))
       end
from t_expect e
cross join t_roles r
join t_users u on u.key = r.key
order by e.tbl, r.idx;

-- ---------------------------------------------------------------------------
-- Narrow read paths for outside users
-- ---------------------------------------------------------------------------
select is(pg_temp.scalar_as((select uid from t_users where key = 'agent'),
            'select count(*) from public.agent_deals()'), '1', 'agent_deals: agent sees exactly their one deal');
select is(pg_temp.scalar_as((select uid from t_users where key = 'agent'),
            'select dba from public.agent_deals()'), 'RLS Merchant One', 'agent_deals: it is their merchant');
select is(pg_temp.scalar_as((select uid from t_users where key = 'agent'),
            'select missing_documents from public.agent_deals()'), '0', 'agent_deals: missing count only (ai_checked is not missing)');
select is(pg_temp.scalar_as((select uid from t_users where key = 'owner'),
            'select count(*) from public.agent_deals()'), '0', 'agent_deals: returns nothing for non-agents');

select is(pg_temp.scalar_as((select uid from t_users where key = 'merchant'),
            $$select count(*) from public.portal_document_requests('aaaaaaaa-0000-4000-8000-0000000e0001')$$),
          '1', 'portal_document_requests: merchant sees own slots');
select is(pg_temp.scalar_as((select uid from t_users where key = 'merchant'),
            $$select count(*) from public.portal_document_requests('aaaaaaaa-0000-4000-8000-0000000e0002')$$),
          '0', 'portal_document_requests: merchant cannot see another merchant''s slots');
select ok(
  not exists (
    select 1 from pg_proc p
    where p.proname = 'portal_document_requests'
      and ('ai_result' = any (p.proargnames) or 'accepted_by' = any (p.proargnames))
  ),
  'portal_document_requests never returns AI results or acceptance details'
);

-- ---------------------------------------------------------------------------
-- Writes
-- ---------------------------------------------------------------------------
select is(pg_temp.exec_as((select uid from t_users where key = 'rep1'),
            $$update public.merchants set website = 'https://x.example.test' where id = 'aaaaaaaa-0000-4000-8000-0000000d0002'$$),
          0::bigint, 'rep1 cannot update rep2''s merchant');
select is(pg_temp.exec_as((select uid from t_users where key = 'rep1'),
            $$update public.merchants set website = 'https://x.example.test' where id = 'aaaaaaaa-0000-4000-8000-0000000d0001'$$),
          1::bigint, 'rep1 can update own merchant');
select throws_ok(
  format($$ select pg_temp.exec_as(%L, 'insert into public.merchants (org_id, dba, rep_profile_id) values (''aaaaaaaa-0000-4000-8000-000000000000'', ''X'', ''aaaaaaaa-0000-4000-8000-000000000104'')') $$,
         (select uid from t_users where key = 'rep2')),
  '42501', null, 'rep2 cannot create a merchant assigned to rep1');
select is(pg_temp.exec_as((select uid from t_users where key = 'installer'),
            $$update public.applications set known_slow = true$$),
          0::bigint, 'installer is read-only on applications');
select is(pg_temp.exec_as((select uid from t_users where key = 'merchant'),
            $$update public.merchants set dba = 'Hacked'$$),
          0::bigint, 'merchant cannot edit merchant records in M0');
select throws_ok(
  format($$ select pg_temp.exec_as(%L, 'insert into public.merchants (org_id, dba) values (''aaaaaaaa-0000-4000-8000-000000000000'', ''X'')') $$,
         (select uid from t_users where key = 'agent')),
  '42501', null, 'agent cannot insert merchants directly');
select throws_ok(
  format($$ select pg_temp.exec_as(%L, 'insert into public.merchants (org_id, dba) values (''aaaaaaaa-0000-4000-8000-000000000000'', ''X'')') $$,
         (select uid from t_users where key = 'other_ops')),
  '42501', null, 'a manager in another org cannot insert into org A');
select is(pg_temp.exec_as((select uid from t_users where key = 'other_ops'),
            $$update public.merchants set dba = 'Hacked'$$),
          0::bigint, 'a manager in another org cannot update org A merchants');
select is(pg_temp.exec_as((select uid from t_users where key = 'ops'),
            $$update public.profiles set phone = '+12025550199' where user_id = auth.uid()$$),
          1::bigint, 'users can edit their own profile details');
select throws_ok(
  format($$ select pg_temp.exec_as(%L, 'update public.profiles set role = ''owner'' where user_id = auth.uid()') $$,
         (select uid from t_users where key = 'ops')),
  '42501', null, 'ops cannot promote themselves');
select is(pg_temp.exec_as((select uid from t_users where key = 'ops'),
            $$update public.settings set value = 'true'$$),
          0::bigint, 'ops cannot change org settings');
select throws_ok(
  format($$ select pg_temp.exec_as(%L, 'insert into public.audit_log (org_id, action, "table") values (''aaaaaaaa-0000-4000-8000-000000000000'', ''x'', ''y'')') $$,
         (select uid from t_users where key = 'owner')),
  '42501', null, 'nobody writes audit_log directly, not even the owner');
select is(pg_temp.exec_as((select uid from t_users where key = 'owner'),
            $$delete from public.audit_log$$),
          0::bigint, 'nobody deletes audit_log rows');

-- Org setting: reps may see all merchants (but still only write their own).
update public.settings set value = 'true' where org_id = 'aaaaaaaa-0000-4000-8000-000000000000' and key = 'reps_see_all_merchants';
select is(pg_temp.count_as((select uid from t_users where key = 'rep1'), 'merchants'), 3::bigint,
          'with reps_see_all_merchants, rep1 sees all org merchants');
select is(pg_temp.exec_as((select uid from t_users where key = 'rep1'),
            $$update public.merchants set website = 'https://x.example.test' where id = 'aaaaaaaa-0000-4000-8000-0000000d0002'$$),
          0::bigint, 'with reps_see_all_merchants, rep1 still cannot edit rep2''s merchant');

-- anon: no table access at all.
set local role anon;
select throws_ok('select count(*) from public.merchants', '42501', null, 'anon cannot read merchants');
reset role;

select * from finish();
rollback;
