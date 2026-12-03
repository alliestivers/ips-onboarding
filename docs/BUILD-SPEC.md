# IPS Merchant Onboarding System: Build Spec v1 (for terminal agents)

**Owner:** Allie (The Allie Way). **Client:** IPS, a merchant services / payment processing agent office (ISO).
**Read this whole file before writing code.** It's the source of truth until replaced. Client-facing scope: `IPS-Merchant-Onboarding-System-Scope-v2.md`.

---

## 0. Ground rules for agents
1. **Build now, connect later.** No client accounts exist yet. Every outside service sits behind an **adapter interface** with a **fake implementation** that is the default. Real implementations switch on when their env vars are present. Nothing blocks on keys.
2. **No real merchant data, ever, during the build.** Seed data is synthetic. Never ask for, paste or commit real IDs, bank statements, EINs, card numbers or customer names.
3. **No real messages go out** unless `COMMS_MODE=live` *and* the recipient passes the comms gate (Section 9). Default `COMMS_MODE=log`, which records the message and sends nothing.
4. **Secrets live in Bitwarden Secrets Manager (BWS)** and are injected through env vars. Never in code, commits, `.env` files with real values, logs or chat. Commit only `.env.example` with placeholder names.
5. **The AI never acts alone on sensitive steps.** It doesn't send bank requests to merchants, close deals, submit to banks or accept documents without a human approval record. Enforce this in the database and server code, not just the UI.
6. **Every table has `org_id`** (multi-tenant ready) and row-level security (RLS) on from the first migration. No table ships without policies and a test.
7. Small PRs, one milestone task each. Run typecheck and the tests related to your change before you push. Write tests next to the code.
8. If something is ambiguous, pick the option most consistent with this spec, write it under **Assumptions** in the PR body, and keep going.

---

## 1. What we're building (summary)
A merchant onboarding and growth system that wraps around **IRIS CRM** (now NMI Merchant Central), which stays IPS's main record:
- **Routing:** business type × funding size × processing history → eligible bank(s) + required documents
- **Merchant portal:** one link per application, with a separate upload slot and status for each document, a progress bar, and invites for other owners
- **AI document check** on every upload
- **Follow-up ladder** by email and text, in Denise's voice, with stop rules
- **Conversations:** every message in and out, threaded per merchant (bank emails come in through a forwarding rule)
- **Stipulation inbox:** the AI breaks down bank requests and drafts the merchant message, and Denise approves it
- **Status sync** with IRIS and processors, and the install handoff to Jesse
- **Activation watch:** weekly inactive-merchant detection and win-back
- **Merchant love:** check-ins, surveys, referral asks, birthday cards
- **Agent portal** for outside sales agents
- **Staff command center:** approval queue, pipeline, dashboards

**People:** Dylan (owner, admin), Denise (operations lead, the main user, approves everything), Chris (admin), Jesse (installs), reps, outside agents, merchants.

---

## 2. Stack and repo
Match AllieWay's stack so its patterns carry over:
- **Frontend:** React 18 + TypeScript + Vite 5, Tailwind 3 + shadcn/ui (Radix), TanStack Query 5, react-router 6, react-hook-form + zod, recharts, lucide-react.
- **Backend:** Supabase: Postgres + RLS, Auth, private Storage, Edge Functions (Deno), pg_cron.
- **Tests:** vitest (frontend and shared logic), Deno tests for edge functions, Playwright for a few end-to-end flows.
- **Package manager:** bun.
- **Repo:** new private GitHub repo `ips-onboarding` owned by The Allie Way (the Allie Way owns the code; IPS owns its data and service accounts).
- **Hosting:** frontend on Cloudflare Pages (Allie Way account). Backend on a Supabase project in **IPS's** account, created later. Until then, everything runs on **local Supabase** (`supabase start`, Docker). Local Inbucket catches auth emails.
- **CI:** GitHub Actions runs typecheck, lint, vitest, Deno tests, and a migration lint (RLS enabled on every table).

```
ips-onboarding/
  CLAUDE.md                 # agent rules (Appendix A)
  .env.example
  src/
    app/                    # staff app (routes under /app)
    portal/                 # merchant portal (routes under /a/:applicationId)
    agent/                  # outside-agent portal (/partners)
    components/  hooks/  lib/
  supabase/
    migrations/  seed.sql
    functions/
      _shared/
        adapters/           # iris, sms, email, ai, esign, processors (interface + fake + real)
        rules/ ladder/ comms/ audit/ matching/
      <function-name>/index.ts
  e2e/
```

---

## 3. Building without accounts: adapters

Each adapter has an interface in `_shared/adapters/<name>/types.ts`, a `fake.ts` (default, deterministic, writes to a `fake_outbox` table so tests and the UI can inspect it), and a `real.ts` (enabled when its env vars are present and `<NAME>_MODE=real`). Selection lives in one factory: `getAdapter('sms')`.

| Adapter | Interface (minimum) | Fake behavior | Real implementation | Env vars | Unblocked by |
|---|---|---|---|---|---|
| **IRIS** | `upsertLead`, `updateLeadStatus`, `attachDocument`, `getLead`, `listMerchantsWithProcessing`, `sendForSignature?` | In-memory or DB store seeded with 30 synthetic leads; status changes logged | IRIS Open API (REST) | `IRIS_MODE`, `IRIS_BASE_URL`, `IRIS_API_TOKEN` | IRIS API check (Dylan) |
| **SMS** | `send(to, body, meta)`, `parseInbound(req)`, `parseStatus(req)` | Records to `fake_outbox`, simulates delivered status | Twilio Messaging (Messaging Service SID) | `SMS_MODE`, `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_MESSAGING_SERVICE_SID` | Twilio account + texting (A2P 10DLC) registration |
| **Email** | `send({from,to,replyTo,subject,html,text,attachments,headers})`, `parseInbound(req)`, `parseEvent(req)` | Records to `fake_outbox` | Mailgun send + inbound routes + event webhooks | `EMAIL_MODE`, `MAILGUN_API_KEY`, `MAILGUN_DOMAIN`, `MAILGUN_WEBHOOK_SIGNING_KEY`, `MAILGUN_REGION` | Mailgun + DNS |
| **AI** | `classifyDocument`, `extractFields`, `draftMessage`, `parseStipulation`, `matchMessage` | Rule-based canned outputs (by filename or keyword) so flows are testable | Anthropic Messages API. Models set in config (default drafting: `claude-sonnet-5-5`; classification: `claude-haiku-5-5`) | `AI_MODE`, `ANTHROPIC_API_KEY` | Anthropic account (Allie's own key may be used **with synthetic data only** during the build) |
| **E-sign** | `createEnvelope(pdf, signers)`, `getStatus`, `parseWebhook` | Marks signed after a simulated delay | IRIS e-signature or DocuSign (decide later) | `ESIGN_MODE`, provider keys | Decision + IRIS API |
| **Processor data** | `listActivity(merchantIds, range)` | Synthetic activity: some never processed, some stopped, some healthy | Maverick (via the IRIS data), Nexio, others; API or CSV report import | `PROCESSOR_<NAME>_*` | Dylan's processor list |
| **Card mail** (Phase 4) | `sendCard(address, design, message)` | Records | Print-and-mail API (choose later) | TBD | Phase 4 |

**CSV import fallback:** every processor also accepts a CSV upload in Admin (map columns once, then save the mapping). This path ships first because it works without any API.

---

## 4. Data model (first migrations)
All tables: `id uuid pk`, `org_id uuid not null`, `created_at`, `updated_at`. RLS on. Soft delete only where noted.

**Tenancy and people**
- `orgs` (name, branding json, settings json)
- `profiles` (user_id → auth.users, org_id, full_name, role enum: `owner|admin|ops|rep|installer|agent|merchant`, phone, email_signature, calendly_url)
- `agents` (outside sales agents: profile_id, company, commission notes)

**Rules engine**
- `business_types` (key, label, risk_tier)
- `banks` (name, kind: `acquirer|processor`, app_type: `online|pdf`, submission_email, portal_url, requires_processing_history_months, notes, active)
- `document_types` (key, label, instructions_md, accepted_mime, max_files, ai_checks json, e.g. `{expect:"bank_statement", months:3}`)
- `routing_rules` (priority, conditions json: `business_type_in`, `funding_min/max`, `has_processing_history`; outputs: `bank_ids[]`, `document_type_keys[]`, `notes`). Evaluated by a pure function in `_shared/rules/route.ts` (unit tested).
- `bank_document_requirements` (bank_id, document_type_key, condition json)

**Applications**
- `merchants` (dba, legal_name, business_type_key, website, iris_lead_id, rep_profile_id, agent_id, status, date_of_birth_month_day [for birthday cards, not the full DOB unless needed], tags)
- `merchant_contacts` (merchant_id, name, email, phone, role: `owner|signer|contact`, ownership_pct, sms_consent bool, sms_consent_at, email_opt_out, user_id for portal login)
- `applications` (merchant_id, funding_monthly_estimate, has_processing_history, requested_accounts int, stage enum: `draft|sent|in_progress|docs_complete|signed|submitted|underwriting|stips|approved|installing|live|inactive|declined|withdrawn|on_hold`, stage_changed_at, known_slow bool, known_slow_until, owner_profile_id)
- `application_banks` (application_id, bank_id, status, submitted_at, bank_reference)
- `document_requests` (application_id, document_type_key, required bool, status enum: `missing|received|ai_checked|needs_redo|accepted|waived`, waived_reason, ai_result json, accepted_by, accepted_at, contact_id null for owner-specific documents)
- `documents` (document_request_id, storage_path, filename, mime, size, sha256, uploaded_by, source: `portal|email|staff|iris`, iris_document_id)
- `application_form_data` (application_id, data jsonb, version), the single application form; per-bank PDF field maps live in `bank_pdf_templates`
- `bank_pdf_templates` (bank_id, storage_path, field_map json)

**Messaging and conversations**
- `threads` (merchant_id null, bank_id null, subject, last_message_at, needs_reply bool, assigned_profile_id)
- `messages` (thread_id, direction: `out|in`, channel: `email|sms|note`, from, to, cc, subject, body_text, body_html, provider_message_id, rfc_message_id, in_reply_to, status: `draft|pending_approval|queued|sent|delivered|bounced|failed|received`, match_confidence, matched_by, sent_by_profile_id, approved_by, approved_at, ai_generated bool)
- `message_attachments` (message_id, storage_path, filename, mime, filed_to_document_request_id)
- `unmatched_inbound` (raw metadata for the "Needs matching" list)
- `templates` (key, channel, subject, body, voice_profile_id)
- `voice_profiles` (profile_id, examples text[], style_notes, banned_phrases text[])

**Ladders and approvals**
- `ladders` (key, steps json: `[{day, channel, template_key}]`, stop_on: `reply|upload|stage_change`)
- `ladder_enrollments` (application_id or merchant_id, ladder_key, step_index, next_run_at, paused bool, pause_reason, completed_at)
- `approvals` (kind: `message|stip_draft|document|bank_submission|stage_change`, ref_table, ref_id, status: `pending|approved|rejected|edited`, payload, decided_by, decided_at). **Server code refuses to send anything requiring approval without a matching approved row.**

**Stipulations**
- `stipulations` (application_id, bank_id, source_message_id, raw_text, items json `[{ask, kind, already_on_file_document_id, flagged_reason}]`, status: `new|drafted|approved|sent_to_merchant|resolved`)

**Activation and growth**
- `processing_snapshots` (merchant_id, period_start, period_end, volume, txn_count, source)
- `activation_status` (merchant_id, state: `never|stopped|declining|healthy`, revenue_at_risk_est, reason_code, reason_note, last_checked_at)
- `surveys` (merchant_id, score, comment, sent_at, answered_at)
- `referrals` (from_merchant_id, name, email, phone, status)
- `journeys` (merchant_id, key, next_touch_at)

**System**
- `audit_log` (actor, action, table, record_id, diff json, at). Written by triggers on sensitive tables and by every view or download of a document.
- `settings` (org-level: quiet hours, ladder defaults, revenue per merchant estimate)
- `fake_outbox` (adapter, payload json); dev only

---

## 5. Security model
- **Roles** come from `profiles.role`. Helper SQL functions: `is_staff()`, `has_role(...)`, `current_org()`.
- **RLS:**
  - Staff see their org.
  - Reps see their own merchants (or all of them, if the org setting allows).
  - Agents see only applications where `agent_id` is theirs, with **status only and no document access** (until Dylan answers).
  - Merchants see only their own application and their own uploads. They can't see AI results, internal notes or bank info beyond the name.
- **Storage:** one private bucket `merchant-docs`, path `org/{org_id}/app/{application_id}/{document_request_id}/{uuid}`. Access only through signed URLs (5-minute expiry) issued by an edge function after an RLS check. Every download is written to the audit log.
- **Merchant auth:** Supabase Auth email OTP / magic link (SMS OTP later). Reminder links carry a fresh short-lived magic link (72 hours) that deep-links to a specific upload slot. No passwords.
- **Edge functions:** a JWT plus a role check inside the function. Cron functions require an `x-cron-secret`. Webhooks verify provider signatures (Twilio signature, Mailgun HMAC).
- **AI data handling:** send the minimum fields needed. Strip account numbers and SSNs before prompts where the check doesn't need them. Never log prompt or response bodies containing personal information; log only IDs and token counts.
- **Retention:** a setting (default `UNKNOWN`; pending IPS's answer). The purge job ships disabled.
- Encryption at rest is Supabase's default. Nothing sensitive goes in localStorage.

---

## 6. Rules engine (Milestone M1)
- `route(input) → { banks: Bank[], documents: DocRequirement[], warnings: string[] }`. Pure TypeScript, shared by the frontend preview and the backend, 100% unit tested.
- Input: business_type, funding_monthly_estimate, has_processing_history (+ months), requested_accounts, owners[].
- Base KYC (seed): `drivers_license` (per owner), `voided_check`, `articles_of_incorporation`, `bank_statements` (3 months), `processing_statements` (only when processing history = yes), `ein_letter` (marked "may be waived"). Funding ≥ $250K → add `profit_and_loss` and `balance_sheet`. Business type `nutra` → add `third_party_vendor_docs` (placeholder). Banks requiring processing history are excluded when there's none, with a warning.
- **Admin UI to edit the rules** (table editor plus a "test a scenario" panel showing the resulting banks and documents). Denise's real matrix gets loaded here later; seed data is placeholder and labeled as such.

---

## 7. Merchant portal (M2)
Route `/a/:applicationId` (needs the merchant session).
- Header with IPS branding, the merchant name, a progress bar ("4 of 7 done"), and Denise's photo, name and Calendly link.
- **Section 1, Application form:** one form, saved section by section, built from the zod schema in `lib/applicationSchema.ts` (business info, owners, banking, processing details). Required fields enforced. Save and resume.
- **Section 2, Documents:** one card per `document_request`. Each card shows: label, plain instructions, status chip, an upload control (multiple files, camera capture on mobile), a "Needs redo" reason when relevant, and a list of uploaded files. Cards for owner-specific documents show the owner's name.
- **Invite another owner:** creates a `merchant_contact` and sends a magic link that's limited to that owner's own document slots.
- **Section 3, Sign:** shows signature status per bank once the packages are ready.
- Accessibility: mobile-first, keyboard navigable, readable contrast, no horizontal scroll at 375px.

---

## 8. AI document check (M2)
On upload (storage trigger → queue → `doc-check` function):
1. Classify (is this the expected document type?), check it's readable, check dates (statement months cover the last N months, ID not expired), and check that name and business match `application_form_data`.
2. Write `ai_result` = `{verdict: pass|warn|fail, checks:[...], summary}` and set status to `ai_checked`. Status `needs_redo` happens **only** on a clear fail, and the merchant-facing reason comes from a fixed list (no free AI text shown to merchants).
3. Denise accepts or rejects in the approval queue. Only a human sets `accepted`.
Supported: PDF and images. Files over 20MB rejected with a friendly error.

---

## 9. Comms layer and gate (M2)
- `_shared/comms/send.ts` is the **only** way to send. It:
  - checks `COMMS_MODE` (`log|allowlist|live`), the allowlist, opt-outs, SMS consent and quiet hours (recipient's timezone; default 8am to 8pm),
  - refuses `ai_generated` messages that need approval and have none,
  - writes the `messages` row first, then calls the adapter, then updates the status,
  - for email: sets `from` = "Denise at IPS <denise@mail.{domain}>" (configurable) and `reply-to` = a per-thread address `reply+{thread_token}@mail.{domain}`, so replies thread automatically and are also forwarded to Denise's real inbox (configurable).
- Delivery and status webhooks update `messages.status`.
- Pattern to copy: AllieWay `supabase/functions/_shared/commsGate.ts` and `sms-queue-sweep` (quiet hours).

---

## 10. Follow-up ladder (M3)
- Default ladder `missing_docs` (editable in Admin): Day 0 email (application + checklist), Day 2 SMS, Day 4 email, Day 7 SMS, Day 10 email "Still with us?", then **move to the Decide list. No more sends, never auto-close.**
- Every message lists **only the items still missing**, each with a deep link to its slot.
- **Stop or pause rules:** an inbound reply on the thread pauses the ladder (resumes in 3 days if the issue isn't resolved), an upload re-checks the list (stops when complete), a stage change past `docs_complete` stops it, and `known_slow` pauses until `known_slow_until`.
- **Voice:** templates are written in Denise's voice. Optional AI rewrite via `draftMessage` with `voice_profile` (the examples go in later). AI-rewritten messages need approval until Denise turns on "auto-approve ladder messages" per template.
- **Cron:** `ladder-tick` runs every 15 minutes. It uses a lease so two runs can't overlap and caps how much it does per run (pattern: AllieWay `payment-recovery-tick` and `_shared/payments/ladder.ts`).
- **Daily digest** email to Denise and each rep: stuck applications, days in stage, what's missing.

---

## 11. Conversations (M3 merchant side, M4 bank side)
- **Outbound:** every send from Section 9 is logged automatically.
- **Inbound email:** a Mailgun route catches `reply+*@mail.{domain}` and `inbox@mail.{domain}` and posts to the `email-inbound` function. It verifies the signature, parses the message, stores attachments, and threads by `In-Reply-To` and the thread token. Pattern: AllieWay `supabase/functions/email-inbound-webhook`.
- **Bank emails:** Denise's mailbox forwards only matching sender domains (list kept in `banks.sender_domains[]`) to `inbox@mail.{domain}`. Handle the Gmail forwarding-confirmation email: store it and show the code to an admin.
- **Inbound SMS:** the Twilio webhook threads by phone number.
- **Matching** (`_shared/matching`), in order: thread token → contact email or phone → bank reference number found in the subject or body → DBA or legal name fuzzy match (AI `matchMessage` as a tiebreaker) → otherwise `unmatched_inbound`.
- **Attachments from merchants:** the AI suggests a `document_request` and files it as `received` (source `email`). Denise confirms.
- **UI:** `/app/conversations` with an all-messages list (filters: merchant, bank, channel, direction, status, needs_reply, assigned) plus a thread view with reply box (sends through comms), internal notes and delivery status. The merchant detail page has the same thread embedded. Follow the AllieWay admin list standard: sortable, resizable columns, header filters, a Columns menu, and a right-side drawer for detail.

---

## 12. Stipulation inbox (M4)
- Inbound bank messages classified as stips → create a `stipulations` row → AI `parseStipulation` splits it into items and flags `already_on_file` (by comparing against `documents`), `doesn't fit` and `internal comment`.
- AI drafts a merchant message in Denise's voice **without internal comments** → `approvals(kind=stip_draft)`.
- Denise approves, edits or rejects in one click. Once approved, the message sends and the `missing_docs`-style ladder `stip_followup` enrolls.
- Optional draft reply to the bank for flagged errors (also needs approval).
- Stage moves to `stips` automatically; back to `underwriting` when resolved (Denise confirms).

---

## 13. IRIS sync and status (M5, partly blocked on IRIS API)
- **Outbound:** on create or update of a merchant or application, upsert the IRIS lead; push stage changes; attach accepted documents (if the API supports document upload, IRIS can become the long-term document vault, so build `attachDocument` and a setting `store_documents_in: app|iris|both`).
- **Inbound:** poll (or webhook if available) for status changes and processing data. Never overwrite a human-set value without logging it. Conflicts go to an admin "Sync issues" list (pattern: AllieWay `ghl-reconcile`).
- **Bank submission package:** for PDF banks, fill `bank_pdf_templates` from the form data, merge the signed app and accepted documents into one PDF/zip, and draft the email to `banks.submission_email` → approval → send. Online banks: a "Copy link / Push" action where an adapter exists; otherwise a checklist.
- **Approved → install:** notify Jesse (email + in-app), send the welcome email, include a self-booking link (Calendly URL setting), and track `approved_at → installed_at → first_txn_at`.

---

## 14. Activation watch (M1 with fake/CSV data, real data in M5)
- `activation-tick` runs weekly (and on demand). It pulls `processing_snapshots` (Maverick via the IRIS adapter, others via CSV import or adapters) and sorts each merchant: `never` (live 14+ days, 0 transactions), `stopped` (0 transactions in the last 14 days after earlier activity), `declining` (volume down >50% vs. the prior 4 weeks), `healthy`. Thresholds are settings.
- `revenue_at_risk_est = settings.avg_revenue_per_merchant` (default $500), overridable per merchant.
- **Win-back ladder** (approval required at first) and **reason codes**: `backup_mid|launch_delayed|agent_steering|out_of_business|switched_rates|other`. Reports by agent and by bank.
- **Dashboard card:** inactive count, $ at risk per month, recovered this month.

---

## 15. Merchant love (M6)
Journeys after `first_txn_at`: day 7 check-in, day 30 check-in + survey, quarterly survey. Score ≥9 → referral ask with a referral form (`referrals`); ≤6 → alert Dylan. Birthday and holiday touches (digital by default; card-mail adapter later). Upsell offers triggered by volume growth or an anniversary (offers configurable in Admin; content `UNKNOWN`).

---

## 16. Agent portal (M6)
`/partners`: an agent submits a deal (merchant basics + contact), sees a list of their deals with stage, days in stage and missing-document count (no document access), and gets notified on approval. Invited by staff only.

---

## 17. Staff app pages
- `/app` **Today:** approval queue count, stuck applications, unmatched messages, inactive $ at risk
- `/app/approvals` **Approval queue:** messages, stip drafts, document accepts, bank submissions. Bulk approve for simple items.
- `/app/pipeline` **Pipeline:** list (admin standard) plus a kanban by stage, with days in stage
- `/app/merchants/:id` **Merchant detail:** application, documents (preview via signed URL), banks, thread, timeline, ladder state, activation
- `/app/conversations`
- `/app/activation`
- `/app/decide` **Decide list:** stale applications with keep / pause until / withdraw (human only)
- `/app/reports` **Dashboards:** time sent → docs complete → submitted → approved → first transaction; % complete on first submit; approval rate by bank; activation rate; inactive $; ladder effectiveness; by rep and agent
- `/app/admin`: rules, banks, document types, templates and voice, ladders, settings, users and roles, processor CSV imports, sync issues, audit log

---

## 18. Milestones and acceptance criteria

| # | Milestone | Blocked on accounts? | Done when |
|---|---|---|---|
| **M0** | Repo, CI, local Supabase, auth with roles, base schema + RLS + tests, adapter framework with fakes, seed data (1 org, staff users per role, 30 synthetic merchants across stages), CLAUDE.md | No | `bun run dev` + `supabase start` give a working login per role; the RLS test suite proves each role sees only what it should; CI green |
| **M1** | Rules engine + Admin editor + "test a scenario"; activation watch with fake and CSV data + dashboard card | No | Unit tests cover the rules; a CSV import creates snapshots and states; $ at risk shows |
| **M2** | Merchant portal, document slots, uploads to private storage, AI document check (fake + real adapter), comms layer + gate, magic-link reminders | No (fake comms) | Staff start an application → merchant link (captured in Inbucket) → form + uploads → statuses update → AI results show → Denise accepts → progress 100% → stage `docs_complete`. Playwright test covers it. |
| **M3** | Follow-up ladder, digest, Conversations (outbound + merchant replies + SMS inbound), Decide list | No (fake inbound posts) | A simulated reply pauses the ladder; an upload removes the item from the next reminder; nothing sends in `log` mode; every message shows in the thread |
| **M4** | Bank inbound + matching + unmatched list, stip parse + draft + approval → send → stip ladder | No (fake inbound) | A seeded stip email is matched, parsed, internal comment flagged, already-on-file document flagged; the draft can't send without approval (tested at the server) |
| **M5** | IRIS adapter (real), status sync, bank submission packages, install handoff, real processor data | **Yes: IRIS API, processor access** | Against IRIS sandbox or live in read-only first: lead upsert and status push verified on a test lead |
| **M6** | Merchant love, agent portal, full reports | No (fakes) | Survey ≥9 triggers a referral ask; an agent sees only their deals |
| **GO-LIVE** | Move to IPS's Supabase project, Cloudflare Pages, real Twilio/Mailgun/Anthropic keys via BWS, DNS, security review, `COMMS_MODE=allowlist` pilot with internal test merchants, then live | **Yes: all accounts** | Security review signed off; pilot passes; Denise trained |

**Order:** M0 → M1 → M2 → M3 → M4 → M6, with M5 slotted in the moment IRIS access is confirmed.

---

## 19. Env vars (`.env.example` names only)
```
APP_ORG_SLUG=ips
COMMS_MODE=log            # log | allowlist | live
COMMS_ALLOWLIST=          # comma-separated test emails/phones
IRIS_MODE=fake            IRIS_BASE_URL=            IRIS_API_TOKEN=
SMS_MODE=fake             TWILIO_ACCOUNT_SID=       TWILIO_AUTH_TOKEN=        TWILIO_MESSAGING_SERVICE_SID=
EMAIL_MODE=fake           MAILGUN_API_KEY=          MAILGUN_DOMAIN=           MAILGUN_REGION=us   MAILGUN_WEBHOOK_SIGNING_KEY=
AI_MODE=fake              ANTHROPIC_API_KEY=        AI_MODEL_DRAFT=claude-sonnet-5-5   AI_MODEL_CLASSIFY=claude-haiku-5-5
ESIGN_MODE=fake
CRON_SECRET=
PUBLIC_APP_URL=
```
Real values come from BWS (`bws run -- …`) or Supabase secrets. Never from a committed file.

---

## 20. Definition of done (every PR)
- Typecheck clean. Tests for the change are added and passing. RLS tests updated when a table changes.
- No secrets or real personal information in the diff. No `console.log` of personal information.
- Any send path goes through `comms/send.ts`. Any AI action that needs approval is enforced at the server.
- UI: mobile check at 375px for portal pages; admin lists follow the list standard.
- The PR body lists what changed, how it was tested, and assumptions.

---

## 21. Open items (update when IPS answers the kickoff doc)
IRIS API scope (documents? webhooks?) · Denise's real routing matrix · bank list + sender domains + PDF templates · processor access per processor · email system (Google vs. Microsoft, which affects the forwarding setup) · texting consent wording · document retention period · whether agents get document access · upsell offers · card preference (digital or mailed) · revenue per merchant average.

---

## 22. Patterns to borrow from the AllieWay repo (read-only reference)
`allieway/Allie-Way-Onboarding-Coaching-App`:
- Comms gate: `supabase/functions/_shared/commsGate.ts`
- Quiet-hours SMS queue: `supabase/functions/sms-queue-sweep`
- Day-based ladder + digest: `supabase/functions/payment-recovery-tick`, `supabase/functions/_shared/payments/ladder.ts`
- Inbound email threading: `supabase/functions/email-inbound-webhook`
- AI draft → human approve: `supabase/functions/stripe-dispute-draft`, `supabase/functions/email-approval-action`
- Voice rewrite: `supabase/functions/voice-check`
- Weekly health scoring with human override: `supabase/functions/health-rating-snapshot`
- Reconcile without clobbering: `supabase/functions/ghl-reconcile`
- Public forms: `supabase/functions/form-submit`
- Admin list standard: `src/hooks/useColumnWidths.tsx`, `useColumnVisibility.ts`, `useColumnOrder.ts`, `src/components/admin/ColumnFilterMenu*`, and the "Admin list-view standard" section of that repo's CLAUDE.md

Copy the patterns, not the code wholesale. That repo's coaching-specific dependencies don't belong here.

---

## Appendix A: Starter CLAUDE.md for `ips-onboarding`
```markdown
# ips-onboarding: agent rules
Read `docs/BUILD-SPEC.md` first. It is the source of truth.

- Adapters first: every outside service (IRIS, Twilio, Mailgun, Anthropic, e-sign, processors) goes through
  supabase/functions/_shared/adapters/<name>. Fakes are the default. Never call a provider directly.
- All outbound messages go through _shared/comms/send.ts. COMMS_MODE defaults to `log`. Never set `live` in code.
- The AI never sends a bank request to a merchant, closes a deal, accepts a document or submits to a bank without
  an approved row in `approvals`. Enforce on the server and test it.
- Every table: org_id + RLS + a policy test in the same PR.
- Merchant documents: private bucket only, signed URLs (5 min), every download in audit_log.
- No real merchant data in code, seeds, tests, fixtures, screenshots or chat. Synthetic only.
- Secrets: Bitwarden Secrets Manager → env vars. Never commit, print or log a secret. .env.example holds names only.
- Never log prompt/response bodies or personal information; log IDs and counts.
- Small PRs, one milestone task each. Typecheck + related tests before push. Assumptions go in the PR body.
- Stack: React 18 + TS + Vite, Tailwind + shadcn, TanStack Query, Supabase (Postgres/RLS/Edge Functions/pg_cron), vitest, bun.
```

## Appendix B: First prompt to give the terminal agent
> Create a new private repo `ips-onboarding`. Copy `IPS-Build-Spec-for-Terminal-Agents.md` into `docs/BUILD-SPEC.md` and Appendix A into `CLAUDE.md`. Then complete **Milestone M0** exactly as specified: scaffold, local Supabase, base schema with RLS and policy tests, role-based auth, adapter framework with fakes, synthetic seed data, CI. Stop when M0's "done when" criteria pass, and give me a summary with how to run it locally.
