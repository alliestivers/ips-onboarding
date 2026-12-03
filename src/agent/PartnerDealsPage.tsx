import { useQuery } from '@tanstack/react-query';
import { TopBar } from '@/components/TopBar';
import { Badge } from '@/components/ui/badge';
import { stageLabel } from '@/lib/stages';
import { supabase } from '@/lib/supabase';

interface Deal {
  application_id: string;
  dba: string;
  stage: string;
  days_in_stage: number;
  missing_documents: number;
}

/** M0 shell for /partners. Status only; agents never get document access (pending IPS's answer). */
export function PartnerDealsPage() {
  const deals = useQuery({
    queryKey: ['partners', 'deals'],
    queryFn: async () => {
      const { data, error } = await supabase.rpc('agent_deals');
      if (error) throw error;
      return data as Deal[];
    },
  });

  return (
    <div className="min-h-screen bg-muted/40">
      <TopBar title="Partners" />
      <main className="container space-y-4 py-6">
        <h1 className="text-2xl font-semibold">Your deals</h1>
        {deals.isError && <p role="alert" className="text-sm text-destructive">Could not load deals.</p>}
        <div className="overflow-x-auto rounded-lg border bg-card">
          <table className="w-full text-sm">
            <thead className="bg-muted text-left text-xs uppercase text-muted-foreground">
              <tr>
                <th className="px-4 py-2">Merchant</th>
                <th className="px-4 py-2">Stage</th>
                <th className="px-4 py-2">Days in stage</th>
                <th className="px-4 py-2">Missing docs</th>
              </tr>
            </thead>
            <tbody>
              {(deals.data ?? []).map((d) => (
                <tr key={d.application_id} className="border-t">
                  <td className="px-4 py-2 font-medium">{d.dba}</td>
                  <td className="px-4 py-2"><Badge variant="outline">{stageLabel(d.stage)}</Badge></td>
                  <td className="px-4 py-2">{d.days_in_stage}</td>
                  <td className="px-4 py-2">{d.missing_documents}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </main>
    </div>
  );
}
