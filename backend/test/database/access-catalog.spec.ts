import { PERMISSIONS } from '../../src/core/auth/permissions';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

/** Held by every base role (not by the two elevated clinical roles, which add to the therapist role). */
const SHARED = [
  'profile.manage_own',
  'directory.view',
  'messages.use',
  'notifications.view_own',
  'privacy.submit_own',
  'files.upload',
];

/**
 * The role → permission matrix of docs/05-permissions.md. Changing who may do what means
 * changing that document, a new migration and this list together.
 */
const EXPECTED_MATRIX: Record<string, readonly string[]> = {
  parent: [
    ...SHARED,
    'children.register',
    'children.view_own',
    'appointments.book_own',
    'appointments.view_own',
    'appointments.cancel_own',
    'tasks.view_own',
    'tasks.submit_own',
    'reports.view_released_own',
    'billing.view_own',
  ],
  therapist: [
    ...SHARED,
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
    'escalations.raise',
  ],
  clinical_supervisor: ['resources.approve', 'supervision.review'],
  clinical_director: [
    'resources.approve',
    'supervision.review',
    'clinical_access.approve',
    'roles.grant_clinical',
    'break_glass.use',
    'escalations.handle_clinical',
  ],
  front_desk: [
    ...SHARED,
    'patients.view_admin',
    'patients.manage',
    'guardians.verify',
    'appointments.manage_all',
    'escalations.raise',
  ],
  clinic_admin: [
    ...SHARED,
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
    'billing.view_all',
    'roles.view',
    'escalations.raise',
    'escalations.handle_admin',
  ],
  billing_officer: [...SHARED, 'patients.view_admin', 'billing.manage', 'billing.view_all'],
  super_admin: [
    ...SHARED,
    'roles.view',
    'roles.manage',
    'audit.view',
    'privacy_requests.manage',
    'consents.manage',
    'users.manage_security',
    'settings.manage',
    'invitations.manage',
    'analytics.view',
    'escalations.handle_admin',
  ],
};

/** Permissions that expose clinical content or clinical decisions. */
const CLINICAL = [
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
  'resources.approve',
  'supervision.review',
  'clinical_access.approve',
  'roles.grant_clinical',
  'break_glass.use',
  'escalations.handle_clinical',
];

const sorted = (values: Iterable<string>) => [...values].sort();

describe('access catalogue (database)', () => {
  let testDb: TestDatabase;
  let matrix: Record<string, string[]>;
  let accountTypes: Record<string, string>;

  beforeAll(async () => {
    testDb = await createTestDatabase();
    const rows = await testDb.db.query<{ role: string; account_type: string; permissions: string[] }>(
      `select r.key as role, r.account_type,
              coalesce(array_agg(p.key order by p.key) filter (where p.key is not null), '{}') as permissions
         from roles r
         left join role_permissions rp on rp.role_id = r.id
         left join permissions p on p.id = rp.permission_id
        group by r.key, r.account_type`,
    );
    matrix = Object.fromEntries(rows.rows.map((row) => [row.role, row.permissions]));
    accountTypes = Object.fromEntries(rows.rows.map((row) => [row.role, row.account_type]));
  });
  afterAll(() => testDb?.close());

  it('uses exactly the permission keys the API checks', async () => {
    const keys = await testDb.db.query<{ key: string }>('select key from permissions');
    expect(new Set(PERMISSIONS).size).toBe(PERMISSIONS.length);
    expect(sorted(keys.rows.map((row) => row.key))).toEqual(sorted(PERMISSIONS));
  });

  it('grants each role exactly the documented permissions', () => {
    const expected = Object.fromEntries(
      Object.entries(EXPECTED_MATRIX).map(([role, permissions]) => [role, sorted(permissions)]),
    );
    expect(matrix).toEqual(expected);
  });

  it('grants every permission to at least one role', () => {
    const granted = new Set(Object.values(matrix).flat());
    expect(PERMISSIONS.filter((key) => !granted.has(key))).toEqual([]);
  });

  it('keeps clinical permissions away from parent and admin roles', () => {
    for (const [role, permissions] of Object.entries(matrix)) {
      if (accountTypes[role] !== 'therapist') {
        expect({ role, clinical: permissions.filter((key) => CLINICAL.includes(key)) }).toEqual({
          role,
          clinical: [],
        });
      }
    }
  });

  it('marks only the clinical supervisor and director roles as granted by the clinical director', async () => {
    const elevated = await testDb.db.query<{ key: string }>(
      'select key from roles where grant_requires_clinical_director order by key',
    );
    expect(elevated.rows.map((row) => row.key)).toEqual(['clinical_director', 'clinical_supervisor']);
  });
});
