import { NotImplementedError } from '../core.ts';
import type { SmsAdapter, SmsInbound, SmsSendResult, SmsStatusUpdate } from './types.ts';

/** Twilio Messaging (Messaging Service SID). Implemented with the comms layer (M2). */
export class RealSmsAdapter implements SmsAdapter {
  readonly mode = 'real' as const;
  constructor(
    private readonly config: { accountSid: string; authToken: string; messagingServiceSid: string },
  ) {}

  send(): Promise<SmsSendResult> {
    throw new NotImplementedError('sms', 'send', 'M2');
  }
  parseInbound(): Promise<SmsInbound> {
    throw new NotImplementedError('sms', 'parseInbound', 'M3');
  }
  parseStatus(): Promise<SmsStatusUpdate> {
    throw new NotImplementedError('sms', 'parseStatus', 'M2');
  }
}
