import { NavLink, Outlet } from 'react-router-dom';
import { TopBar } from '@/components/TopBar';
import { cn } from '@/lib/utils';

const links = [
  { to: '/app', label: 'Today', end: true },
  { to: '/app/pipeline', label: 'Pipeline', end: false },
];

export function StaffLayout() {
  return (
    <div className="min-h-screen bg-muted/40">
      <TopBar
        title="Staff"
        nav={links.map((l) => (
          <NavLink key={l.to} to={l.to} end={l.end}
            className={({ isActive }) =>
              cn('rounded-md px-3 py-1.5 text-sm', isActive ? 'bg-secondary font-medium' : 'text-muted-foreground')}>
            {l.label}
          </NavLink>
        ))}
      />
      <main className="container py-6">
        <Outlet />
      </main>
    </div>
  );
}
