# ips-onboarding

IPS merchant onboarding & growth system, built by The Allie Way.

Start with `docs/BUILD-SPEC.md` and `CLAUDE.md`. Client-facing scope and kickoff docs live in `docs/client/`.

## Run it locally

Needs [bun](https://bun.sh), [Docker](https://docs.docker.com/get-docker/), the
[Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started) (2.65.5, the version CI pins; newer CLIs reject this `config.toml`) and (for edge
function tests) [Deno 2](https://deno.com).

```bash
bun install
supabase start          # Postgres, Auth, REST, Storage, Mailpit; applies migrations + seed.sql
bun run env:local       # writes .env.local (local URL + public anon key only)
bun run dev             # http://127.0.0.1:5173
```

Sign in with any seeded account. All use the local-only password `password123`:

| Email | Role | Lands on |
|---|---|---|
| owner@ips.test | owner | `/app` (sees all 30 merchants) |
| admin@ips.test | admin | `/app` |
| ops@ips.test | ops | `/app` |
| rep@ips.test | rep | `/app` (sees only their 15 merchants) |
| installer@ips.test | installer | `/app` (read-only, no documents) |
| agent@ips.test | agent | `/partners` (status of their 6 deals, no documents) |
| merchant@ips.test | merchant | `/a/:applicationId` (their own application only) |

"Email me a sign-in link" sends a magic link to Mailpit at http://127.0.0.1:54324. Public sign-up is off.

Reset the database (re-runs migrations and seed): `supabase db reset`.

## Tests

```bash
bun run typecheck
bun run lint
bun run test               # vitest
bun run test:deno          # adapter tests (Deno)
bun run check:migrations   # static check: every table has RLS, a policy and org_id
supabase test db           # pgTAP: RLS per role, approval guards (needs `supabase start`)
```

CI (`.github/workflows/ci.yml`) runs all of the above on every pull request.

## Layout

```
src/app        staff app (/app)          src/portal   merchant portal (/a/:applicationId)
src/agent      partner portal (/partners) src/lib      roles, stages, supabase client
supabase/migrations   schema, RLS, approval guards     supabase/seed.sql   synthetic data only
supabase/tests        pgTAP suites                     supabase/functions/_shared/adapters
```

Outside services sit behind adapters (`getAdapter('sms')` etc.); fakes are the default and real
implementations switch on only with `<NAME>_MODE=real` plus their env vars. See `.env.example`.
