export interface ActivityRow {
  merchantId: string;
  periodStart: string;
  periodEnd: string;
  volume: number;
  txnCount: number;
  source: string;
}

/** Processor data (Maverick via IRIS, Nexio, others). CSV import is the first-class fallback (M1). */
export interface ProcessorsAdapter {
  readonly mode: 'fake' | 'real';
  listActivity(merchantIds: string[], range: { from: string; to: string }): Promise<ActivityRow[]>;
}
