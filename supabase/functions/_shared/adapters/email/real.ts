import { NotImplementedError } from '../core.ts';
import type { EmailAdapter, EmailEvent, EmailInbound, EmailSendResult } from './types.ts';

/** Mailgun send, inbound routes and event webhooks (HMAC-verified). Implemented in M2/M3. */
export class RealEmailAdapter implements EmailAdapter {
  readonly mode = 'real' as const;
  constructor(
    private readonly config: { apiKey: string; domain: string; region: string; webhookSigningKey: string },
  ) {}

  send(): Promise<EmailSendResult> {
    throw new NotImplementedError('email', 'send', 'M2');
  }
  parseInbound(): Promise<EmailInbound> {
    throw new NotImplementedError('email', 'parseInbound', 'M3');
  }
  parseEvent(): Promise<EmailEvent> {
    throw new NotImplementedError('email', 'parseEvent', 'M2');
  }
}
