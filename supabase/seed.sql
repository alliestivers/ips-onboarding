-- Synthetic seed data for local development. NOTHING here is real.
-- Names are labelled "Synthetic", emails use the reserved .test / example.test
-- domains, phone numbers use the fictional 555-01xx range.
--
-- Local logins (password for all: password123 — local dev only, never deployed):
--   owner@ips.test  admin@ips.test  ops@ips.test  rep@ips.test
--   installer@ips.test  agent@ips.test  merchant@ips.test

-- The CLI sends this file as one batch, so the body runs inside a DO block
-- (temp tables must exist before later statements are planned).
do $seed$
begin
  -- ---------------------------------------------------------------------------
  -- Org
  -- ---------------------------------------------------------------------------
  insert into public.orgs (id, slug, name, branding)
  values ('00000000-0000-4000-8000-000000000001', 'ips', 'IPS (local dev)',
          '{"primary_color": "#0f766e", "logo_text": "IPS"}');

  -- ---------------------------------------------------------------------------
  -- Auth users + profiles, one per role
  -- ---------------------------------------------------------------------------
  create temporary table seed_users (id uuid, email text, full_name text, role public.user_role, profile_id uuid);
  insert into seed_users values
    ('10000000-0000-4000-8000-000000000001', 'owner@ips.test',     'Synthetic Owner',     'owner',     '20000000-0000-4000-8000-000000000001'),
    ('10000000-0000-4000-8000-000000000002', 'admin@ips.test',     'Synthetic Admin',     'admin',     '20000000-0000-4000-8000-000000000002'),
    ('10000000-0000-4000-8000-000000000003', 'ops@ips.test',       'Synthetic Ops Lead',  'ops',       '20000000-0000-4000-8000-000000000003'),
    ('10000000-0000-4000-8000-000000000004', 'rep@ips.test',       'Synthetic Rep',       'rep',       '20000000-0000-4000-8000-000000000004'),
    ('10000000-0000-4000-8000-000000000005', 'installer@ips.test', 'Synthetic Installer', 'installer', '20000000-0000-4000-8000-000000000005'),
    ('10000000-0000-4000-8000-000000000006', 'agent@ips.test',     'Synthetic Agent',     'agent',     '20000000-0000-4000-8000-000000000006'),
    ('10000000-0000-4000-8000-000000000007', 'merchant@ips.test',  'Synthetic Merchant Owner', 'merchant', '20000000-0000-4000-8000-000000000007');

  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change,
    email_change_token_current, phone_change, phone_change_token, reauthentication_token
  )
  select '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated', u.email,
         extensions.crypt('password123', extensions.gen_salt('bf')), now(),
         '{"provider": "email", "providers": ["email"]}', jsonb_build_object('full_name', u.full_name),
         now(), now(), '', '', '', '', '', '', '', ''
  from seed_users u;

  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  select gen_random_uuid(), u.id, u.id::text,
         jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true),
         'email', now(), now(), now()
  from seed_users u;

  insert into public.profiles (id, org_id, user_id, full_name, role, phone, calendly_url)
  select u.profile_id, '00000000-0000-4000-8000-000000000001', u.id, u.full_name, u.role,
         '+12025550100', case when u.role = 'ops' then 'https://calendly.example.test/synthetic-ops' end
  from seed_users u;

  insert into public.agents (id, org_id, profile_id, company, commission_notes)
  values ('30000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001',
          '20000000-0000-4000-8000-000000000006', 'Synthetic Agent Co (TEST)', 'Placeholder');

  -- ---------------------------------------------------------------------------
  -- Settings
  -- ---------------------------------------------------------------------------
  insert into public.settings (org_id, key, value) values
    ('00000000-0000-4000-8000-000000000001', 'reps_see_all_merchants', 'false'),
    ('00000000-0000-4000-8000-000000000001', 'quiet_hours', '{"start": "08:00", "end": "20:00"}'),
    ('00000000-0000-4000-8000-000000000001', 'avg_revenue_per_merchant', '500'),
    ('00000000-0000-4000-8000-000000000001', 'document_retention', '"UNKNOWN"'),
    ('00000000-0000-4000-8000-000000000001', 'store_documents_in', '"app"');

  -- ---------------------------------------------------------------------------
  -- Rules config (PLACEHOLDER: Denise's real matrix gets loaded in M1)
  -- ---------------------------------------------------------------------------
  insert into public.business_types (org_id, key, label, risk_tier) values
    ('00000000-0000-4000-8000-000000000001', 'restaurant', 'Restaurant (placeholder)', 'standard'),
    ('00000000-0000-4000-8000-000000000001', 'retail',     'Retail (placeholder)',     'standard'),
    ('00000000-0000-4000-8000-000000000001', 'ecommerce',  'E-commerce (placeholder)', 'elevated'),
    ('00000000-0000-4000-8000-000000000001', 'services',   'Services (placeholder)',   'standard'),
    ('00000000-0000-4000-8000-000000000001', 'nutra',      'Nutraceuticals (placeholder)', 'high');

  insert into public.banks (id, org_id, name, kind, app_type, submission_email, requires_processing_history_months, notes) values
    ('40000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'Placeholder Bank A', 'acquirer', 'online', null, 0, 'Synthetic placeholder'),
    ('40000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'Placeholder Bank B', 'acquirer', 'pdf', 'submissions@bank-b.example.test', 6, 'Synthetic placeholder'),
    ('40000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000001', 'Placeholder Processor C', 'processor', 'online', null, 0, 'Synthetic placeholder');

  insert into public.document_types (org_id, key, label, instructions_md, ai_checks) values
    ('00000000-0000-4000-8000-000000000001', 'drivers_license', 'Driver''s license', 'A clear photo of the front of each owner''s license.', '{"expect": "drivers_license"}'),
    ('00000000-0000-4000-8000-000000000001', 'voided_check', 'Voided check', 'A voided check or bank letter for the business account.', '{"expect": "voided_check"}'),
    ('00000000-0000-4000-8000-000000000001', 'articles_of_incorporation', 'Articles of incorporation', 'Your formation documents.', '{"expect": "articles_of_incorporation"}'),
    ('00000000-0000-4000-8000-000000000001', 'bank_statements', 'Bank statements (3 months)', 'The last 3 full months of business bank statements.', '{"expect": "bank_statement", "months": 3}'),
    ('00000000-0000-4000-8000-000000000001', 'processing_statements', 'Processing statements', 'The last 3 months of card processing statements.', '{"expect": "processing_statement", "months": 3}'),
    ('00000000-0000-4000-8000-000000000001', 'ein_letter', 'EIN letter (may be waived)', 'The IRS letter confirming your EIN.', '{"expect": "ein_letter"}'),
    ('00000000-0000-4000-8000-000000000001', 'profit_and_loss', 'Profit and loss', 'Most recent P&L.', '{"expect": "profit_and_loss"}'),
    ('00000000-0000-4000-8000-000000000001', 'balance_sheet', 'Balance sheet', 'Most recent balance sheet.', '{"expect": "balance_sheet"}'),
    ('00000000-0000-4000-8000-000000000001', 'third_party_vendor_docs', 'Third-party vendor docs (placeholder)', 'Placeholder.', '{}');

  insert into public.ladders (org_id, key, steps) values
    ('00000000-0000-4000-8000-000000000001', 'missing_docs',
     '[{"day": 0, "channel": "email", "template_key": "missing_docs_d0"},
       {"day": 2, "channel": "sms", "template_key": "missing_docs_d2"},
       {"day": 4, "channel": "email", "template_key": "missing_docs_d4"},
       {"day": 7, "channel": "sms", "template_key": "missing_docs_d7"},
       {"day": 10, "channel": "email", "template_key": "missing_docs_d10"}]');

  -- ---------------------------------------------------------------------------
  -- 30 synthetic merchants spread across every pipeline stage (2 per stage)
  --   odd numbers  → assigned to the rep;  even numbers → unassigned (ops handles)
  --   every 5th    → brought in by the outside agent
  --   #3           → the merchant portal login (merchant@ips.test)
  -- ---------------------------------------------------------------------------
  create temporary table seed_merchants as
  select i,
         ('50000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid as merchant_id,
         ('60000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid as application_id,
         ('70000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid as contact_id,
         (array['draft', 'sent', 'in_progress', 'docs_complete', 'signed', 'submitted', 'underwriting',
                'stips', 'approved', 'installing', 'live', 'inactive', 'declined', 'withdrawn', 'on_hold'])
           [((i - 1) % 15) + 1]::public.application_stage as stage,
         (array['restaurant', 'retail', 'ecommerce', 'services', 'nutra'])[((i - 1) % 5) + 1] as business_type_key,
         (array['Bakery', 'Hardware', 'Online Shop', 'Cleaning Co', 'Supplements', 'Coffee Bar', 'Boutique',
                'Auto Detail', 'Pet Grooming', 'Bike Repair'])[((i - 1) % 10) + 1] as kind
  from generate_series(1, 30) as i;

  insert into public.merchants (id, org_id, dba, legal_name, business_type_key, website, iris_lead_id,
                                rep_profile_id, agent_id, date_of_birth_month_day, tags)
  select s.merchant_id, '00000000-0000-4000-8000-000000000001',
         'Synthetic ' || s.kind || ' ' || lpad(s.i::text, 2, '0'),
         'Synthetic ' || s.kind || ' ' || lpad(s.i::text, 2, '0') || ' LLC (TEST)',
         s.business_type_key,
         'https://merchant-' || lpad(s.i::text, 2, '0') || '.example.test',
         'FAKE-IRIS-' || lpad(s.i::text, 4, '0'),
         case when s.i % 2 = 1 then '20000000-0000-4000-8000-000000000004'::uuid end,
         case when s.i % 5 = 0 then '30000000-0000-4000-8000-000000000001'::uuid end,
         lpad((((s.i - 1) % 12) + 1)::text, 2, '0') || '-' || lpad((((s.i * 7) % 28) + 1)::text, 2, '0'),
         array['synthetic']
  from seed_merchants s;

  insert into public.merchant_contacts (id, org_id, merchant_id, name, email, phone, role, ownership_pct,
                                        sms_consent, sms_consent_at, user_id)
  select s.contact_id, '00000000-0000-4000-8000-000000000001', s.merchant_id,
         'Test Owner ' || lpad(s.i::text, 2, '0'),
         case when s.i = 3 then 'merchant@ips.test' else 'owner' || lpad(s.i::text, 2, '0') || '@example.test' end,
         '+1202555' || lpad((100 + s.i)::text, 4, '0'),
         'owner', 100, s.i % 3 <> 0, case when s.i % 3 <> 0 then now() end,
         case when s.i = 3 then '10000000-0000-4000-8000-000000000007'::uuid end
  from seed_merchants s;

  insert into public.applications (id, org_id, merchant_id, funding_monthly_estimate, has_processing_history,
                                   requested_accounts, stage, stage_changed_at, owner_profile_id)
  select s.application_id, '00000000-0000-4000-8000-000000000001', s.merchant_id,
         (array[15000, 40000, 90000, 180000, 300000])[((s.i - 1) % 5) + 1],
         s.i % 2 = 0, 1, s.stage, now() - make_interval(days => s.i),
         '20000000-0000-4000-8000-000000000003'
  from seed_merchants s;

  -- Document requests: base KYC (+ processing statements with history, + P&L/balance sheet ≥ $250K).
  create temporary table seed_doc_requests as
  select s.i, s.application_id, s.stage, d.key,
         md5('seed-doc-request:' || s.application_id::text || ':' || d.key)::uuid as id
  from seed_merchants s
  join public.applications a on a.id = s.application_id
  cross join lateral (
    select unnest(
      array['drivers_license', 'voided_check', 'articles_of_incorporation', 'bank_statements', 'ein_letter']
      || case when a.has_processing_history then array['processing_statements'] else '{}' end
      || case when a.funding_monthly_estimate >= 250000 then array['profit_and_loss', 'balance_sheet'] else '{}' end
    ) as key
  ) d;

  -- Accepted documents need a human decision on record (the accept guard enforces this).
  insert into public.approvals (org_id, kind, ref_table, ref_id, status, payload, decided_by, decided_at)
  select '00000000-0000-4000-8000-000000000001', 'document', 'document_requests', r.id, 'approved',
         '{"seed": true}', '20000000-0000-4000-8000-000000000003', now()
  from seed_doc_requests r
  where r.stage not in ('draft', 'sent', 'in_progress');

  insert into public.document_requests (id, org_id, application_id, document_type_key, required, status,
                                        redo_reason_code, ai_result, accepted_by, accepted_at)
  select r.id, '00000000-0000-4000-8000-000000000001', r.application_id, r.key, r.key <> 'ein_letter',
         case
           when r.stage in ('draft', 'sent') then 'missing'
           when r.stage = 'in_progress' then
             (array['received', 'ai_checked', 'needs_redo', 'missing', 'missing', 'missing', 'missing', 'missing'])
               [(abs(hashtext(r.key)) % 8) + 1]
           else 'accepted'
         end::public.document_request_status,
         null, null, null, null
  from seed_doc_requests r;

  update public.document_requests
  set redo_reason_code = 'unreadable', ai_result = '{"verdict": "fail", "summary": "Synthetic: image too blurry"}'
  where status = 'needs_redo';
  update public.document_requests
  set ai_result = '{"verdict": "pass", "summary": "Synthetic AI check passed"}'
  where status = 'ai_checked';

  -- A placeholder bank per submitted-or-later application.
  insert into public.application_banks (org_id, application_id, bank_id, status, bank_reference)
  select '00000000-0000-4000-8000-000000000001', s.application_id,
         ('40000000-0000-4000-8000-00000000000' || (((s.i - 1) % 3) + 1))::uuid,
         'pending', 'SYN-REF-' || lpad(s.i::text, 4, '0')
  from seed_merchants s
  where s.stage in ('submitted', 'underwriting', 'stips', 'approved', 'installing', 'live', 'inactive', 'declined');

  -- A thread with one outbound note per merchant, so Conversations has data later.
  insert into public.threads (id, org_id, merchant_id, subject, last_message_at)
  select md5('seed-thread:' || s.merchant_id::text)::uuid, '00000000-0000-4000-8000-000000000001',
         s.merchant_id, 'Your application (synthetic)', now() - make_interval(days => s.i)
  from seed_merchants s;

  insert into public.messages (org_id, thread_id, direction, channel, body_text, status, sent_by_profile_id)
  select '00000000-0000-4000-8000-000000000001', md5('seed-thread:' || s.merchant_id::text)::uuid,
         'out', 'note', 'Synthetic internal note for merchant ' || lpad(s.i::text, 2, '0'), 'sent',
         '20000000-0000-4000-8000-000000000003'
  from seed_merchants s;

  -- Activation data for live and inactive merchants.
  insert into public.processing_snapshots (org_id, merchant_id, period_start, period_end, volume, txn_count, source)
  select '00000000-0000-4000-8000-000000000001', s.merchant_id,
         current_date - 28, current_date - 1,
         case when s.stage = 'live' then 25000 else 0 end,
         case when s.stage = 'live' then 410 else 0 end,
         'fake'
  from seed_merchants s
  where s.stage in ('live', 'inactive');

  insert into public.activation_status (org_id, merchant_id, state, revenue_at_risk_est, last_checked_at)
  select '00000000-0000-4000-8000-000000000001', s.merchant_id,
         case when s.stage = 'live' then 'healthy' else 'stopped' end::public.activation_state,
         case when s.stage = 'live' then 0 else 500 end, now()
  from seed_merchants s
  where s.stage in ('live', 'inactive');

  drop table seed_users, seed_merchants, seed_doc_requests;
end;
$seed$;
