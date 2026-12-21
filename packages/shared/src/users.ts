import type { Permission } from './permissions';

export const USER_ROLES = ['admin', 'operator'] as const;
export type UserRole = (typeof USER_ROLES)[number];

/**
 * all_locations: sees and acts on every location (Admin).
 * assigned_locations: restricted to the user's assigned locations (Operator).
 */
export const ACCESS_SCOPES = ['all_locations', 'assigned_locations'] as const;
export type AccessScope = (typeof ACCESS_SCOPES)[number];

export interface User {
  /** ULID text id. */
  id: string;
  username: string;
  displayName: string;
  role: UserRole;
  accessScope: AccessScope;
  /** Assigned location ids. Ignored when accessScope is all_locations. */
  locationIds: string[];
  /** Per-user grants/denials applied on top of the role defaults. */
  permissionOverrides: Partial<Record<Permission, boolean>>;
  /** Users are deactivated, never deleted. */
  isActive: boolean;
}
