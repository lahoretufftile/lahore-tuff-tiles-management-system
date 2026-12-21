# Permissions

Roles at launch: **Admin** and **Operator**. Permission keys use the form `<area>.<action>` and are
listed in `packages/shared/src/permissions.ts`.

**The Operator defaults below are proposals.** The Admin can change them, per role and per user
(through `user_permission_overrides`).

## Access scope

- **Admin:** `all_locations`.
- **Operator:** `assigned_locations` — only the locations assigned to them (`user_locations`).

## Default matrix

| Capability                       | Admin | Operator (proposed default)      |
| -------------------------------- | :---: | -------------------------------- |
| Create sales                     |  ✅   | ✅                               |
| Credit sales                     |  ✅   | ✅ within a credit limit         |
| Record customer payments         |  ✅   | ✅                               |
| Create customers                 |  ✅   | ✅                               |
| Record purchases                 |  ✅   | ✅                               |
| Record production                |  ✅   | ✅                               |
| Request stock transfers          |  ✅   | ✅                               |
| Record expenses                  |  ✅   | ✅                               |
| View assigned-location reports   |  ✅   | ✅                               |
| Combined (all-location) reports  |  ✅   | ❌                               |
| Manage users / roles / locations |  ✅   | ❌                               |
| Supplier payments                |  ✅   | ❌                               |
| Stock adjustments                |  ✅   | ❌                               |
| Void / reverse posted records    |  ✅   | ❌                               |
| Discounts                        |  ✅   | ❌ (can be enabled by the Admin) |
| View audit log                   |  ✅   | ❌                               |
| Export data                      |  ✅   | ❌                               |

## Rules

- At least one Admin must always be active. The system must refuse to deactivate or demote the last
  active Admin.
- Users are deactivated, never deleted.
- Every location-scoped action is checked against the user's assigned locations.
- Sensitive actions (voids, adjustments, permission changes) are written to the audit log.
