// IRIS CRM (NMI Merchant Central). IPS's system of record.

export interface IrisLeadInput {
  /** Our merchant id; the fake uses it to keep leads idempotent. */
  externalId: string;
  dba: string;
  legalName?: string;
  email?: string;
  phone?: string;
  stage?: string;
}

export interface IrisLead extends IrisLeadInput {
  leadId: string;
  status: string;
  updatedAt: string;
}

export interface IrisProcessingRow {
  leadId: string;
  mid: string;
  periodStart: string;
  periodEnd: string;
  volume: number;
  txnCount: number;
}

export interface IrisAdapter {
  readonly mode: 'fake' | 'real';
  upsertLead(input: IrisLeadInput): Promise<IrisLead>;
  updateLeadStatus(leadId: string, status: string): Promise<void>;
  attachDocument(
    leadId: string,
    doc: { filename: string; mime: string; storagePath: string },
  ): Promise<{ documentId: string }>;
  getLead(leadId: string): Promise<IrisLead | null>;
  listMerchantsWithProcessing(range: { from: string; to: string }): Promise<IrisProcessingRow[]>;
  sendForSignature?(leadId: string): Promise<{ envelopeId: string }>;
}
