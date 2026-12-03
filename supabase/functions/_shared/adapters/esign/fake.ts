import { type OutboxSink, sequence } from '../core.ts';
import type { EnvelopeStatus, EsignAdapter, Signer } from './types.ts';

/** Envelopes become "signed" after a simulated delay (default 60s). Clock is injectable for tests. */
export class FakeEsignAdapter implements EsignAdapter {
  readonly mode = 'fake' as const;
  private readonly envelopes = new Map<string, { createdAt: number; status: EnvelopeStatus }>();
  private readonly nextId = sequence('fake-envelope');

  constructor(
    private readonly outbox: OutboxSink,
    private readonly now: () => Date = () => new Date(),
    private readonly signDelayMs = 60_000,
  ) {}

  async createEnvelope(pdfStoragePath: string, signers: Signer[]) {
    const envelopeId = this.nextId();
    this.envelopes.set(envelopeId, { createdAt: this.now().getTime(), status: 'sent' });
    await this.outbox.record({
      adapter: 'esign',
      operation: 'createEnvelope',
      payload: { envelopeId, pdfStoragePath, signerCount: signers.length },
    });
    return { envelopeId, status: 'sent' as const };
  }

  getStatus(envelopeId: string): Promise<EnvelopeStatus> {
    const env = this.envelopes.get(envelopeId);
    if (!env) return Promise.reject(new Error(`fake esign: unknown envelope ${envelopeId}`));
    if (env.status === 'sent' && this.now().getTime() - env.createdAt >= this.signDelayMs) {
      env.status = 'signed';
    }
    return Promise.resolve(env.status);
  }

  async parseWebhook(req: Request) {
    const body = await req.json() as { envelopeId?: string; status?: EnvelopeStatus };
    return { envelopeId: body.envelopeId ?? '', status: body.status ?? 'signed' };
  }
}
