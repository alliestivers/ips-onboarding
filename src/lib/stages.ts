// Mirrors public.application_stage.
export const STAGES = [
  'draft', 'sent', 'in_progress', 'docs_complete', 'signed', 'submitted', 'underwriting',
  'stips', 'approved', 'installing', 'live', 'inactive', 'declined', 'withdrawn', 'on_hold',
] as const;
export type Stage = (typeof STAGES)[number];

export function stageLabel(stage: Stage | string): string {
  const s = stage.replace(/_/g, ' ');
  return s.charAt(0).toUpperCase() + s.slice(1);
}

export function daysSince(iso: string, now: Date = new Date()): number {
  return Math.max(0, Math.floor((now.getTime() - new Date(iso).getTime()) / 86_400_000));
}

/** Count applications per stage, keeping pipeline order and including zero stages. */
export function countByStage(rows: { stage: string }[]): { stage: Stage; count: number }[] {
  const counts = new Map<string, number>();
  for (const r of rows) counts.set(r.stage, (counts.get(r.stage) ?? 0) + 1);
  return STAGES.map((stage) => ({ stage, count: counts.get(stage) ?? 0 }));
}
