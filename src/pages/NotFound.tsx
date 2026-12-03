import { Link } from 'react-router-dom';

export function NotFound() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-2 p-4">
      <h1 className="text-lg font-semibold">Page not found</h1>
      <Link className="text-sm text-primary underline" to="/">Go home</Link>
    </main>
  );
}
