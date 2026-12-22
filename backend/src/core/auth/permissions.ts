/**
 * Permission keys. Must match database/migrations/0009_access_catalog.sql exactly
 * (test/database/access-catalog.spec.ts compares them). Which roles hold which permissions is
 * decided in the database, not here: see docs/05-permissions.md.
 */
export const PERMISSIONS = [
  // every account type
  'profile.manage_own',
  'directory.view',
  'messages.use',
  'notifications.view_own',
  'privacy.submit_own',
  'files.upload',
  // parents
  'children.register',
  'children.view_own',
  'appointments.book_own',
  'appointments.view_own',
  'appointments.cancel_own',
  'tasks.view_own',
  'tasks.submit_own',
  'reports.view_released_own',
  'billing.view_own',
  // therapists (clinical)
  'patients.view_assigned',
  'plans.manage',
  'plans.approve',
  'tasks.manage',
  'tasks.review',
  'notes.write',
  'notes.read_care_team',
  'reports.manage',
  'reports.approve',
  'reports.release',
  'availability.manage_own',
  'appointments.manage_assigned',
  'resources.create',
  'resources.approve',
  'supervision.review',
  'clinical_access.approve',
  'roles.grant_clinical',
  'break_glass.use',
  'escalations.handle_clinical',
  // staff
  'escalations.raise',
  // administration (never clinical content)
  'patients.view_admin',
  'patients.manage',
  'guardians.verify',
  'parents.manage',
  'employees.manage',
  'invitations.manage',
  'assignments.manage',
  'appointments.manage_all',
  'availability.manage_all',
  'services.manage',
  'settings.manage',
  'announcements.manage',
  'analytics.view',
  'tasks.view_aggregates',
  'billing.manage',
  'billing.view_all',
  'roles.view',
  'roles.manage',
  'audit.view',
  'privacy_requests.manage',
  'consents.manage',
  'users.manage_security',
  'escalations.handle_admin',
] as const;

export type PermissionKey = (typeof PERMISSIONS)[number];
