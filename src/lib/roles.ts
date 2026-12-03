// Pure role/routing rules shared by the router and tests. Mirrors public.user_role.

export const ROLES = ['owner', 'admin', 'ops', 'rep', 'installer', 'agent', 'merchant'] as const;
export type Role = (typeof ROLES)[number];

export const STAFF_ROLES: readonly Role[] = ['owner', 'admin', 'ops', 'rep', 'installer'];
export const MANAGER_ROLES: readonly Role[] = ['owner', 'admin', 'ops'];

export type Area = 'staff' | 'portal' | 'partners';

/** Which roles may enter each area of the app. The database enforces the same rules with RLS. */
export const AREA_ROLES: Record<Area, readonly Role[]> = {
  staff: STAFF_ROLES,
  portal: ['merchant'],
  partners: ['agent'],
};

export function isRole(value: unknown): value is Role {
  return typeof value === 'string' && (ROLES as readonly string[]).includes(value);
}

export function isStaff(role: Role | null | undefined): boolean {
  return !!role && STAFF_ROLES.includes(role);
}

export function canAccess(area: Area, role: Role | null | undefined): boolean {
  return !!role && AREA_ROLES[area].includes(role);
}

/** Where a signed-in user lands. Merchants need their application id. */
export function homePathFor(role: Role, applicationId?: string | null): string {
  if (isStaff(role)) return '/app';
  if (role === 'agent') return '/partners';
  return applicationId ? `/a/${applicationId}` : '/a';
}

export const ROLE_LABELS: Record<Role, string> = {
  owner: 'Owner',
  admin: 'Admin',
  ops: 'Operations',
  rep: 'Sales rep',
  installer: 'Installer',
  agent: 'Partner agent',
  merchant: 'Merchant',
};
