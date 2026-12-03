import { useAuth } from '@/hooks/auth-context';
import { Button } from './ui/button';

export function FullPageMessage({ title, body, showSignOut }: { title: string; body?: string; showSignOut?: boolean }) {
  const { signOut } = useAuth();
  return (
    <main className="flex min-h-screen items-center justify-center p-4">
      <div className="max-w-sm space-y-3 text-center">
        <h1 className="text-lg font-semibold">{title}</h1>
        {body && <p className="text-sm text-muted-foreground">{body}</p>}
        {showSignOut && (
          <Button variant="outline" onClick={() => void signOut()}>
            Sign out
          </Button>
        )}
      </div>
    </main>
  );
}
