import { type OutboxSink, sequence, stableHash } from '../core.ts';
import type { IrisAdapter, IrisLead, IrisLeadInput, IrisProcessingRow } from './types.ts';

/** 30 synthetic leads matching supabase/seed.sql (FAKE-IRIS-0001 … 0030). */
export function syntheticIrisLeads(now = new Date()): IrisLead[] {
  return Array.from({ length: 30 }, (_, i) => {
    const n = String(i + 1).padStart(2, '0');
    return {
      leadId: `FAKE-IRIS-${String(i + 1).padStart(4, '0')}`,
      externalId: `synthetic-${n}`,
      dba: `Synthetic Merchant ${n}`,
      status: 'open',
      updatedAt: now.toISOString(),
    };
  });
}

export class FakeIrisAdapter implements IrisAdapter {
  readonly mode = 'fake' as const;
  private readonly leads = new Map<string, IrisLead>();
  private readonly nextLeadId = sequence('FAKE-IRIS-NEW');
  private readonly nextDocId = sequence('FAKE-IRIS-DOC');

  constructor(private readonly outbox: OutboxSink, private readonly now: () => Date = () => new Date()) {
    for (const lead of syntheticIrisLeads(now())) this.leads.set(lead.leadId, lead);
  }

  async upsertLead(input: IrisLeadInput): Promise<IrisLead> {
    const existing = [...this.leads.values()].find((l) => l.externalId === input.externalId);
    const lead: IrisLead = {
      ...existing,
      ...input,
      leadId: existing?.leadId ?? this.nextLeadId(),
      status: existing?.status ?? input.stage ?? 'open',
      updatedAt: this.now().toISOString(),
    };
    this.leads.set(lead.leadId, lead);
    await this.outbox.record({
      adapter: 'iris',
      operation: existing ? 'updateLead' : 'createLead',
      payload: { leadId: lead.leadId, externalId: lead.externalId },
    });
    return lead;
  }

  async updateLeadStatus(leadId: string, status: string): Promise<void> {
    const lead = this.leads.get(leadId);
    if (!lead) throw new Error(`fake IRIS: unknown lead ${leadId}`);
    const from = lead.status;
    lead.status = status;
    lead.updatedAt = this.now().toISOString();
    await this.outbox.record({
      adapter: 'iris',
      operation: 'updateLeadStatus',
      payload: { leadId, from, to: status },
    });
  }

  async attachDocument(leadId: string, doc: { filename: string; mime: string; storagePath: string }) {
    if (!this.leads.has(leadId)) throw new Error(`fake IRIS: unknown lead ${leadId}`);
    const documentId = this.nextDocId();
    await this.outbox.record({
      adapter: 'iris',
      operation: 'attachDocument',
      payload: { leadId, documentId, mime: doc.mime, storagePath: doc.storagePath },
    });
    return { documentId };
  }

  getLead(leadId: string): Promise<IrisLead | null> {
    const lead = this.leads.get(leadId);
    return Promise.resolve(lead ? { ...lead } : null);
  }

  /** Deterministic synthetic processing: roughly a third never processed, some stopped, the rest healthy. */
  listMerchantsWithProcessing(range: { from: string; to: string }): Promise<IrisProcessingRow[]> {
    const rows = [...this.leads.values()].flatMap((lead) => {
      const bucket = stableHash(lead.leadId) % 3;
      if (bucket === 0) return [];
      const healthy = bucket === 2;
      return [{
        leadId: lead.leadId,
        mid: `FAKE-MID-${lead.leadId.slice(-4)}`,
        periodStart: range.from,
        periodEnd: range.to,
        volume: healthy ? 20000 + (stableHash(lead.leadId + 'v') % 30000) : 0,
        txnCount: healthy ? 200 + (stableHash(lead.leadId + 't') % 400) : 0,
      }];
    });
    return Promise.resolve(rows);
  }
}
