import { describe, expect, it } from 'vitest';
import { AREA_ROLES, canAccess, homePathFor, isRole, isStaff, ROLES, type Role } from './roles';

describe('roles', () => {
  it('matches the database enum', () => {
    expect(ROLES).toEqual(['owner', 'admin', 'ops', 'rep', 'installer', 'agent', 'merchant']);
  });

  it('validates role strings', () => {
    expect(isRole('ops')).toBe(true);
    expect(isRole('superuser')).toBe(false);
    expect(isRole(undefined)).toBe(false);
  });

  const expected: Record<Role, { staff: boolean; portal: boolean; partners: boolean; home: string }> = {
    owner: { staff: true, portal: false, partners: false, home: '/app' },
    admin: { staff: true, portal: false, partners: false, home: '/app' },
    ops: { staff: true, portal: false, partners: false, home: '/app' },
    rep: { staff: true, portal: false, partners: false, home: '/app' },
    installer: { staff: true, portal: false, partners: false, home: '/app' },
    agent: { staff: false, portal: false, partners: true, home: '/partners' },
    merchant: { staff: false, portal: true, partners: false, home: '/a/app-1' },
  };

  it.each(ROLES)('%s can enter exactly its own area and lands at home', (role) => {
    const e = expected[role];
    expect(canAccess('staff', role)).toBe(e.staff);
    expect(canAccess('portal', role)).toBe(e.portal);
    expect(canAccess('partners', role)).toBe(e.partners);
    expect(isStaff(role)).toBe(e.staff);
    expect(homePathFor(role, 'app-1')).toBe(e.home);
  });

  it('every role belongs to exactly one area', () => {
    for (const role of ROLES) {
      const areas = Object.entries(AREA_ROLES).filter(([, roles]) => roles.includes(role));
      expect(areas).toHaveLength(1);
    }
  });

  it('denies access with no role', () => {
    expect(canAccess('staff', null)).toBe(false);
    expect(canAccess('portal', undefined)).toBe(false);
  });
});
