/**
 * Permission keys use the form "<area>.<action>". The list is the single source
 * of truth for the API and the web app. Which role gets which key by default is
 * documented in docs/permissions.md and will be stored as data in Phase 1.
 */
export const PERMISSION_KEYS = [
  // sales
  'sales.create',
  'sales.credit',
  'sales.discount',
  'sales.void',
  // customers
  'customers.create',
  'customers.view_total_balance',
  'customer_payments.record',
  // purchases and suppliers
  'purchases.record',
  'supplier_payments.record',
  // production
  'production.record',
  // inventory
  'transfers.request',
  'transfers.approve',
  'stock.adjust',
  // money
  'expenses.record',
  // reports
  'reports.view_location',
  'reports.view_combined',
  // administration
  'users.manage',
  'roles.manage',
  'locations.manage',
  'audit.view',
  'data.export',
] as const;

export type Permission = (typeof PERMISSION_KEYS)[number];

export function isPermission(value: string): value is Permission {
  return (PERMISSION_KEYS as readonly string[]).includes(value);
}
