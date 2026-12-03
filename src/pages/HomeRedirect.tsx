import { useQuery } from '@tanstack/react-query';
import { Navigate } from 'react-router-dom';
import { FullPageMessage } from '@/components/FullPageMessage';
import { useAuth } from '@/hooks/auth-context';
import { homePathFor } from '@/lib/roles';
import { supabase } from '@/lib/supabase';

/** "/" sends each signed-in user to their own area. */
export function HomeRedirect() {
  const { state } = useAuth();
  const isMerchant = state.status === 'signed_in' && state.profile.role === 'merchant';

  // Merchants land on their most recent application (RLS returns only their own).
  const app = useQuery({
    queryKey: ['my-latest-application'],
    enabled: isMerchant,
    queryFn: async () => {
      const { data, error } = await supabase
        .from('applications')
        .select('id')
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();
      if (error) throw error;
      return data?.id ?? null;
    },
  });

  if (state.status === 'loading') return <FullPageMessage title="Loading…" />;
  if (state.status === 'signed_out') return <Navigate to="/login" replace />;
  if (state.status === 'no_profile') {
    return <FullPageMessage title="Your account isn't set up yet" body="Ask an IPS admin for access." showSignOut />;
  }
  if (isMerchant) {
    if (app.isPending) return <FullPageMessage title="Loading…" />;
    if (!app.data) return <FullPageMessage title="No application yet" body="IPS will send you a link soon." showSignOut />;
  }
  return <Navigate to={homePathFor(state.profile.role, app.data)} replace />;
}
