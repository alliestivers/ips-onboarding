import { NotImplementedError } from '../core.ts';
import type { ActivityRow, ProcessorsAdapter } from './types.ts';

/** Per-processor APIs (PROCESSOR_<NAME>_*). Implemented in M5 once access is known. */
export class RealProcessorsAdapter implements ProcessorsAdapter {
  readonly mode = 'real' as const;
  constructor(private readonly config: { sources: string[] }) {}

  listActivity(): Promise<ActivityRow[]> {
    throw new NotImplementedError('processors', 'listActivity', 'M5');
  }
}
