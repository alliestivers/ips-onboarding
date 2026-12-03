-- Server-side approval guards: the AI / service role can't send AI-written
-- messages, accept documents, submit to banks or close deals without an
-- approved approvals row. Humans (owner/admin/ops) can act directly where allowed.
begin;
select no_plan();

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

-- Run as the service role (what edge functions / the AI pipeline use). No auth.uid().
create function pg_temp.exec_service(p_sql text)
returns bigint
language plpgsql
as $$
declare n bigint;
begin
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  perform set_config('role', 'service_role', true);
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

-- Fixtures
insert into public.orgs (id, slug, name) values ('cccccccc-0000-4000-8000-000000000000', 'test-c', 'Guard Org');
insert into auth.users (id, aud, role, email, created_at, updated_at) values
  ('cccccccc-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'ops@guard.test', now(), now()),
  ('cccccccc-0000-4000-8000-000000000002', 'authenticated', 'authenticated', 'rep@guard.test', now(), now());
insert into public.profiles (id, org_id, user_id, role) values
  ('cccccccc-0000-4000-8000-000000000101', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-000000000001', 'ops'),
  ('cccccccc-0000-4000-8000-000000000102', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-000000000002', 'rep');
insert into public.banks (id, org_id, name, kind, app_type) values
  ('cccccccc-0000-4000-8000-0000000b0001', 'cccccccc-0000-4000-8000-000000000000', 'Guard Bank', 'acquirer', 'pdf');
insert into public.merchants (id, org_id, dba, rep_profile_id) values
  ('cccccccc-0000-4000-8000-0000000d0001', 'cccccccc-0000-4000-8000-000000000000', 'Guard Merchant', 'cccccccc-0000-4000-8000-000000000102');
insert into public.applications (id, org_id, merchant_id, stage) values
  ('cccccccc-0000-4000-8000-0000000e0001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-0000000d0001', 'underwriting'),
  ('cccccccc-0000-4000-8000-0000000e0002', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-0000000d0001', 'underwriting');
insert into public.document_requests (id, org_id, application_id, document_type_key, status) values
  ('cccccccc-0000-4000-8000-0000000f0001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-0000000e0001', 'voided_check', 'ai_checked'),
  ('cccccccc-0000-4000-8000-0000000f0002', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-0000000e0001', 'bank_statements', 'ai_checked'),
  ('cccccccc-0000-4000-8000-0000000f0003', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-0000000e0001', 'drivers_license', 'ai_checked');
insert into public.application_banks (id, org_id, application_id, bank_id) values
  ('cccccccc-0000-4000-8000-000000300001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-0000000e0001', 'cccccccc-0000-4000-8000-0000000b0001');
insert into public.threads (id, org_id, merchant_id) values
  ('cccccccc-0000-4000-8000-000000100001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-0000000d0001');
insert into public.messages (id, org_id, thread_id, direction, channel, status, ai_generated, body_text) values
  ('cccccccc-0000-4000-8000-000000200001', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-000000100001', 'out', 'email', 'pending_approval', true, 'AI draft'),
  ('cccccccc-0000-4000-8000-000000200002', 'cccccccc-0000-4000-8000-000000000000', 'cccccccc-0000-4000-8000-000000100001', 'out', 'email', 'draft', false, 'Human draft');

-- ---------------------------------------------------------------------------
-- 1) AI-generated messages
-- ---------------------------------------------------------------------------
select throws_ok(
  $$ select pg_temp.exec_service('update public.messages set status = ''queued'' where id = ''cccccccc-0000-4000-8000-000000200001''') $$,
  'P0001', null, 'service role cannot queue an AI message with no approval');
select throws_ok(
  $$ select pg_temp.exec_as('cccccccc-0000-4000-8000-000000000001', 'update public.messages set status = ''sent'' where id = ''cccccccc-0000-4000-8000-000000200001''') $$,
  'P0001', null, 'even a human cannot mark an AI message sent without an approval record');
select throws_ok(
  $$ select pg_temp.exec_service('insert into public.messages (org_id, thread_id, direction, channel, status, ai_generated) values (''cccccccc-0000-4000-8000-000000000000'', ''cccccccc-0000-4000-8000-000000100001'', ''out'', ''sms'', ''sent'', true)') $$,
  'P0001', null, 'service role cannot insert an already-sent AI message');

insert into public.approvals (org_id, kind, ref_table, ref_id, status)
values ('cccccccc-0000-4000-8000-000000000000', 'message', 'messages', 'cccccccc-0000-4000-8000-000000200001', 'pending');
select throws_ok(
  $$ select pg_temp.exec_service('update public.messages set status = ''queued'' where id = ''cccccccc-0000-4000-8000-000000200001''') $$,
  'P0001', null, 'a pending approval is not enough');

update public.approvals set status = 'rejected', decided_by = 'cccccccc-0000-4000-8000-000000000101', decided_at = now()
where ref_id = 'cccccccc-0000-4000-8000-000000200001';
select throws_ok(
  $$ select pg_temp.exec_service('update public.messages set status = ''queued'' where id = ''cccccccc-0000-4000-8000-000000200001''') $$,
  'P0001', null, 'a rejected approval blocks the send');

update public.approvals set status = 'approved'
where ref_id = 'cccccccc-0000-4000-8000-000000200001';
select is(
  pg_temp.exec_service('update public.messages set status = ''queued'' where id = ''cccccccc-0000-4000-8000-000000200001'''),
  1::bigint, 'an approved approval lets the AI message queue');

select is(
  pg_temp.exec_service('update public.messages set status = ''queued'' where id = ''cccccccc-0000-4000-8000-000000200002'''),
  1::bigint, 'human-written (non-AI) messages are not blocked by the approval guard');

-- ---------------------------------------------------------------------------
-- 2) Document acceptance
-- ---------------------------------------------------------------------------
select throws_ok(
  $$ select pg_temp.exec_service('update public.document_requests set status = ''accepted'' where id = ''cccccccc-0000-4000-8000-0000000f0001''') $$,
  'P0001', null, 'service role (AI) cannot accept a document');
select is(
  pg_temp.exec_as('cccccccc-0000-4000-8000-000000000001',
    'update public.document_requests set status = ''accepted'' where id = ''cccccccc-0000-4000-8000-0000000f0001'''),
  1::bigint, 'ops (a human) can accept a document');
select is(
  (select accepted_by from public.document_requests where id = 'cccccccc-0000-4000-8000-0000000f0001'),
  'cccccccc-0000-4000-8000-000000000101'::uuid, 'accepted_by is set to the human who accepted');
select throws_ok(
  $$ select pg_temp.exec_as('cccccccc-0000-4000-8000-000000000002', 'update public.document_requests set status = ''accepted'' where id = ''cccccccc-0000-4000-8000-0000000f0002''') $$,
  'P0001', null, 'a rep cannot accept documents (only owner/admin/ops)');
insert into public.approvals (org_id, kind, ref_table, ref_id, status, decided_by, decided_at)
values ('cccccccc-0000-4000-8000-000000000000', 'document', 'document_requests', 'cccccccc-0000-4000-8000-0000000f0003',
        'approved', 'cccccccc-0000-4000-8000-000000000101', now());
select is(
  pg_temp.exec_service('update public.document_requests set status = ''accepted'' where id = ''cccccccc-0000-4000-8000-0000000f0003'''),
  1::bigint, 'service role can apply an acceptance a human approved');

-- ---------------------------------------------------------------------------
-- 3) Bank submission
-- ---------------------------------------------------------------------------
select throws_ok(
  $$ select pg_temp.exec_service('update public.application_banks set status = ''submitted'' where id = ''cccccccc-0000-4000-8000-000000300001''') $$,
  'P0001', null, 'cannot submit to a bank without approval');
select throws_ok(
  $$ select pg_temp.exec_as('cccccccc-0000-4000-8000-000000000001', 'update public.application_banks set status = ''submitted'' where id = ''cccccccc-0000-4000-8000-000000300001''') $$,
  'P0001', null, 'bank submission needs an approval record even for ops');
insert into public.approvals (org_id, kind, ref_table, ref_id, status, decided_by, decided_at)
values ('cccccccc-0000-4000-8000-000000000000', 'bank_submission', 'application_banks', 'cccccccc-0000-4000-8000-000000300001',
        'approved', 'cccccccc-0000-4000-8000-000000000101', now());
select is(
  pg_temp.exec_service('update public.application_banks set status = ''submitted'' where id = ''cccccccc-0000-4000-8000-000000300001'''),
  1::bigint, 'approved bank submission goes through');

-- ---------------------------------------------------------------------------
-- 4) Closing deals (stage changes)
-- ---------------------------------------------------------------------------
select throws_ok(
  $$ select pg_temp.exec_service('update public.applications set stage = ''approved'' where id = ''cccccccc-0000-4000-8000-0000000e0001''') $$,
  'P0001', null, 'service role cannot move an application to approved');
select throws_ok(
  $$ select pg_temp.exec_service('update public.applications set stage = ''withdrawn'' where id = ''cccccccc-0000-4000-8000-0000000e0001''') $$,
  'P0001', null, 'service role cannot withdraw an application');
select is(
  pg_temp.exec_service('update public.applications set stage = ''stips'' where id = ''cccccccc-0000-4000-8000-0000000e0001'''),
  1::bigint, 'non-closing stage moves are allowed for automation');
select is(
  pg_temp.exec_as('cccccccc-0000-4000-8000-000000000001',
    'update public.applications set stage = ''approved'' where id = ''cccccccc-0000-4000-8000-0000000e0002'''),
  1::bigint, 'ops (a human) can close a deal');
select ok(
  (select stage_changed_at > now() - interval '1 minute' from public.applications where id = 'cccccccc-0000-4000-8000-0000000e0002'),
  'stage_changed_at is stamped on stage change');

-- ---------------------------------------------------------------------------
-- 5) Audit trail
-- ---------------------------------------------------------------------------
select ok(
  exists (select 1 from public.audit_log
          where "table" = 'document_requests' and record_id = 'cccccccc-0000-4000-8000-0000000f0001'
            and action = 'update' and actor = 'cccccccc-0000-4000-8000-000000000001'),
  'document acceptance is in the audit log with the human actor');
select ok(
  exists (select 1 from public.audit_log
          where "table" = 'applications' and record_id = 'cccccccc-0000-4000-8000-0000000e0002'
            and diff -> 'stage' = '["underwriting", "approved"]'::jsonb),
  'stage changes record old and new stage');
select ok(
  not exists (select 1 from public.audit_log
              where "table" = 'messages' and diff::text like '%AI draft%'),
  'audit diffs record changed column names, not message bodies');
select throws_ok(
  $$ select pg_temp.exec_as('cccccccc-0000-4000-8000-000000000001', 'select public.write_audit(''aaaaaaaa-0000-4000-8000-000000000000'', ''document.download'', ''documents'', null)') $$,
  '42501', null, 'staff cannot write audit entries into another org');
select isnt(
  pg_temp.exec_as('cccccccc-0000-4000-8000-000000000001',
    'select public.write_audit(''cccccccc-0000-4000-8000-000000000000'', ''document.download'', ''documents'', null)'),
  null, 'staff can record their own document download');

select * from finish();
rollback;
