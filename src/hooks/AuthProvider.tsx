import type { Session } from '@supabase/supabase-js';
import { useQueryClient } from '@tanstack/react-query';
import { type ReactNode, useCallback, useEffect, useMemo, useState } from 'react';
import { isRole } from '@/lib/roles';
import { supabase } from '@/lib/supabase';
import { AuthContext, type AuthState, type Profile } from './auth-context';

async function loadProfile(session: Session): Promise<Profile | null> {
  const { data, error } = await supabase
    .from('profiles')
    .select('id, org_id, full_name, role')
    .eq('user_id', session.user.id)
    .maybeSingle();
  if (error || !data || !isRole(data.role)) return null;
  return data as Profile;
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<AuthState>({ status: 'loading' });
  const queryClient = useQueryClient();

  useEffect(() => {
    let cancelled = false;

    const apply = async (session: Session | null) => {
      if (!session) {
        if (!cancelled) setState({ status: 'signed_out' });
        return;
      }
      const profile = await loadProfile(session);
      if (cancelled) return;
      setState(profile ? { status: 'signed_in', session, profile } : { status: 'no_profile', session });
    };

    supabase.auth.getSession().then(({ data }) => apply(data.session));
    const { data: sub } = supabase.auth.onAuthStateChange((event, session) => {
      if (event === 'SIGNED_IN' || event === 'SIGNED_OUT' || event === 'USER_UPDATED') {
        // Defer: supabase-js warns against awaiting other calls inside this callback.
        setTimeout(() => void apply(session), 0);
      }
    });
    return () => {
      cancelled = true;
      sub.subscription.unsubscribe();
    };
  }, []);

  const signOut = useCallback(async () => {
    await supabase.auth.signOut();
    queryClient.clear();
  }, [queryClient]);

  const value = useMemo(() => ({ state, signOut }), [state, signOut]);
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}
