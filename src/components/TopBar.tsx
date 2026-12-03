import type { ReactNode } from 'react';
import { LogOut } from 'lucide-react';
import { useAuth } from '@/hooks/auth-context';
import { ROLE_LABELS } from '@/lib/roles';
import { Badge } from './ui/badge';
import { Button } from './ui/button';

export function TopBar({ title, nav }: { title: string; nav?: ReactNode }) {
  const { state, signOut } = useAuth();
  const profile = state.status === 'signed_in' ? state.profile : null;
  return (
    <header className="border-b bg-card">
      <div className="container flex h-14 items-center gap-4">
        <span className="font-semibold text-primary">IPS</span>
        <span className="text-sm text-muted-foreground">{title}</span>
        <nav className="flex flex-1 gap-1 overflow-x-auto">{nav}</nav>
        {profile && (
          <div className="flex items-center gap-2">
            <span className="hidden text-sm sm:inline">{profile.full_name}</span>
            <Badge variant="secondary" data-testid="role-badge">
              {ROLE_LABELS[profile.role]}
            </Badge>
            <Button variant="ghost" size="icon" aria-label="Sign out" onClick={() => void signOut()}>
              <LogOut className="h-4 w-4" />
            </Button>
          </div>
        )}
      </div>
    </header>
  );
}
