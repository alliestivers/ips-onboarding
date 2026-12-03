import type { OutboxSink } from '../core.ts';
import type {
  AiAdapter,
  AiUsage,
  ClassifyInput,
  ClassifyResult,
  DraftInput,
  MatchCandidate,
  StipItem,
  Verdict,
} from './types.ts';

const FAKE_USAGE: AiUsage = { model: 'fake', inputTokens: 0, outputTokens: 0 };

/** Filename keywords → document type. Lets flows be tested by naming files (e.g. "bank_statement_jan.pdf"). */
const KEYWORDS: [RegExp, string][] = [
  [/bank[_ -]?statement|stmt/i, 'bank_statement'],
  [/processing|merchant[_ -]?statement/i, 'processing_statement'],
  [/license|licence|dl[_ -]|driver/i, 'drivers_license'],
  [/void|check|cheque/i, 'voided_check'],
  [/article|incorporat|formation/i, 'articles_of_incorporation'],
  [/ein|ss-?4|irs/i, 'ein_letter'],
  [/p&l|pnl|profit/i, 'profit_and_loss'],
  [/balance/i, 'balance_sheet'],
];

export function detectTypeFromFilename(filename: string): string {
  for (const [re, type] of KEYWORDS) if (re.test(filename)) return type;
  return 'unknown';
}

/** Rule-based canned outputs. Deterministic; never calls a model. */
export class FakeAiAdapter implements AiAdapter {
  readonly mode = 'fake' as const;
  constructor(private readonly outbox: OutboxSink) {}

  async classifyDocument(input: ClassifyInput): Promise<ClassifyResult & { usage: AiUsage }> {
    const detectedType = detectTypeFromFilename(input.filename);
    const unreadable = /blurry|unreadable/i.test(input.filename);
    const matchesExpected = detectedType === input.expectedType;
    const verdict: Verdict = unreadable
      ? 'fail'
      : matchesExpected
      ? 'pass'
      : detectedType === 'unknown'
      ? 'warn'
      : 'fail';
    await this.outbox.record({
      adapter: 'ai',
      operation: 'classifyDocument',
      payload: { expectedType: input.expectedType, detectedType, verdict },
    });
    return {
      detectedType,
      matchesExpected,
      confidence: matchesExpected ? 0.95 : 0.4,
      verdict,
      checks: [
        { key: 'type_matches', ok: matchesExpected },
        { key: 'readable', ok: !unreadable },
      ],
      summary: `Fake check: looks like ${detectedType}`,
      usage: FAKE_USAGE,
    };
  }

  extractFields(input: { documentType: string; text: string }) {
    return Promise.resolve({
      fields: { document_type: input.documentType, fake: 'true' },
      usage: FAKE_USAGE,
    });
  }

  async draftMessage(input: DraftInput) {
    const items = Array.isArray(input.facts.missing_items) ? input.facts.missing_items : [];
    const name = String(input.facts.first_name ?? 'there');
    const lines = items.length ? `\n\nStill needed:\n${items.map((i) => `- ${i}`).join('\n')}` : '';
    const body = input.channel === 'sms'
      ? `Hi ${name}, quick reminder about your application. ${items.length} item(s) still needed.`
      : `Hi ${name},\n\nJust checking in on your application (${input.purpose}).${lines}\n\nThanks!`;
    await this.outbox.record({
      adapter: 'ai',
      operation: 'draftMessage',
      payload: { purpose: input.purpose, channel: input.channel, itemCount: items.length },
    });
    return { subject: input.channel === 'email' ? 'Your application' : undefined, body, usage: FAKE_USAGE };
  }

  /** One item per non-empty line. Lines starting with "internal:" or "note to rep" are flagged. */
  parseStipulation(input: { text: string }) {
    const items: StipItem[] = input.text
      .split(/\r?\n/)
      .map((l) => l.replace(/^\s*(?:[-*•]|\d+[.)])\s*/, '').trim())
      .filter(Boolean)
      .map((ask) => {
        if (/^(internal|note to (rep|iso))\b/i.test(ask)) {
          return {
            ask,
            kind: 'internal_comment',
            flaggedReason: 'internal comment — do not send to merchant',
          };
        }
        if (/statement|license|check|letter|articles|document|copy of/i.test(ask)) {
          return { ask, kind: 'document' };
        }
        if (/\?$/.test(ask)) return { ask, kind: 'question' };
        return { ask, kind: 'other' };
      });
    return Promise.resolve({ items, usage: FAKE_USAGE });
  }

  matchMessage(input: { subject: string; text: string; candidates: MatchCandidate[] }) {
    const hay = `${input.subject}\n${input.text}`.toLowerCase();
    const hit = input.candidates.find((c) =>
      hay.includes(c.dba.toLowerCase()) || (c.legalName && hay.includes(c.legalName.toLowerCase()))
    );
    return Promise.resolve({
      merchantId: hit?.merchantId ?? null,
      confidence: hit ? 0.9 : 0,
      usage: FAKE_USAGE,
    });
  }
}
