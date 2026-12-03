import type { ReactNode } from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import { useAuth } from '@/hooks/auth-context';
import { type Area, canAccess } from '@/lib/roles';
import { FullPageMessage } from './FullPageMessage';

/** Gate a route tree to the roles allowed in an area. RLS still enforces access on every query. */
export function RequireRole({ area, children }: { area: Area; children: ReactNode }) {
  const { state } = useAuth();
  const location = useLocation();

  if (state.status === 'loading') return <FullPageMessage title="Loading…" />;
  if (state.status === 'signed_out') {
    return <Navigate to="/login" replace state={{ from: location.pathname }} />;
  }
  if (state.status === 'no_profile') {
    return (
      <FullPageMessage
        title="Your account isn't set up yet"
        body="Ask an IPS admin to finish setting up your access."
        showSignOut
      />
    );
  }
  if (!canAccess(area, state.profile.role)) return <Navigate to="/" replace />;
  return <>{children}</>;
}
