-- M0 · Core schema from BUILD-SPEC Section 4.
-- Every table: id, org_id, created_at, updated_at, RLS enabled, policies below.

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
create type public.bank_kind as enum ('acquirer', 'processor');
create type public.bank_app_type as enum ('online', 'pdf');
create type public.contact_role as enum ('owner', 'signer', 'contact');
create type public.application_stage as enum (
  'draft', 'sent', 'in_progress', 'docs_complete', 'signed', 'submitted', 'underwriting',
  'stips', 'approved', 'installing', 'live', 'inactive', 'declined', 'withdrawn', 'on_hold'
);
create type public.document_request_status as enum (
  'missing', 'received', 'ai_checked', 'needs_redo', 'accepted', 'waived'
);
create type public.document_source as enum ('portal', 'email', 'staff', 'iris');
create type public.message_direction as enum ('out', 'in');
create type public.message_channel as enum ('email', 'sms', 'note');
create type public.message_status as enum (
  'draft', 'pending_approval', 'queued', 'sent', 'delivered', 'bounced', 'failed', 'received'
);
create type public.approval_kind as enum ('message', 'stip_draft', 'document', 'bank_submission', 'stage_change');
create type public.approval_status as enum ('pending', 'approved', 'rejected', 'edited');
create type public.stipulation_status as enum ('new', 'drafted', 'approved', 'sent_to_merchant', 'resolved');
create type public.activation_state as enum ('never', 'stopped', 'declining', 'healthy');

-- ---------------------------------------------------------------------------
-- Org settings (key/value per org). Needed by the access helpers below.
-- ---------------------------------------------------------------------------
create table public.settings (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  key text not null,
  value jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (org_id, key)
);
alter table public.settings enable row level security;

-- ---------------------------------------------------------------------------
-- People: outside sales agents
-- ---------------------------------------------------------------------------
create table public.agents (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  profile_id uuid not null unique references public.profiles (id) on delete cascade,
  company text,
  commission_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index agents_org_idx on public.agents (org_id);
alter table public.agents enable row level security;

-- ---------------------------------------------------------------------------
-- Rules engine (config)
-- ---------------------------------------------------------------------------
create table public.business_types (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  key text not null,
  label text not null,
  risk_tier text not null default 'standard',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (org_id, key)
);
alter table public.business_types enable row level security;

create table public.banks (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null,
  kind public.bank_kind not null,
  app_type public.bank_app_type not null,
  submission_email text,
  portal_url text,
  requires_processing_history_months int not null default 0,
  sender_domains text[] not null default '{}',
  notes text,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index banks_org_idx on public.banks (org_id);
alter table public.banks enable row level security;

create table public.document_types (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  key text not null,
  label text not null,
  instructions_md text not null default '',
  accepted_mime text[] not null default array['application/pdf', 'image/png', 'image/jpeg'],
  max_files int not null default 5,
  ai_checks jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (org_id, key)
);
alter table public.document_types enable row level security;

create table public.routing_rules (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  priority int not null default 100,
  conditions jsonb not null default '{}'::jsonb,
  bank_ids uuid[] not null default '{}',
  document_type_keys text[] not null default '{}',
  notes text,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index routing_rules_org_idx on public.routing_rules (org_id, priority);
alter table public.routing_rules enable row level security;

create table public.bank_document_requirements (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  bank_id uuid not null references public.banks (id) on delete cascade,
  document_type_key text not null,
  condition jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index bank_document_requirements_bank_idx on public.bank_document_requirements (bank_id);
alter table public.bank_document_requirements enable row level security;

create table public.bank_pdf_templates (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  bank_id uuid not null references public.banks (id) on delete cascade,
  storage_path text not null,
  field_map jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.bank_pdf_templates enable row level security;

-- ---------------------------------------------------------------------------
-- Applications
-- ---------------------------------------------------------------------------
create table public.merchants (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  dba text not null,
  legal_name text,
  business_type_key text,
  website text,
  iris_lead_id text,
  rep_profile_id uuid references public.profiles (id) on delete set null,
  agent_id uuid references public.agents (id) on delete set null,
  status text not null default 'active',
  date_of_birth_month_day text check (date_of_birth_month_day ~ '^(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$'),
  tags text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index merchants_org_idx on public.merchants (org_id);
create index merchants_rep_idx on public.merchants (rep_profile_id);
create index merchants_agent_idx on public.merchants (agent_id);
alter table public.merchants enable row level security;

create table public.merchant_contacts (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  name text not null,
  email text,
  phone text,
  role public.contact_role not null default 'contact',
  ownership_pct numeric(5, 2) check (ownership_pct between 0 and 100),
  sms_consent boolean not null default false,
  sms_consent_at timestamptz,
  email_opt_out boolean not null default false,
  user_id uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index merchant_contacts_merchant_idx on public.merchant_contacts (merchant_id);
create index merchant_contacts_user_idx on public.merchant_contacts (user_id);
alter table public.merchant_contacts enable row level security;

create table public.applications (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  funding_monthly_estimate numeric(14, 2),
  has_processing_history boolean not null default false,
  requested_accounts int not null default 1,
  stage public.application_stage not null default 'draft',
  stage_changed_at timestamptz not null default now(),
  known_slow boolean not null default false,
  known_slow_until date,
  owner_profile_id uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index applications_merchant_idx on public.applications (merchant_id);
create index applications_org_stage_idx on public.applications (org_id, stage);
alter table public.applications enable row level security;

create table public.application_banks (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  application_id uuid not null references public.applications (id) on delete cascade,
  bank_id uuid not null references public.banks (id) on delete restrict,
  status text not null default 'pending',
  submitted_at timestamptz,
  bank_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index application_banks_app_idx on public.application_banks (application_id);
alter table public.application_banks enable row level security;

create table public.document_requests (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  application_id uuid not null references public.applications (id) on delete cascade,
  document_type_key text not null,
  required boolean not null default true,
  status public.document_request_status not null default 'missing',
  waived_reason text,
  redo_reason_code text,
  ai_result jsonb,
  accepted_by uuid references public.profiles (id) on delete set null,
  accepted_at timestamptz,
  contact_id uuid references public.merchant_contacts (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index document_requests_app_idx on public.document_requests (application_id);
alter table public.document_requests enable row level security;

create table public.documents (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  document_request_id uuid not null references public.document_requests (id) on delete cascade,
  storage_path text not null,
  filename text not null,
  mime text not null,
  size bigint not null check (size >= 0),
  sha256 text,
  uploaded_by uuid references auth.users (id) on delete set null,
  source public.document_source not null default 'portal',
  iris_document_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index documents_request_idx on public.documents (document_request_id);
alter table public.documents enable row level security;

create table public.application_form_data (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  application_id uuid not null unique references public.applications (id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  version int not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.application_form_data enable row level security;

-- ---------------------------------------------------------------------------
-- Messaging and conversations
-- ---------------------------------------------------------------------------
create table public.voice_profiles (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  profile_id uuid references public.profiles (id) on delete set null,
  examples text[] not null default '{}',
  style_notes text,
  banned_phrases text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.voice_profiles enable row level security;

create table public.templates (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  key text not null,
  channel public.message_channel not null,
  subject text,
  body text not null,
  voice_profile_id uuid references public.voice_profiles (id) on delete set null,
  auto_approve boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (org_id, key, channel)
);
alter table public.templates enable row level security;

create table public.threads (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  merchant_id uuid references public.merchants (id) on delete set null,
  bank_id uuid references public.banks (id) on delete set null,
  thread_token text not null unique default encode(extensions.gen_random_bytes(12), 'hex'),
  subject text,
  last_message_at timestamptz,
  needs_reply boolean not null default false,
  assigned_profile_id uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index threads_merchant_idx on public.threads (merchant_id);
alter table public.threads enable row level security;

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  thread_id uuid not null references public.threads (id) on delete cascade,
  direction public.message_direction not null,
  channel public.message_channel not null,
  "from" text,
  "to" text,
  cc text,
  subject text,
  body_text text,
  body_html text,
  provider_message_id text,
  rfc_message_id text,
  in_reply_to text,
  status public.message_status not null default 'draft',
  match_confidence numeric(4, 3),
  matched_by text,
  sent_by_profile_id uuid references public.profiles (id) on delete set null,
  approved_by uuid references public.profiles (id) on delete set null,
  approved_at timestamptz,
  ai_generated boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index messages_thread_idx on public.messages (thread_id);
alter table public.messages enable row level security;

create table public.message_attachments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  message_id uuid not null references public.messages (id) on delete cascade,
  storage_path text not null,
  filename text not null,
  mime text,
  filed_to_document_request_id uuid references public.document_requests (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index message_attachments_message_idx on public.message_attachments (message_id);
alter table public.message_attachments enable row level security;

create table public.unmatched_inbound (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  channel public.message_channel not null,
  raw_meta jsonb not null default '{}'::jsonb,
  resolved_thread_id uuid references public.threads (id) on delete set null,
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.unmatched_inbound enable row level security;

-- ---------------------------------------------------------------------------
-- Ladders and approvals
-- ---------------------------------------------------------------------------
create table public.ladders (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  key text not null,
  steps jsonb not null default '[]'::jsonb,
  stop_on text[] not null default array['reply', 'upload', 'stage_change'],
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (org_id, key)
);
alter table public.ladders enable row level security;

create table public.ladder_enrollments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  application_id uuid references public.applications (id) on delete cascade,
  merchant_id uuid references public.merchants (id) on delete cascade,
  ladder_key text not null,
  step_index int not null default 0,
  next_run_at timestamptz,
  paused boolean not null default false,
  pause_reason text,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (application_id is not null or merchant_id is not null)
);
alter table public.ladder_enrollments enable row level security;

create table public.approvals (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  kind public.approval_kind not null,
  ref_table text not null,
  ref_id uuid not null,
  status public.approval_status not null default 'pending',
  payload jsonb not null default '{}'::jsonb,
  decided_by uuid references public.profiles (id) on delete set null,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index approvals_ref_idx on public.approvals (ref_table, ref_id);
create index approvals_org_status_idx on public.approvals (org_id, status);
alter table public.approvals enable row level security;

-- ---------------------------------------------------------------------------
-- Stipulations
-- ---------------------------------------------------------------------------
create table public.stipulations (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  application_id uuid not null references public.applications (id) on delete cascade,
  bank_id uuid references public.banks (id) on delete set null,
  source_message_id uuid references public.messages (id) on delete set null,
  raw_text text,
  items jsonb not null default '[]'::jsonb,
  status public.stipulation_status not null default 'new',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.stipulations enable row level security;

-- ---------------------------------------------------------------------------
-- Activation and growth
-- ---------------------------------------------------------------------------
create table public.processing_snapshots (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  period_start date not null,
  period_end date not null,
  volume numeric(14, 2) not null default 0,
  txn_count int not null default 0,
  source text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index processing_snapshots_merchant_idx on public.processing_snapshots (merchant_id, period_start);
alter table public.processing_snapshots enable row level security;

create table public.activation_status (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  merchant_id uuid not null unique references public.merchants (id) on delete cascade,
  state public.activation_state not null,
  revenue_at_risk_est numeric(12, 2),
  reason_code text check (reason_code in
    ('backup_mid', 'launch_delayed', 'agent_steering', 'out_of_business', 'switched_rates', 'other')),
  reason_note text,
  last_checked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.activation_status enable row level security;

create table public.surveys (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  score int check (score between 0 and 10),
  comment text,
  sent_at timestamptz,
  answered_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.surveys enable row level security;

create table public.referrals (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  from_merchant_id uuid not null references public.merchants (id) on delete cascade,
  name text not null,
  email text,
  phone text,
  status text not null default 'new',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.referrals enable row level security;

create table public.journeys (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  merchant_id uuid not null references public.merchants (id) on delete cascade,
  key text not null,
  next_touch_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.journeys enable row level security;

-- ---------------------------------------------------------------------------
-- System
-- ---------------------------------------------------------------------------
create table public.audit_log (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  actor uuid,
  action text not null,
  "table" text not null,
  record_id uuid,
  diff jsonb,
  at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index audit_log_org_at_idx on public.audit_log (org_id, at desc);
alter table public.audit_log enable row level security;

-- Dev only: what the fake adapters "sent". Written with the service role.
create table public.fake_outbox (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  adapter text not null,
  operation text not null,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index fake_outbox_org_idx on public.fake_outbox (org_id, created_at desc);
alter table public.fake_outbox enable row level security;

-- ---------------------------------------------------------------------------
-- updated_at triggers on every table above
-- ---------------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array[
    'settings', 'agents', 'business_types', 'banks', 'document_types', 'routing_rules',
    'bank_document_requirements', 'bank_pdf_templates', 'merchants', 'merchant_contacts',
    'applications', 'application_banks', 'document_requests', 'documents', 'application_form_data',
    'voice_profiles', 'templates', 'threads', 'messages', 'message_attachments', 'unmatched_inbound',
    'ladders', 'ladder_enrollments', 'approvals', 'stipulations', 'processing_snapshots',
    'activation_status', 'surveys', 'referrals', 'journeys', 'audit_log', 'fake_outbox'
  ] loop
    execute format(
      'create trigger %I before update on public.%I for each row execute function public.set_updated_at()',
      t || '_updated_at', t);
  end loop;
end;
$$;
