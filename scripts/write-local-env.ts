// Writes .env.local for the Vite app from `supabase status -o env` (local stack only).
// Only the public URL and the public anon/publishable key are written.
import { execSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';

const out = execSync('supabase status -o env', { encoding: 'utf8' });
const vars = Object.fromEntries(
  out
    .split('\n')
    .map((l) => l.match(/^([A-Z_]+)="?(.*?)"?$/))
    .filter((m): m is RegExpMatchArray => !!m)
    .map((m) => [m[1], m[2]]),
);
const url = vars.API_URL;
const key = vars.PUBLISHABLE_KEY || vars.ANON_KEY;
if (!url || !key) {
  console.error('Could not read API_URL / anon key from `supabase status`. Is `supabase start` running?');
  process.exit(1);
}
if (!/^http:\/\/(127\.0\.0\.1|localhost)/.test(url)) {
  console.error('Refusing to write .env.local for a non-local Supabase URL.');
  process.exit(1);
}
writeFileSync('.env.local', `VITE_SUPABASE_URL=${url}\nVITE_SUPABASE_ANON_KEY=${key}\n`);
console.warn('Wrote .env.local for the local Supabase stack.');
