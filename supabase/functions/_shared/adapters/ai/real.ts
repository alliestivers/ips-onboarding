import { NotImplementedError } from '../core.ts';
import type { AiAdapter } from './types.ts';

/**
 * Anthropic Messages API. Implemented in M2 (document check) and later milestones.
 * Models come from config: AI_MODEL_DRAFT (default claude-sonnet-5-5), AI_MODEL_CLASSIFY (default claude-haiku-5-5).
 * Log only ids and token counts, never prompt or response bodies.
 */
export class RealAiAdapter implements AiAdapter {
  readonly mode = 'real' as const;
  constructor(private readonly config: { apiKey: string; draftModel: string; classifyModel: string }) {}

  classifyDocument(): never {
    throw new NotImplementedError('ai', 'classifyDocument', 'M2');
  }
  extractFields(): never {
    throw new NotImplementedError('ai', 'extractFields', 'M2');
  }
  draftMessage(): never {
    throw new NotImplementedError('ai', 'draftMessage', 'M3');
  }
  parseStipulation(): never {
    throw new NotImplementedError('ai', 'parseStipulation', 'M4');
  }
  matchMessage(): never {
    throw new NotImplementedError('ai', 'matchMessage', 'M4');
  }
}
