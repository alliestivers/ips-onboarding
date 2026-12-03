// The one place adapters are chosen. Fakes are the default; a real adapter is used only when
// <NAME>_MODE=real AND its env vars are present. Missing vars throw (names only, never values).

import {
  ADAPTER_NAMES,
  AdapterConfigError,
  type AdapterMode,
  type AdapterName,
  denoEnv,
  type EnvReader,
  MemoryOutbox,
  type OutboxSink,
} from './core.ts';
import type { AiAdapter } from './ai/types.ts';
import { FakeAiAdapter } from './ai/fake.ts';
import { RealAiAdapter } from './ai/real.ts';
import type { EmailAdapter } from './email/types.ts';
import { FakeEmailAdapter } from './email/fake.ts';
import { RealEmailAdapter } from './email/real.ts';
import type { EsignAdapter } from './esign/types.ts';
import { FakeEsignAdapter } from './esign/fake.ts';
import { RealEsignAdapter } from './esign/real.ts';
import type { IrisAdapter } from './iris/types.ts';
import { FakeIrisAdapter } from './iris/fake.ts';
import { RealIrisAdapter } from './iris/real.ts';
import type { ProcessorsAdapter } from './processors/types.ts';
import { FakeProcessorsAdapter } from './processors/fake.ts';
import { RealProcessorsAdapter } from './processors/real.ts';
import type { SmsAdapter } from './sms/types.ts';
import { FakeSmsAdapter } from './sms/fake.ts';
import { RealSmsAdapter } from './sms/real.ts';

export * from './core.ts';

export interface AdapterMap {
  iris: IrisAdapter;
  sms: SmsAdapter;
  email: EmailAdapter;
  ai: AiAdapter;
  esign: EsignAdapter;
  processors: ProcessorsAdapter;
}

/** Env var that selects each adapter's mode. */
export const MODE_VARS: Record<AdapterName, string> = {
  iris: 'IRIS_MODE',
  sms: 'SMS_MODE',
  email: 'EMAIL_MODE',
  ai: 'AI_MODE',
  esign: 'ESIGN_MODE',
  processors: 'PROCESSORS_MODE',
};

/** Env vars a real adapter needs (BUILD-SPEC Sections 3 and 19). */
export const REQUIRED_ENV: Record<AdapterName, string[]> = {
  iris: ['IRIS_BASE_URL', 'IRIS_API_TOKEN'],
  sms: ['TWILIO_ACCOUNT_SID', 'TWILIO_AUTH_TOKEN', 'TWILIO_MESSAGING_SERVICE_SID'],
  email: ['MAILGUN_API_KEY', 'MAILGUN_DOMAIN', 'MAILGUN_WEBHOOK_SIGNING_KEY'],
  ai: ['ANTHROPIC_API_KEY'],
  esign: ['ESIGN_PROVIDER', 'ESIGN_API_KEY'],
  processors: ['PROCESSOR_SOURCES'],
};

export interface AdapterOptions {
  env?: EnvReader;
  /** Where fakes record sends. Defaults to an in-memory outbox; edge functions pass supabaseOutbox(). */
  outbox?: OutboxSink;
  now?: () => Date;
}

export function adapterMode(name: AdapterName, env: EnvReader = denoEnv): AdapterMode {
  const raw = (env(MODE_VARS[name]) ?? '').trim().toLowerCase();
  if (raw === '' || raw === 'fake') return 'fake';
  if (raw === 'real') return 'real';
  throw new AdapterConfigError(`${MODE_VARS[name]} must be "fake" or "real"`);
}

export function adapterModes(env: EnvReader = denoEnv): Record<AdapterName, AdapterMode> {
  return Object.fromEntries(ADAPTER_NAMES.map((n) => [n, adapterMode(n, env)])) as Record<
    AdapterName,
    AdapterMode
  >;
}

function requireEnv(name: AdapterName, env: EnvReader): Record<string, string> {
  const missing = REQUIRED_ENV[name].filter((v) => !env(v));
  if (missing.length) {
    throw new AdapterConfigError(
      `${MODE_VARS[name]}=real but these env vars are missing: ${missing.join(', ')}`,
    );
  }
  return Object.fromEntries(REQUIRED_ENV[name].map((v) => [v, env(v)!]));
}

export function getAdapter<N extends AdapterName>(name: N, options: AdapterOptions = {}): AdapterMap[N] {
  const env = options.env ?? denoEnv;
  const outbox = options.outbox ?? new MemoryOutbox();
  const now = options.now ?? (() => new Date());

  if (adapterMode(name, env) === 'fake') {
    const fakes: { [K in AdapterName]: () => AdapterMap[K] } = {
      iris: () => new FakeIrisAdapter(outbox, now),
      sms: () => new FakeSmsAdapter(outbox),
      email: () => new FakeEmailAdapter(outbox),
      ai: () => new FakeAiAdapter(outbox),
      esign: () => new FakeEsignAdapter(outbox, now),
      processors: () => new FakeProcessorsAdapter(),
    };
    return fakes[name]();
  }

  const e = requireEnv(name, env);
  const reals: { [K in AdapterName]: () => AdapterMap[K] } = {
    iris: () => new RealIrisAdapter({ baseUrl: e.IRIS_BASE_URL, apiToken: e.IRIS_API_TOKEN }),
    sms: () =>
      new RealSmsAdapter({
        accountSid: e.TWILIO_ACCOUNT_SID,
        authToken: e.TWILIO_AUTH_TOKEN,
        messagingServiceSid: e.TWILIO_MESSAGING_SERVICE_SID,
      }),
    email: () =>
      new RealEmailAdapter({
        apiKey: e.MAILGUN_API_KEY,
        domain: e.MAILGUN_DOMAIN,
        region: env('MAILGUN_REGION') ?? 'us',
        webhookSigningKey: e.MAILGUN_WEBHOOK_SIGNING_KEY,
      }),
    ai: () =>
      new RealAiAdapter({
        apiKey: e.ANTHROPIC_API_KEY,
        draftModel: env('AI_MODEL_DRAFT') ?? 'claude-sonnet-5-5',
        classifyModel: env('AI_MODEL_CLASSIFY') ?? 'claude-haiku-5-5',
      }),
    esign: () => new RealEsignAdapter({ provider: e.ESIGN_PROVIDER, apiKey: e.ESIGN_API_KEY }),
    processors: () =>
      new RealProcessorsAdapter({
        sources: e.PROCESSOR_SOURCES.split(',').map((s) => s.trim()).filter(Boolean),
      }),
  };
  return reals[name]();
}
