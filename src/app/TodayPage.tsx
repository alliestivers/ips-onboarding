import { useQuery } from '@tanstack/react-query';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { countByStage, stageLabel } from '@/lib/stages';
import { supabase } from '@/lib/supabase';

/** M0 shell for /app "Today". Real cards (approvals, stuck apps, $ at risk) arrive in later milestones. */
export function TodayPage() {
  const apps = useQuery({
    queryKey: ['applications', 'stages'],
    queryFn: async () => {
      const { data, error } = await supabase.from('applications').select('id, stage');
      if (error) throw error;
      return data;
    },
  });

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-semibold">Today</h1>
        <p className="text-sm text-muted-foreground">Applications you can see, by stage.</p>
      </div>
      {apps.isError && <p role="alert" className="text-sm text-destructive">Could not load applications.</p>}
      <Card>
        <CardHeader>
          <CardTitle data-testid="visible-applications">{apps.data?.length ?? '…'} applications</CardTitle>
          <CardDescription>Visibility follows your role (reps see their own merchants).</CardDescription>
        </CardHeader>
        <CardContent>
          <ul className="grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-5">
            {countByStage(apps.data ?? []).map(({ stage, count }) => (
              <li key={stage} className="rounded-md border bg-background p-3">
                <div className="text-xs text-muted-foreground">{stageLabel(stage)}</div>
                <div className="text-xl font-semibold">{count}</div>
              </li>
            ))}
          </ul>
        </CardContent>
      </Card>
    </div>
  );
}
