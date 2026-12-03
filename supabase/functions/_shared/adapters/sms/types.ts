export interface SmsSendResult {
  providerMessageId: string;
  status: 'queued' | 'sent' | 'delivered' | 'failed';
}

export interface SmsInbound {
  from: string;
  to: string;
  body: string;
  providerMessageId: string;
}

export interface SmsStatusUpdate {
  providerMessageId: string;
  status: 'queued' | 'sent' | 'delivered' | 'failed' | 'undelivered';
}

/** Only _shared/comms/send.ts may call send(). */
export interface SmsAdapter {
  readonly mode: 'fake' | 'real';
  send(to: string, body: string, meta?: Record<string, string>): Promise<SmsSendResult>;
  parseInbound(req: Request): Promise<SmsInbound>;
  parseStatus(req: Request): Promise<SmsStatusUpdate>;
}
