import type { Session } from '@supabase/supabase-js';
import { createContext, useContext } from 'react';
import type { Role } from '@/lib/roles';

export interface Profile {
  id: string;
  org_id: string;
  full_name: string;
  role: Role;
}

export type AuthState =
  | { status: 'loading' }
  | { status: 'signed_out' }
  | { status: 'no_profile'; session: Session }
  | { status: 'signed_in'; session: Session; profile: Profile };

export interface AuthValue {
  state: AuthState;
  signOut: () => Promise<void>;
}

export const AuthContext = createContext<AuthValue | null>(null);

export function useAuth(): AuthValue {
  const value = useContext(AuthContext);
  if (!value) throw new Error('useAuth must be used inside <AuthProvider>');
  return value;
}
