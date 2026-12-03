import { type OutboxSink, sequence } from '../core.ts';
import type { SmsAdapter, SmsInbound, SmsSendResult, SmsStatusUpdate } from './types.ts';

/** Records sends to the outbox and reports them delivered. Parses Twilio-shaped form posts. */
export class FakeSmsAdapter implements SmsAdapter {
  readonly mode = 'fake' as const;
  private readonly nextId = sequence('fake-sms');

  constructor(private readonly outbox: OutboxSink) {}

  async send(to: string, body: string, meta: Record<string, string> = {}): Promise<SmsSendResult> {
    const providerMessageId = this.nextId();
    await this.outbox.record({
      adapter: 'sms',
      operation: 'send',
      payload: { to, body, meta, providerMessageId },
    });
    return { providerMessageId, status: 'delivered' };
  }

  async parseInbound(req: Request): Promise<SmsInbound> {
    const form = await req.formData();
    return {
      from: String(form.get('From') ?? ''),
      to: String(form.get('To') ?? ''),
      body: String(form.get('Body') ?? ''),
      providerMessageId: String(form.get('MessageSid') ?? ''),
    };
  }

  async parseStatus(req: Request): Promise<SmsStatusUpdate> {
    const form = await req.formData();
    return {
      providerMessageId: String(form.get('MessageSid') ?? ''),
      status: String(form.get('MessageStatus') ?? 'delivered') as SmsStatusUpdate['status'],
    };
  }
}
