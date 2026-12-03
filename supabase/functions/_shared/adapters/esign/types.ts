export type EnvelopeStatus = 'sent' | 'viewed' | 'signed' | 'declined' | 'voided';

export interface Signer {
  name: string;
  email: string;
  role?: string;
}

export interface EsignAdapter {
  readonly mode: 'fake' | 'real';
  createEnvelope(
    pdfStoragePath: string,
    signers: Signer[],
  ): Promise<{ envelopeId: string; status: EnvelopeStatus }>;
  getStatus(envelopeId: string): Promise<EnvelopeStatus>;
  parseWebhook(req: Request): Promise<{ envelopeId: string; status: EnvelopeStatus }>;
}
