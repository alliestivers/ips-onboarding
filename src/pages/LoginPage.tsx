import { type FormEvent, useState } from 'react';
import { Navigate, useLocation, useNavigate } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { useAuth } from '@/hooks/auth-context';
import { supabase, supabaseConfigured } from '@/lib/supabase';

export function LoginPage() {
  const { state } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const from = (location.state as { from?: string } | null)?.from ?? '/';
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ kind: 'error' | 'info'; text: string } | null>(null);

  if (state.status === 'signed_in') return <Navigate to={from} replace />;

  async function onPassword(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setMessage(null);
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    setBusy(false);
    if (error) setMessage({ kind: 'error', text: 'Those details did not work. Check them and try again.' });
    else navigate(from, { replace: true });
  }

  async function onMagicLink() {
    if (!email) {
      setMessage({ kind: 'error', text: 'Enter your email first.' });
      return;
    }
    setBusy(true);
    setMessage(null);
    // shouldCreateUser: false — accounts are created by IPS staff, never self-registered.
    const { error } = await supabase.auth.signInWithOtp({
      email,
      options: { shouldCreateUser: false, emailRedirectTo: window.location.origin },
    });
    setBusy(false);
    setMessage(
      error
        ? { kind: 'error', text: 'We could not send a link to that address.' }
        : { kind: 'info', text: 'Check your email for a sign-in link.' },
    );
  }

  return (
    <main className="flex min-h-screen items-center justify-center bg-muted p-4">
      <Card className="w-full max-w-sm">
        <CardHeader>
          <CardTitle>Sign in to IPS</CardTitle>
          <CardDescription>Staff, partners and merchants all sign in here.</CardDescription>
        </CardHeader>
        <CardContent>
          {!supabaseConfigured && (
            <p className="mb-4 rounded-md bg-destructive/10 p-3 text-sm text-destructive">
              Supabase isn't configured. Run <code>bun run env:local</code> after <code>supabase start</code>.
            </p>
          )}
          <form className="space-y-4" onSubmit={onPassword}>
            <div className="space-y-2">
              <Label htmlFor="email">Email</Label>
              <Input id="email" type="email" autoComplete="email" required value={email}
                onChange={(e) => setEmail(e.target.value)} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="password">Password</Label>
              <Input id="password" type="password" autoComplete="current-password" value={password}
                onChange={(e) => setPassword(e.target.value)} />
            </div>
            {message && (
              <p role={message.kind === 'error' ? 'alert' : 'status'}
                className={message.kind === 'error' ? 'text-sm text-destructive' : 'text-sm text-muted-foreground'}>
                {message.text}
              </p>
            )}
            <Button type="submit" className="w-full" disabled={busy || !password}>Sign in</Button>
            <Button type="button" variant="outline" className="w-full" disabled={busy} onClick={() => void onMagicLink()}>
              Email me a sign-in link
            </Button>
          </form>
        </CardContent>
      </Card>
    </main>
  );
}
