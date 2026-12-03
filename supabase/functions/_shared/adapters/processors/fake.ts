import { stableHash } from '../core.ts';
import type { ActivityRow, ProcessorsAdapter } from './types.ts';

export type FakeActivityProfile = 'never' | 'stopped' | 'healthy';

/** Deterministic profile per merchant id: some never processed, some stopped, most healthy. */
export function fakeActivityProfile(merchantId: string): FakeActivityProfile {
  const b = stableHash(merchantId) % 10;
  return b < 2 ? 'never' : b < 4 ? 'stopped' : 'healthy';
}

export class FakeProcessorsAdapter implements ProcessorsAdapter {
  readonly mode = 'fake' as const;

  listActivity(merchantIds: string[], range: { from: string; to: string }): Promise<ActivityRow[]> {
    const rows = merchantIds.map((merchantId) => {
      const profile = fakeActivityProfile(merchantId);
      const healthy = profile === 'healthy';
      return {
        merchantId,
        periodStart: range.from,
        periodEnd: range.to,
        volume: healthy ? 10000 + (stableHash(merchantId + 'v') % 40000) : 0,
        txnCount: healthy ? 100 + (stableHash(merchantId + 't') % 500) : 0,
        source: 'fake',
      };
    });
    return Promise.resolve(rows);
  }
}
