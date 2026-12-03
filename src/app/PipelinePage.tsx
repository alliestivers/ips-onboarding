import { useQuery } from '@tanstack/react-query';
import { Badge } from '@/components/ui/badge';
import { daysSince, stageLabel } from '@/lib/stages';
import { supabase } from '@/lib/supabase';

interface Row {
  id: string;
  dba: string;
  business_type_key: string | null;
  applications: { id: string; stage: string; stage_changed_at: string }[];
}

/** M0 shell for /app/pipeline: a plain list. The admin list standard and kanban come later. */
export function PipelinePage() {
  const merchants = useQuery({
    queryKey: ['merchants', 'pipeline'],
    queryFn: async () => {
      const { data, error } = await supabase
        .from('merchants')
        .select('id, dba, business_type_key, applications(id, stage, stage_changed_at)')
        .order('dba');
      if (error) throw error;
      return data as Row[];
    },
  });

  return (
    <div className="space-y-4">
      <h1 className="text-2xl font-semibold">Pipeline</h1>
      {merchants.isError && <p role="alert" className="text-sm text-destructive">Could not load merchants.</p>}
      <div className="overflow-x-auto rounded-lg border bg-card">
        <table className="w-full text-sm">
          <thead className="bg-muted text-left text-xs uppercase text-muted-foreground">
            <tr>
              <th className="px-4 py-2">Merchant</th>
              <th className="px-4 py-2">Type</th>
              <th className="px-4 py-2">Stage</th>
              <th className="px-4 py-2">Days in stage</th>
            </tr>
          </thead>
          <tbody>
            {(merchants.data ?? []).flatMap((m) =>
              m.applications.map((a) => (
                <tr key={a.id} className="border-t">
                  <td className="px-4 py-2 font-medium">{m.dba}</td>
                  <td className="px-4 py-2">{m.business_type_key ?? '—'}</td>
                  <td className="px-4 py-2"><Badge variant="outline">{stageLabel(a.stage)}</Badge></td>
                  <td className="px-4 py-2">{daysSince(a.stage_changed_at)}</td>
                </tr>
              )))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
