// Static migration lint: every `create table` in supabase/migrations must
// (1) enable row level security, (2) have at least one policy, (3) declare org_id.
// The pgTAP suite checks the same against a live database; this runs without one.
import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';

const dir = path.resolve(process.argv[2] ?? 'supabase/migrations');
const sql = readdirSync(dir)
  .filter((f) => f.endsWith('.sql'))
  .sort()
  .map((f) => readFileSync(path.join(dir, f), 'utf8'))
  .join('\n')
  .replace(/--[^\n]*/g, '');

const tables = new Map<string, string>();
for (const m of sql.matchAll(/create\s+table\s+(?:if\s+not\s+exists\s+)?(?:public\.)?"?(\w+)"?\s*\(([\s\S]*?)\n\);/gi)) {
  tables.set(m[1].toLowerCase(), m[2]);
}

// Tables whose policies are created in a loop: collect names listed in `foreach t in array array[...]` blocks
// that contain "create policy".
const loopPolicyTables = new Set<string>();
for (const m of sql.matchAll(/foreach\s+t\s+in\s+array\s+array\[([\s\S]*?)\]\s+loop([\s\S]*?)end\s+loop/gi)) {
  if (/create policy/i.test(m[2])) {
    for (const t of m[1].matchAll(/'(\w+)'/g)) loopPolicyTables.add(t[1].toLowerCase());
  }
}

const problems: string[] = [];
for (const [table, body] of tables) {
  const rls = new RegExp(`alter\\s+table\\s+(?:public\\.)?"?${table}"?\\s+enable\\s+row\\s+level\\s+security`, 'i');
  const policy = new RegExp(`create\\s+policy\\s+\\w+\\s+on\\s+(?:public\\.)?"?${table}"?\\b`, 'i');
  if (!rls.test(sql)) problems.push(`${table}: RLS is not enabled`);
  if (!policy.test(sql) && !loopPolicyTables.has(table)) problems.push(`${table}: no policy`);
  if (!/\borg_id\s+uuid\b/i.test(body)) problems.push(`${table}: no org_id column`);
}

if (tables.size === 0) problems.push('no tables found — is the path right?');

if (problems.length) {
  console.error(`Migration RLS check failed:\n  - ${problems.join('\n  - ')}`);
  process.exit(1);
}
console.warn(`Migration RLS check passed for ${tables.size} tables.`);
