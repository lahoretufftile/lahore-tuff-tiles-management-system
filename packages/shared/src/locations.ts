/**
 * Locations are DATA, never hardcoded. Nothing in the codebase may assume
 * exactly two locations (one Factory and one Outlet is only the initial setup).
 */
export const LOCATION_TYPES = ['factory', 'outlet', 'office', 'warehouse'] as const;

export type LocationType = (typeof LOCATION_TYPES)[number];

export interface Location {
  /** ULID text id. */
  id: string;
  /** Short unique code, e.g. "FAC-1". Data, not an enum. */
  code: string;
  name: string;
  type: LocationType;
  isActive: boolean;
}
