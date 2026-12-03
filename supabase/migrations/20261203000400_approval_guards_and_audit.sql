-- M0 · Server-side approval guards and audit trail.
--
-- The AI (or any non-human caller such as an edge function on the service role)
-- never sends an AI-written message, accepts a document, submits to a bank or
-- closes a deal without an approved row in public.approvals. These triggers run
-- for every role, including service_role, so the rule cannot be skipped by a UI bug.

create or replace function public.has_approval(
  p_kind public.approval_kind, p_ref_table text, p_ref_id uuid
)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.approvals ap
    where ap.kind = p_kind
      and ap.ref_table = p_ref_table
      and ap.ref_id = p_ref_id
      and ap.status in ('approved', 'edited')
      and ap.decided_by is not null
  )
$$;
revoke execute on function public.has_approval(public.approval_kind, text, uuid) from public, anon;
grant execute on function public.has_approval(public.approval_kind, text, uuid) to authenticated, service_role;

-- A "human manager" is a signed-in owner/admin/ops user (auth.uid() present).
create or replace function public.is_human_manager()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select auth.uid() is not null and public.is_manager()
$$;
revoke execute on function public.is_human_manager() from public, anon;
grant execute on function public.is_human_manager() to authenticated, service_role;

-- 1) AI-written messages cannot leave draft/pending_approval without approval.
create or replace function public.guard_message_send()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.direction = 'out'
     and new.ai_generated
     and new.status in ('queued', 'sent', 'delivered')
     and (tg_op = 'INSERT' or old.status is distinct from new.status)
     and not public.has_approval('message', 'messages', new.id)
     and not public.has_approval('stip_draft', 'messages', new.id) then
    raise exception 'approval required: AI-generated message % cannot be sent without an approved approvals row', new.id
      using errcode = 'P0001', hint = 'approval_required';
  end if;
  return new;
end;
$$;
create trigger messages_guard_send before insert or update on public.messages
  for each row execute function public.guard_message_send();

-- 2) Only a human (owner/admin/ops) or an approved approvals row can accept a document.
create or replace function public.guard_document_accept()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'accepted'
     and (tg_op = 'INSERT' or old.status is distinct from new.status) then
    if public.is_human_manager() then
      new.accepted_by := coalesce(new.accepted_by, public.current_profile_id());
      new.accepted_at := coalesce(new.accepted_at, now());
    elsif not public.has_approval('document', 'document_requests', new.id) then
      raise exception 'approval required: document request % can only be accepted by a human', new.id
        using errcode = 'P0001', hint = 'approval_required';
    end if;
  end if;
  return new;
end;
$$;
create trigger document_requests_guard_accept before insert or update on public.document_requests
  for each row execute function public.guard_document_accept();

-- 3) Bank submission requires an approved bank_submission approval.
create or replace function public.guard_bank_submission()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'submitted'
     and (tg_op = 'INSERT' or old.status is distinct from new.status)
     and not public.has_approval('bank_submission', 'application_banks', new.id) then
    raise exception 'approval required: bank submission % needs an approved approvals row', new.id
      using errcode = 'P0001', hint = 'approval_required';
  end if;
  return new;
end;
$$;
create trigger application_banks_guard_submit before insert or update on public.application_banks
  for each row execute function public.guard_bank_submission();

-- 4) Closing a deal (approved/declined/withdrawn/live) by a non-human needs a stage_change approval.
--    Applies to stage transitions (updates). Track stage_changed_at at the same time.
create or replace function public.guard_stage_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.stage is distinct from old.stage then
    new.stage_changed_at := now();
    if new.stage in ('approved', 'declined', 'withdrawn', 'live')
       and not public.is_human_manager()
       and not public.has_approval('stage_change', 'applications', new.id) then
      raise exception 'approval required: moving application % to % needs a human', new.id, new.stage
        using errcode = 'P0001', hint = 'approval_required';
    end if;
  end if;
  return new;
end;
$$;
create trigger applications_guard_stage before update on public.applications
  for each row execute function public.guard_stage_change();

-- ---------------------------------------------------------------------------
-- Audit log
-- ---------------------------------------------------------------------------
-- Row-change audit: records which columns changed (names only for private
-- tables, so personal data is not copied into the log).
create or replace function public.audit_row_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_new jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  v_old jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  v_changed text[];
  v_diff jsonb;
begin
  if tg_op = 'UPDATE' then
    select array_agg(k order by k) into v_changed
    from jsonb_object_keys(v_new) k
    where k <> 'updated_at' and v_new -> k is distinct from v_old -> k;
    if v_changed is null then
      return new;
    end if;
    v_diff := jsonb_build_object('changed', to_jsonb(v_changed));
    if 'status' = any (v_changed) then
      v_diff := v_diff || jsonb_build_object('status', jsonb_build_array(v_old -> 'status', v_new -> 'status'));
    end if;
    if 'stage' = any (v_changed) then
      v_diff := v_diff || jsonb_build_object('stage', jsonb_build_array(v_old -> 'stage', v_new -> 'stage'));
    end if;
  else
    v_diff := '{}'::jsonb;
  end if;

  insert into public.audit_log (org_id, actor, action, "table", record_id, diff)
  values (
    coalesce((v_new ->> 'org_id')::uuid, (v_old ->> 'org_id')::uuid),
    auth.uid(),
    lower(tg_op),
    tg_table_name,
    coalesce((v_new ->> 'id')::uuid, (v_old ->> 'id')::uuid),
    v_diff
  );
  return coalesce(new, old);
end;
$$;

do $$
declare t text;
begin
  foreach t in array array[
    'profiles', 'applications', 'application_banks', 'document_requests', 'documents',
    'approvals', 'messages', 'settings', 'routing_rules', 'stipulations'
  ] loop
    execute format(
      'create trigger %I after insert or update or delete on public.%I for each row execute function public.audit_row_change()',
      t || '_audit', t);
  end loop;
end;
$$;

-- Explicit audit entries (document views/downloads, signed URL issues). Called by
-- edge functions with the service role, or by signed-in staff for their own actions.
create or replace function public.write_audit(
  p_org_id uuid, p_action text, p_table text, p_record_id uuid, p_diff jsonb default '{}'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare v_id uuid;
begin
  if auth.uid() is not null and p_org_id is distinct from public.current_org() then
    raise exception 'cannot write audit entries for another org' using errcode = '42501';
  end if;
  insert into public.audit_log (org_id, actor, action, "table", record_id, diff)
  values (p_org_id, auth.uid(), p_action, p_table, p_record_id, coalesce(p_diff, '{}'::jsonb))
  returning id into v_id;
  return v_id;
end;
$$;
revoke execute on function public.write_audit(uuid, text, text, uuid, jsonb) from public, anon;
grant execute on function public.write_audit(uuid, text, text, uuid, jsonb) to authenticated, service_role;
