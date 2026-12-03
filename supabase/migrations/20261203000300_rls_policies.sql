-- M0 · Access helpers and RLS policies for the core schema.
--
-- Who sees what (BUILD-SPEC Section 5):
--   owner/admin/ops  everything in their org (admin tables: owner/admin write)
--   rep              own merchants only, or all when setting reps_see_all_merchants = true
--   installer        merchants/applications/contacts/banks read-only; no documents, messages or AI results
--   agent            nothing directly; status-only view of their own deals via public.agent_deals()
--   merchant         own merchant, contacts, applications, uploads; document slots via
--                    public.portal_document_requests() (no AI results, no internal notes, no bank details)

-- ---------------------------------------------------------------------------
-- Access helpers (SECURITY DEFINER so they can read across RLS without recursion)
-- ---------------------------------------------------------------------------
create or replace function public.org_setting(p_key text)
returns jsonb
language sql stable security definer
set search_path = ''
as $$
  select s.value from public.settings s
  where s.org_id = public.current_org() and s.key = p_key
$$;

create or replace function public.my_agent_id()
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select a.id from public.agents a where a.profile_id = public.current_profile_id()
$$;

-- Merchants the signed-in merchant user belongs to (via merchant_contacts.user_id).
create or replace function public.my_merchant_ids()
returns setof uuid
language sql stable security definer
set search_path = ''
as $$
  select mc.merchant_id from public.merchant_contacts mc
  where mc.user_id = auth.uid() and auth.uid() is not null
$$;

-- Staff read access to a merchant. p_private = documents, messages, form data, AI results.
create or replace function public.staff_can_read_merchant(p_merchant_id uuid, p_private boolean default false)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.merchants m
    where m.id = p_merchant_id
      and m.org_id = public.current_org()
      and (
        public.is_manager()
        or (public.has_role('installer') and not p_private)
        or (public.has_role('rep') and (
              m.rep_profile_id = public.current_profile_id()
              or coalesce((public.org_setting('reps_see_all_merchants'))::boolean, false)))
      )
  )
$$;

-- Staff write access to a merchant's records. Installers are read-only in M0.
create or replace function public.staff_can_write_merchant(p_merchant_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.merchants m
    where m.id = p_merchant_id
      and m.org_id = public.current_org()
      and (
        public.is_manager()
        or (public.has_role('rep') and m.rep_profile_id = public.current_profile_id())
      )
  )
$$;

create or replace function public.application_merchant_id(p_application_id uuid)
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select a.merchant_id from public.applications a where a.id = p_application_id
$$;

create or replace function public.document_request_application_id(p_document_request_id uuid)
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select d.application_id from public.document_requests d where d.id = p_document_request_id
$$;

-- Threads with no merchant (bank-only threads) are visible to managers only.
create or replace function public.staff_can_read_thread(p_thread_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.threads t
    where t.id = p_thread_id
      and t.org_id = public.current_org()
      and case when t.merchant_id is null then public.is_manager()
               else public.staff_can_read_merchant(t.merchant_id, true) end
  )
$$;

create or replace function public.staff_can_write_thread(p_thread_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.threads t
    where t.id = p_thread_id
      and t.org_id = public.current_org()
      and case when t.merchant_id is null then public.is_manager()
               else public.staff_can_write_merchant(t.merchant_id) end
  )
$$;

create or replace function public.message_thread_id(p_message_id uuid)
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select m.thread_id from public.messages m where m.id = p_message_id
$$;

do $$
declare f text;
begin
  foreach f in array array[
    'public.org_setting(text)', 'public.my_agent_id()', 'public.my_merchant_ids()',
    'public.staff_can_read_merchant(uuid, boolean)', 'public.staff_can_write_merchant(uuid)',
    'public.application_merchant_id(uuid)', 'public.document_request_application_id(uuid)',
    'public.staff_can_read_thread(uuid)', 'public.staff_can_write_thread(uuid)',
    'public.message_thread_id(uuid)'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- Settings: staff read, owner/admin write
-- ---------------------------------------------------------------------------
create policy settings_select on public.settings for select to authenticated
  using (org_id = public.current_org() and public.is_staff());
create policy settings_write on public.settings for all to authenticated
  using (org_id = public.current_org() and public.is_admin())
  with check (org_id = public.current_org() and public.is_admin());

-- ---------------------------------------------------------------------------
-- Agents: staff read org, agent reads own row, owner/admin write
-- ---------------------------------------------------------------------------
create policy agents_select on public.agents for select to authenticated
  using (
    (org_id = public.current_org() and public.is_staff())
    or profile_id = public.current_profile_id()
  );
create policy agents_write on public.agents for all to authenticated
  using (org_id = public.current_org() and public.is_admin())
  with check (org_id = public.current_org() and public.is_admin());

-- ---------------------------------------------------------------------------
-- Config tables: staff read, managers (owner/admin/ops) write
-- ---------------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array[
    'business_types', 'banks', 'document_types', 'routing_rules', 'bank_document_requirements',
    'bank_pdf_templates', 'voice_profiles', 'templates', 'ladders'
  ] loop
    execute format($p$
      create policy %1$I on public.%2$I for select to authenticated
        using (org_id = public.current_org() and public.is_staff())
    $p$, t || '_select', t);
    execute format($p$
      create policy %1$I on public.%2$I for all to authenticated
        using (org_id = public.current_org() and public.is_manager())
        with check (org_id = public.current_org() and public.is_manager())
    $p$, t || '_write', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- Merchant-scoped tables
-- ---------------------------------------------------------------------------
-- merchants
create policy merchants_select_staff on public.merchants for select to authenticated
  using (org_id = public.current_org() and public.staff_can_read_merchant(id));
create policy merchants_select_merchant on public.merchants for select to authenticated
  using (id in (select public.my_merchant_ids()));
create policy merchants_insert on public.merchants for insert to authenticated
  with check (
    org_id = public.current_org()
    and (public.is_manager() or (public.has_role('rep') and rep_profile_id = public.current_profile_id()))
  );
create policy merchants_update on public.merchants for update to authenticated
  using (org_id = public.current_org() and public.staff_can_write_merchant(id))
  with check (org_id = public.current_org() and public.staff_can_write_merchant(id));
create policy merchants_delete on public.merchants for delete to authenticated
  using (org_id = public.current_org() and public.is_admin());

-- merchant_contacts
create policy merchant_contacts_select_staff on public.merchant_contacts for select to authenticated
  using (org_id = public.current_org() and public.staff_can_read_merchant(merchant_id));
create policy merchant_contacts_select_merchant on public.merchant_contacts for select to authenticated
  using (merchant_id in (select public.my_merchant_ids()));
create policy merchant_contacts_write on public.merchant_contacts for all to authenticated
  using (org_id = public.current_org() and public.staff_can_write_merchant(merchant_id))
  with check (org_id = public.current_org() and public.staff_can_write_merchant(merchant_id));

-- Activation and growth tables (merchant_id column; staff only)
do $$
declare t text;
begin
  foreach t in array array['processing_snapshots', 'activation_status', 'surveys', 'journeys'] loop
    execute format($p$
      create policy %1$I on public.%2$I for select to authenticated
        using (org_id = public.current_org() and public.staff_can_read_merchant(merchant_id))
    $p$, t || '_select', t);
    execute format($p$
      create policy %1$I on public.%2$I for all to authenticated
        using (org_id = public.current_org() and public.staff_can_write_merchant(merchant_id))
        with check (org_id = public.current_org() and public.staff_can_write_merchant(merchant_id))
    $p$, t || '_write', t);
  end loop;
end;
$$;

create policy referrals_select on public.referrals for select to authenticated
  using (org_id = public.current_org() and public.staff_can_read_merchant(from_merchant_id));
create policy referrals_write on public.referrals for all to authenticated
  using (org_id = public.current_org() and public.staff_can_write_merchant(from_merchant_id))
  with check (org_id = public.current_org() and public.staff_can_write_merchant(from_merchant_id));

-- ---------------------------------------------------------------------------
-- Application-scoped tables
-- ---------------------------------------------------------------------------
-- applications
create policy applications_select_staff on public.applications for select to authenticated
  using (org_id = public.current_org() and public.staff_can_read_merchant(merchant_id));
create policy applications_select_merchant on public.applications for select to authenticated
  using (merchant_id in (select public.my_merchant_ids()));
create policy applications_write on public.applications for all to authenticated
  using (org_id = public.current_org() and public.staff_can_write_merchant(merchant_id))
  with check (org_id = public.current_org() and public.staff_can_write_merchant(merchant_id));

-- application_banks (bank details are staff only; merchants get bank names in M2 via RPC)
create policy application_banks_select on public.application_banks for select to authenticated
  using (org_id = public.current_org()
         and public.staff_can_read_merchant(public.application_merchant_id(application_id)));
create policy application_banks_write on public.application_banks for all to authenticated
  using (org_id = public.current_org()
         and public.staff_can_write_merchant(public.application_merchant_id(application_id)))
  with check (org_id = public.current_org()
         and public.staff_can_write_merchant(public.application_merchant_id(application_id)));

-- Private application tables: staff with private access only (not installers).
do $$
declare t text;
begin
  foreach t in array array['document_requests', 'application_form_data', 'stipulations'] loop
    execute format($p$
      create policy %1$I on public.%2$I for select to authenticated
        using (org_id = public.current_org()
               and public.staff_can_read_merchant(public.application_merchant_id(application_id), true))
    $p$, t || '_select', t);
    execute format($p$
      create policy %1$I on public.%2$I for all to authenticated
        using (org_id = public.current_org()
               and public.staff_can_write_merchant(public.application_merchant_id(application_id)))
        with check (org_id = public.current_org()
               and public.staff_can_write_merchant(public.application_merchant_id(application_id)))
    $p$, t || '_write', t);
  end loop;
end;
$$;

-- Merchants read (not write, in M0) their own form data.
create policy application_form_data_select_merchant on public.application_form_data for select to authenticated
  using (public.application_merchant_id(application_id) in (select public.my_merchant_ids()));

-- documents
create policy documents_select_staff on public.documents for select to authenticated
  using (org_id = public.current_org()
         and public.staff_can_read_merchant(
               public.application_merchant_id(public.document_request_application_id(document_request_id)), true));
create policy documents_select_merchant on public.documents for select to authenticated
  using (public.application_merchant_id(public.document_request_application_id(document_request_id))
         in (select public.my_merchant_ids()));
create policy documents_write on public.documents for all to authenticated
  using (org_id = public.current_org()
         and public.staff_can_write_merchant(
               public.application_merchant_id(public.document_request_application_id(document_request_id))))
  with check (org_id = public.current_org()
         and public.staff_can_write_merchant(
               public.application_merchant_id(public.document_request_application_id(document_request_id))));

-- ladder_enrollments (application_id or merchant_id)
create policy ladder_enrollments_select on public.ladder_enrollments for select to authenticated
  using (org_id = public.current_org()
         and public.staff_can_read_merchant(coalesce(merchant_id, public.application_merchant_id(application_id))));
create policy ladder_enrollments_write on public.ladder_enrollments for all to authenticated
  using (org_id = public.current_org()
         and public.staff_can_write_merchant(coalesce(merchant_id, public.application_merchant_id(application_id))))
  with check (org_id = public.current_org()
         and public.staff_can_write_merchant(coalesce(merchant_id, public.application_merchant_id(application_id))));

-- ---------------------------------------------------------------------------
-- Conversations
-- ---------------------------------------------------------------------------
create policy threads_select on public.threads for select to authenticated
  using (org_id = public.current_org() and public.staff_can_read_thread(id));
create policy threads_insert on public.threads for insert to authenticated
  with check (org_id = public.current_org()
              and case when merchant_id is null then public.is_manager()
                       else public.staff_can_write_merchant(merchant_id) end);
create policy threads_update on public.threads for update to authenticated
  using (org_id = public.current_org() and public.staff_can_write_thread(id))
  with check (org_id = public.current_org()
              and case when merchant_id is null then public.is_manager()
                       else public.staff_can_write_merchant(merchant_id) end);

create policy messages_select on public.messages for select to authenticated
  using (org_id = public.current_org() and public.staff_can_read_thread(thread_id));
create policy messages_write on public.messages for all to authenticated
  using (org_id = public.current_org() and public.staff_can_write_thread(thread_id))
  with check (org_id = public.current_org() and public.staff_can_write_thread(thread_id));

create policy message_attachments_select on public.message_attachments for select to authenticated
  using (org_id = public.current_org() and public.staff_can_read_thread(public.message_thread_id(message_id)));
create policy message_attachments_write on public.message_attachments for all to authenticated
  using (org_id = public.current_org() and public.staff_can_write_thread(public.message_thread_id(message_id)))
  with check (org_id = public.current_org() and public.staff_can_write_thread(public.message_thread_id(message_id)));

-- Managers only: unmatched inbound, approvals, fake outbox (read)
create policy unmatched_inbound_select on public.unmatched_inbound for select to authenticated
  using (org_id = public.current_org() and public.is_manager());
create policy unmatched_inbound_write on public.unmatched_inbound for update to authenticated
  using (org_id = public.current_org() and public.is_manager())
  with check (org_id = public.current_org() and public.is_manager());

create policy approvals_select on public.approvals for select to authenticated
  using (org_id = public.current_org() and public.is_manager());
create policy approvals_insert on public.approvals for insert to authenticated
  with check (org_id = public.current_org() and public.is_manager());
create policy approvals_update on public.approvals for update to authenticated
  using (org_id = public.current_org() and public.is_manager())
  with check (org_id = public.current_org() and public.is_manager());

create policy fake_outbox_select on public.fake_outbox for select to authenticated
  using (org_id = public.current_org() and public.is_manager());

-- audit_log: owner/admin read. No write policies: rows come only from
-- SECURITY DEFINER triggers/functions. Nobody can update or delete.
create policy audit_log_select on public.audit_log for select to authenticated
  using (org_id = public.current_org() and public.is_admin());

-- ---------------------------------------------------------------------------
-- Narrow read paths for outside users
-- ---------------------------------------------------------------------------

-- Agents: status only, no documents. Missing-document count is a number, not a list.
create or replace function public.agent_deals()
returns table (
  merchant_id uuid,
  application_id uuid,
  dba text,
  stage public.application_stage,
  days_in_stage int,
  missing_documents int
)
language sql stable security definer
set search_path = ''
as $$
  select m.id, a.id, m.dba, a.stage,
         (current_date - a.stage_changed_at::date)::int,
         (select count(*)::int from public.document_requests d
            where d.application_id = a.id and d.required
              and d.status in ('missing', 'needs_redo'))
  from public.merchants m
  join public.applications a on a.merchant_id = m.id
  where public.has_role('agent')
    and m.agent_id = public.my_agent_id()
    and m.org_id = public.current_org()
  order by a.stage_changed_at desc
$$;

-- Merchants: their document slots without AI results, acceptance details or internal notes.
create or replace function public.portal_document_requests(p_application_id uuid)
returns table (
  id uuid,
  document_type_key text,
  label text,
  instructions_md text,
  required boolean,
  status public.document_request_status,
  redo_reason_code text,
  contact_id uuid
)
language sql stable security definer
set search_path = ''
as $$
  select d.id, d.document_type_key, coalesce(dt.label, d.document_type_key),
         coalesce(dt.instructions_md, ''), d.required, d.status,
         case when d.status = 'needs_redo' then d.redo_reason_code end,
         d.contact_id
  from public.document_requests d
  left join public.document_types dt
    on dt.org_id = d.org_id and dt.key = d.document_type_key
  where d.application_id = p_application_id
    and public.application_merchant_id(p_application_id) in (select public.my_merchant_ids())
  order by d.created_at, d.document_type_key
$$;

revoke execute on function public.agent_deals() from public, anon;
revoke execute on function public.portal_document_requests(uuid) from public, anon;
grant execute on function public.agent_deals() to authenticated;
grant execute on function public.portal_document_requests(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Table privileges: no anon access to anything in public.
-- (RLS still applies to authenticated.)
-- ---------------------------------------------------------------------------
revoke all on all tables in schema public from anon;
alter default privileges in schema public revoke all on tables from anon;
