// Shared adapter plumbing. No provider SDKs and no network here.

export const ADAPTER_NAMES = ['iris', 'sms', 'email', 'ai', 'esign', 'processors'] as const;
export type AdapterName = (typeof ADAPTER_NAMES)[number];
export type AdapterMode = 'fake' | 'real';

/** Reads an env var. Injected so tests never touch the real environment. */
export type EnvReader = (name: string) => string | undefined;

export const denoEnv: EnvReader = (name) => {
  try {
    return Deno.env.get(name);
  } catch {
    // No --allow-env permission: behave as unset (fakes stay the default).
    return undefined;
  }
};

/** Where fake adapters record what they "sent". Production fakes write to public.fake_outbox. */
export interface OutboxEntry {
  adapter: AdapterName;
  operation: string;
  payload: Record<string, unknown>;
}

export interface OutboxSink {
  record(entry: OutboxEntry): Promise<void>;
}

/** In-memory sink for tests and local scripts. */
export class MemoryOutbox implements OutboxSink {
  readonly entries: OutboxEntry[] = [];
  record(entry: OutboxEntry): Promise<void> {
    this.entries.push(structuredClone(entry));
    return Promise.resolve();
  }
  byAdapter(adapter: AdapterName): OutboxEntry[] {
    return this.entries.filter((e) => e.adapter === adapter);
  }
}

/** Minimal structural type of a supabase-js client, so this file needs no import. */
export interface InsertClient {
  from(table: string): {
    insert(row: Record<string, unknown>): PromiseLike<{ error: { message: string } | null }>;
  };
}

/** Writes fake sends to public.fake_outbox using a service-role client. */
export function supabaseOutbox(client: InsertClient, orgId: string): OutboxSink {
  return {
    async record(entry) {
      const { error } = await client.from('fake_outbox').insert({
        org_id: orgId,
        adapter: entry.adapter,
        operation: entry.operation,
        payload: entry.payload,
      });
      // Log the adapter and operation only: payloads may contain personal information.
      if (error) throw new Error(`fake_outbox insert failed (${entry.adapter}.${entry.operation})`);
    },
  };
}

export class AdapterConfigError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'AdapterConfigError';
  }
}

export class NotImplementedError extends Error {
  constructor(adapter: AdapterName, method: string, milestone: string) {
    super(`${adapter}.${method}: real implementation lands in ${milestone}`);
    this.name = 'NotImplementedError';
  }
}

/** Deterministic id generator so fakes produce stable, inspectable ids. */
export function sequence(prefix: string): () => string {
  let n = 0;
  return () => `${prefix}-${String(++n).padStart(4, '0')}`;
}

/** Small stable string hash (FNV-1a) used to make fake outputs deterministic. */
export function stableHash(input: string): number {
  let h = 0x811c9dc5;
  for (let i = 0; i < input.length; i++) {
    h ^= input.charCodeAt(i);
    h = Math.imul(h, 0x01000193);
  }
  return h >>> 0;
}
