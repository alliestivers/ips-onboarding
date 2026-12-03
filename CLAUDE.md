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
