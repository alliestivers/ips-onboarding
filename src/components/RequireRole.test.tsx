import type { Session } from '@supabase/supabase-js';
import { render, screen } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';
import { describe, expect, it } from 'vitest';
import { AuthContext, type AuthState } from '@/hooks/auth-context';
import { homePathFor, ROLES, type Role } from '@/lib/roles';
import { RequireRole } from './RequireRole';

const session = { user: { id: 'u1' } } as Session;

function signedIn(role: Role): AuthState {
  return { status: 'signed_in', session, profile: { id: 'p1', org_id: 'o1', full_name: 'Test User', role } };
}

/** Mirrors the real route tree with stub pages so no network is involved. */
function renderAt(path: string, state: AuthState) {
  const home = state.status === 'signed_in' ? homePathFor(state.profile.role, 'app-1') : '/login';
  return render(
    <AuthContext.Provider value={{ state, signOut: async () => {} }}>
      <MemoryRouter initialEntries={[path]} future={{ v7_startTransition: true, v7_relativeSplatPath: true }}>
        <Routes>
          <Route path="/" element={<div>home redirect to {home}</div>} />
          <Route path="/login" element={<div>login page</div>} />
          <Route path="/app" element={<RequireRole area="staff"><div>staff area</div></RequireRole>} />
          <Route path="/a/:id" element={<RequireRole area="portal"><div>merchant portal</div></RequireRole>} />
          <Route path="/partners" element={<RequireRole area="partners"><div>partner portal</div></RequireRole>} />
        </Routes>
      </MemoryRouter>
    </AuthContext.Provider>,
  );
}

describe('RequireRole', () => {
  it('sends signed-out users to login', () => {
    renderAt('/app', { status: 'signed_out' });
    expect(screen.getByText('login page')).toBeInTheDocument();
  });

  it('shows a loading state while the session resolves', () => {
    renderAt('/partners', { status: 'loading' });
    expect(screen.getByText('Loading…')).toBeInTheDocument();
  });

  it('blocks users without a profile', () => {
    renderAt('/app', { status: 'no_profile', session });
    expect(screen.getByText("Your account isn't set up yet")).toBeInTheDocument();
  });

  const areas = [
    { path: '/app', text: 'staff area', allowed: ['owner', 'admin', 'ops', 'rep', 'installer'] },
    { path: '/a/app-1', text: 'merchant portal', allowed: ['merchant'] },
    { path: '/partners', text: 'partner portal', allowed: ['agent'] },
  ];

  for (const area of areas) {
    for (const role of ROLES) {
      const allowed = area.allowed.includes(role);
      it(`${role} ${allowed ? 'can' : 'cannot'} open ${area.path}`, () => {
        renderAt(area.path, signedIn(role));
        if (allowed) {
          expect(screen.getByText(area.text)).toBeInTheDocument();
        } else {
          expect(screen.queryByText(area.text)).not.toBeInTheDocument();
          expect(screen.getByText(`home redirect to ${homePathFor(role, 'app-1')}`)).toBeInTheDocument();
        }
      });
    }
  }
});
