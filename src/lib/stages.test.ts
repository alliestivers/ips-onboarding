import { describe, expect, it } from 'vitest';
import { countByStage, daysSince, STAGES, stageLabel } from './stages';

describe('stages', () => {
  it('has the 15 pipeline stages from the spec', () => {
    expect(STAGES).toHaveLength(15);
  });

  it('counts by stage in pipeline order, including empty stages', () => {
    const counts = countByStage([{ stage: 'live' }, { stage: 'draft' }, { stage: 'live' }]);
    expect(counts).toHaveLength(15);
    expect(counts[0]).toEqual({ stage: 'draft', count: 1 });
    expect(counts.find((c) => c.stage === 'live')?.count).toBe(2);
    expect(counts.find((c) => c.stage === 'stips')?.count).toBe(0);
  });

  it('formats labels and day counts', () => {
    expect(stageLabel('docs_complete')).toBe('Docs complete');
    expect(daysSince('2026-12-01T00:00:00Z', new Date('2026-12-03T12:00:00Z'))).toBe(2);
    expect(daysSince('2026-12-05T00:00:00Z', new Date('2026-12-03T00:00:00Z'))).toBe(0);
  });
});
