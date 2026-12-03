import { NotImplementedError } from '../core.ts';
import type { EnvelopeStatus, EsignAdapter } from './types.ts';

/** IRIS e-signature or DocuSign: provider decision pending (BUILD-SPEC Section 3). */
export class RealEsignAdapter implements EsignAdapter {
  readonly mode = 'real' as const;
  constructor(private readonly config: { provider: string; apiKey: string }) {}

  createEnvelope(): Promise<{ envelopeId: string; status: EnvelopeStatus }> {
    throw new NotImplementedError('esign', 'createEnvelope', 'M5');
  }
  getStatus(): Promise<EnvelopeStatus> {
    throw new NotImplementedError('esign', 'getStatus', 'M5');
  }
  parseWebhook(): Promise<{ envelopeId: string; status: EnvelopeStatus }> {
    throw new NotImplementedError('esign', 'parseWebhook', 'M5');
  }
}
