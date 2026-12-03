// AI adapter. Callers send the minimum fields needed; never log prompt or response bodies.

export type Verdict = 'pass' | 'warn' | 'fail';

export interface ClassifyInput {
  filename: string;
  mime: string;
  expectedType: string;
  /** Optional extracted text. Strip account numbers / SSNs before passing. */
  text?: string;
}

export interface ClassifyResult {
  detectedType: string;
  matchesExpected: boolean;
  confidence: number;
  verdict: Verdict;
  checks: { key: string; ok: boolean; note?: string }[];
  summary: string;
}

export interface DraftInput {
  purpose: string;
  facts: Record<string, string | number | string[]>;
  voice?: { styleNotes?: string; examples?: string[]; bannedPhrases?: string[] };
  channel: 'email' | 'sms';
}

export interface StipItem {
  ask: string;
  kind: 'document' | 'question' | 'internal_comment' | 'other';
  flaggedReason?: string;
}

export interface MatchCandidate {
  merchantId: string;
  dba: string;
  legalName?: string;
}

export interface AiUsage {
  model: string;
  inputTokens: number;
  outputTokens: number;
}

export interface AiAdapter {
  readonly mode: 'fake' | 'real';
  classifyDocument(input: ClassifyInput): Promise<ClassifyResult & { usage: AiUsage }>;
  extractFields(
    input: { documentType: string; text: string },
  ): Promise<{ fields: Record<string, string>; usage: AiUsage }>;
  draftMessage(input: DraftInput): Promise<{ subject?: string; body: string; usage: AiUsage }>;
  parseStipulation(input: { text: string }): Promise<{ items: StipItem[]; usage: AiUsage }>;
  matchMessage(input: { subject: string; text: string; candidates: MatchCandidate[] }): Promise<{
    merchantId: string | null;
    confidence: number;
    usage: AiUsage;
  }>;
}
