import { NotImplementedError } from '../core.ts';
import type { IrisAdapter, IrisLead, IrisProcessingRow } from './types.ts';

/** IRIS Open API (REST). Implemented in M5 once API access is confirmed. Never logs the token. */
export class RealIrisAdapter implements IrisAdapter {
  readonly mode = 'real' as const;
  constructor(private readonly config: { baseUrl: string; apiToken: string }) {}

  upsertLead(): Promise<IrisLead> {
    throw new NotImplementedError('iris', 'upsertLead', 'M5');
  }
  updateLeadStatus(): Promise<void> {
    throw new NotImplementedError('iris', 'updateLeadStatus', 'M5');
  }
  attachDocument(): Promise<{ documentId: string }> {
    throw new NotImplementedError('iris', 'attachDocument', 'M5');
  }
  getLead(): Promise<IrisLead | null> {
    throw new NotImplementedError('iris', 'getLead', 'M5');
  }
  listMerchantsWithProcessing(): Promise<IrisProcessingRow[]> {
    throw new NotImplementedError('iris', 'listMerchantsWithProcessing', 'M5');
  }
}
