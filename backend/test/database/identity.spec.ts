import { users } from '../helpers/fixtures';
import { createTestDatabase, expectSqlState, inRollback, type TestDatabase } from '../helpers/test-database';

const GRANT = `
  insert into user_roles (user_id, role_id, granted_by)
  select $1, id, $3 from roles where key = $2`;

describe('identity rules (database)', () => {
  let testDb: TestDatabase;

  beforeAll(async () => {
    testDb = await createTestDatabase({ seeds: ['reference', 'dev'] });
  });
  afterAll(() => testDb?.close());

  it('never changes an account type: a separate account is needed instead', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH002', "update users set account_type = 'admin' where id = $1", [
        users.parentOne,
      ]);
    }));

  it('grants roles only to accounts of the matching type', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH003', GRANT, [users.parentOne, 'front_desk', users.superAdmin]);
      await expectSqlState(tx, 'CH003', GRANT, [users.clinicAdmin, 'therapist', users.superAdmin]);
    }));

  it('never lets anyone grant a role to themselves', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH005', GRANT, [users.superAdmin, 'clinic_admin', users.superAdmin]);
    }));

  it('lets only an active clinical director grant elevated clinical roles', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH005', GRANT, [
        users.speechTherapist,
        'clinical_supervisor',
        users.superAdmin,
      ]);
      await expectSqlState(tx, 'CH005', GRANT, [
        users.traineeTherapist,
        'clinical_supervisor',
        users.speechTherapist,
      ]);
      await tx.query(GRANT, [users.speechTherapist, 'clinical_supervisor', users.clinicalDirector]);

      // A director whose own clinical access is revoked can no longer grant.
      await tx.query(
        `update therapist_profiles set clinical_access_revoked_at = now()
          where employee_profile_id = (select id from employee_profiles where user_id = $1)`,
        [users.clinicalDirector],
      );
      await expectSqlState(tx, 'CH005', GRANT, [
        users.traineeTherapist,
        'clinical_supervisor',
        users.clinicalDirector,
      ]);
    }));

  it('lets ordinary roles be granted by admins only', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH003', GRANT, [users.frontDesk, 'billing_officer', users.speechTherapist]);
      await tx.query(GRANT, [users.frontDesk, 'billing_officer', users.superAdmin]);
    }));

  it('never puts a clinical permission into an admin or parent role', () =>
    inRollback(testDb.db, async (tx) => {
      const addPermission = `
        insert into role_permissions (role_id, permission_id)
        select r.id, p.id from roles r, permissions p where r.key = $1 and p.key = $2`;
      await expectSqlState(tx, 'CH003', addPermission, ['super_admin', 'notes.write']);
      await expectSqlState(tx, 'CH003', addPermission, ['clinic_admin', 'patients.view_assigned']);
      await expectSqlState(tx, 'CH003', addPermission, ['parent', 'tasks.review']);
    }));

  it('refuses to narrow a permission that roles of another type already hold', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(
        tx,
        'CH003',
        "update permissions set allowed_account_types = '{admin}' where key = 'messages.use'",
      );
      await expectSqlState(tx, 'CH002', "update roles set account_type = 'admin' where key = 'therapist'");
    }));

  it('deactivates accounts instead of deleting them, and deactivation is final', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH002', 'delete from users where id = $1', [users.parentTwo]);
      await tx.query("update users set status = 'deactivated', deactivated_at = now() where id = $1", [
        users.parentTwo,
      ]);
      await expectSqlState(tx, 'CH004', "update users set status = 'active' where id = $1", [
        users.parentTwo,
      ]);
    }));
});
