import { type OutboxSink, sequence } from '../core.ts';
import type { EmailAdapter, EmailEvent, EmailInbound, EmailMessage, EmailSendResult } from './types.ts';

/** Records sends to the outbox. Inbound/event parsing accepts simple JSON posts for tests and simulators. */
export class FakeEmailAdapter implements EmailAdapter {
  readonly mode = 'fake' as const;
  private readonly nextId = sequence('fake-email');

  constructor(private readonly outbox: OutboxSink) {}

  async send(message: EmailMessage): Promise<EmailSendResult> {
    const providerMessageId = this.nextId();
    const rfcMessageId = `<${providerMessageId}@fake.local>`;
    await this.outbox.record({
      adapter: 'email',
      operation: 'send',
      payload: { ...message, providerMessageId, rfcMessageId },
    });
    return { providerMessageId, rfcMessageId, status: 'sent' };
  }

  async parseInbound(req: Request): Promise<EmailInbound> {
    const body = await req.json() as Partial<EmailInbound>;
    return {
      from: body.from ?? '',
      to: body.to ?? [],
      cc: body.cc ?? [],
      subject: body.subject ?? '',
      text: body.text ?? '',
      html: body.html,
      rfcMessageId: body.rfcMessageId,
      inReplyTo: body.inReplyTo,
      attachments: body.attachments ?? [],
    };
  }

  async parseEvent(req: Request): Promise<EmailEvent> {
    const body = await req.json() as Partial<EmailEvent>;
    return { providerMessageId: body.providerMessageId ?? '', event: body.event ?? 'delivered' };
  }
}
