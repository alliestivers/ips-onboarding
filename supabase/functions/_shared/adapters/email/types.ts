export interface EmailAttachment {
  filename: string;
  contentType: string;
  /** Storage path; adapters fetch bytes themselves so payloads stay small. */
  storagePath: string;
}

export interface EmailMessage {
  from: string;
  to: string[];
  replyTo?: string;
  subject: string;
  html?: string;
  text: string;
  attachments?: EmailAttachment[];
  headers?: Record<string, string>;
}

export interface EmailSendResult {
  providerMessageId: string;
  rfcMessageId: string;
  status: 'queued' | 'sent';
}

export interface EmailInbound {
  from: string;
  to: string[];
  cc: string[];
  subject: string;
  text: string;
  html?: string;
  rfcMessageId?: string;
  inReplyTo?: string;
  attachments: { filename: string; contentType: string; size: number }[];
}

export interface EmailEvent {
  providerMessageId: string;
  event: 'accepted' | 'delivered' | 'failed' | 'opened' | 'clicked' | 'complained' | 'unsubscribed';
}

/** Only _shared/comms/send.ts may call send(). */
export interface EmailAdapter {
  readonly mode: 'fake' | 'real';
  send(message: EmailMessage): Promise<EmailSendResult>;
  parseInbound(req: Request): Promise<EmailInbound>;
  parseEvent(req: Request): Promise<EmailEvent>;
}
