import { describe, expect, it } from 'vitest';
import {
  ACCESS_SCOPES,
  LOCATION_TYPES,
  PERMISSION_KEYS,
  USER_ROLES,
  isPermission,
  type User,
} from './index';

describe('shared constants', () => {
  it('lists the four location types', () => {
    expect([...LOCATION_TYPES]).toEqual(['factory', 'outlet', 'office', 'warehouse']);
  });

  it('has unique, well-formed permission keys including sales.create', () => {
    expect(new Set(PERMISSION_KEYS).size).toBe(PERMISSION_KEYS.length);
    expect(PERMISSION_KEYS).toContain('sales.create');
    for (const key of PERMISSION_KEYS) {
      expect(key).toMatch(/^[a-z_]+\.[a-z_]+$/);
    }
  });

  it('isPermission accepts known keys and rejects unknown ones', () => {
    expect(isPermission('sales.create')).toBe(true);
    expect(isPermission('sales.fly')).toBe(false);
  });

  it('defines roles and access scopes', () => {
    expect([...USER_ROLES]).toEqual(['admin', 'operator']);
    expect([...ACCESS_SCOPES]).toEqual(['all_locations', 'assigned_locations']);
  });

  it('allows a typed Admin user with all_locations scope', () => {
    const admin: User = {
      id: '01TESTADMIN',
      username: 'admin',
      displayName: 'Admin',
      role: 'admin',
      accessScope: 'all_locations',
      locationIds: [],
      permissionOverrides: {},
      isActive: true,
    };
    expect(admin.accessScope).toBe('all_locations');
  });
});
