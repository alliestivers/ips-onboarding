import { useQuery } from '@tanstack/react-query';
import { useParams } from 'react-router-dom';
import { TopBar } from '@/components/TopBar';
import { Badge } from '@/components/ui/badge';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { stageLabel } from '@/lib/stages';
import { supabase } from '@/lib/supabase';

interface Slot {
  id: string;
  label: string;
  required: boolean;
  status: string;
  redo_reason_code: string | null;
}

const DONE = new Set(['accepted', 'waived']);

/** M0 shell for /a/:applicationId. Form, uploads and signing arrive in M2. */
export function PortalApplicationPage() {
  const { applicationId = '' } = useParams();

  const app = useQuery({
    queryKey: ['portal', 'application', applicationId],
    queryFn: async () => {
      const { data, error } = await supabase
        .from('applications')
        .select('id, stage, merchants(dba)')
        .eq('id', applicationId)
        .maybeSingle();
      if (error) throw error;
      return data as { id: string; stage: string; merchants: { dba: string } | null } | null;
    },
  });

  // Document slots come through an RPC that never returns AI results or internal fields.
  const slots = useQuery({
    queryKey: ['portal', 'document-requests', applicationId],
    enabled: !!app.data,
    queryFn: async () => {
      const { data, error } = await supabase.rpc('portal_document_requests', { p_application_id: applicationId });
      if (error) throw error;
      return data as Slot[];
    },
  });

  const required = (slots.data ?? []).filter((s) => s.required);
  const done = required.filter((s) => DONE.has(s.status)).length;

  return (
    <div className="min-h-screen bg-muted/40">
      <TopBar title="Your application" />
      <main className="mx-auto max-w-2xl space-y-4 p-4">
        {app.isPending && <p>Loading…</p>}
        {app.isSuccess && !app.data && (
          <Card><CardHeader><CardTitle>Application not found</CardTitle>
            <CardDescription>This link isn't for your account.</CardDescription></CardHeader></Card>
        )}
        {app.data && (
          <>
            <Card>
              <CardHeader>
                <CardTitle>{app.data.merchants?.dba}</CardTitle>
                <CardDescription>Stage: {stageLabel(app.data.stage)}</CardDescription>
              </CardHeader>
              <CardContent>
                <div className="mb-1 text-sm" data-testid="progress-text">{done} of {required.length} done</div>
                <div className="h-2 rounded-full bg-secondary" role="progressbar" aria-valuemin={0}
                  aria-valuemax={required.length} aria-valuenow={done}>
                  <div className="h-2 rounded-full bg-primary"
                    style={{ width: `${required.length ? (done / required.length) * 100 : 0}%` }} />
                </div>
              </CardContent>
            </Card>
            <Card>
              <CardHeader><CardTitle>Documents</CardTitle></CardHeader>
              <CardContent>
                <ul className="divide-y">
                  {(slots.data ?? []).map((s) => (
                    <li key={s.id} className="flex items-center justify-between gap-2 py-2">
                      <span className="text-sm">{s.label}{!s.required && ' (optional)'}</span>
                      <Badge variant={DONE.has(s.status) ? 'default' : s.status === 'needs_redo' ? 'destructive' : 'outline'}>
                        {stageLabel(s.status)}
                      </Badge>
                    </li>
                  ))}
                </ul>
              </CardContent>
            </Card>
          </>
        )}
      </main>
    </div>
  );
}
