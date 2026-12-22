import { employees, guardianLinks, patients, users } from '../helpers/fixtures';
import { createTestDatabase, expectSqlState, inRollback, type TestDatabase } from '../helpers/test-database';
import { type SqlExecutor } from '../../src/core/database/database';

const VERIFY_LINK = `
  update guardian_relationships
     set verification_status = 'verified', verification_method = 'in_person_documents',
         verified_by = $2, verified_at = now()
   where id = $1`;

const ACTIVATE_PATIENT = `
  update patient_profiles
     set status = 'active', patient_number = next_patient_number(), activated_at = now(), activated_by = $2
   where id = $1
  returning patient_number`;

/** A new therapist login with a clinical employee record, ready for a therapist profile. */
async function newTherapistEmployee(tx: SqlExecutor): Promise<{ userId: string; employeeId: string }> {
  const user = await tx.query<{ id: string }>(`
    insert into users (auth_subject, account_type, email, full_name, status)
    values ('test-new-therapist', 'therapist', 'new.therapist@example.com', 'Sample New Therapist', 'active')
    returning id`);
  const userId = user.rows[0]!.id;
  const employee = await tx.query<{ id: string }>(
    `insert into employee_profiles (user_id, branch_id, full_name, designation, directory_category, is_clinical)
     select $1, id, 'Sample New Therapist', 'Occupational Therapist', 'occupational_therapist', true
     from clinic_branches where code = 'nizampet'
     returning id`,
    [userId],
  );
  return { userId, employeeId: employee.rows[0]!.id };
}

const APPROVED_PROFILE = `
  insert into therapist_profiles (employee_profile_id, clinical_access_approval_method,
                                  clinical_access_approved_by, clinical_access_approved_at)
  values ($1, 'clinical_director', $2, now())`;

describe('people rules (database)', () => {
  let testDb: TestDatabase;

  beforeAll(async () => {
    testDb = await createTestDatabase({ seeds: ['reference', 'dev'] });
  });
  afterAll(() => testDb?.close());

  it('registers every patient as prospective first', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(
        tx,
        'CH004',
        `insert into patient_profiles (branch_id, first_name, date_of_birth, registered_by_user_id, status)
         select id, 'Sample', date '2020-01-01', $1, 'active' from clinic_branches where code = 'nizampet'`,
        [users.parentTwo],
      );
    }));

  it('activates a minor only after a guardian is verified, then assigns a CIM number', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH006', ACTIVATE_PATIENT, [patients.childTwo, users.frontDesk]);

      await tx.query(VERIFY_LINK, [guardianLinks.childTwoParentTwo, users.frontDesk]);
      const activated = await tx.query<{ patient_number: string }>(ACTIVATE_PATIENT, [
        patients.childTwo,
        users.frontDesk,
      ]);
      const number = activated.rows[0]!.patient_number;
      expect(number).toMatch(/^CIM-\d{4}-\d{6}$/);

      const childOne = await tx.query<{ patient_number: string }>(
        'select patient_number from patient_profiles where id = $1',
        [patients.childOne],
      );
      expect(number).not.toBe(childOne.rows[0]!.patient_number);
    }));

  it('lets only admin accounts verify guardians or activate patients', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH003', VERIFY_LINK, [
        guardianLinks.childTwoParentTwo,
        users.speechTherapist,
      ]);
      await expectSqlState(tx, 'CH003', VERIFY_LINK, [guardianLinks.childTwoParentTwo, users.parentOne]);
    }));

  it('starts guardian links as pending and keeps rejected links final', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(
        tx,
        'CH004',
        `insert into guardian_relationships (patient_id, parent_profile_id, relationship, verification_status)
         select $1, id, 'father', 'verified' from parent_profiles where user_id = $2`,
        [patients.childOne, users.parentTwo],
      );
      await tx.query(
        "update guardian_relationships set verification_status = 'rejected', rejected_reason = 'Documents did not match' where id = $1",
        [guardianLinks.childTwoParentTwo],
      );
      await expectSqlState(tx, 'CH004', VERIFY_LINK, [guardianLinks.childTwoParentTwo, users.frontDesk]);
    }));

  it('grants guardian access only through a verified link with the needed permission', () =>
    inRollback(testDb.db, async (tx) => {
      const check = async (userId: string, patientId: string, capability: string | null) => {
        const result = await tx.query<{ allowed: boolean }>(
          'select is_verified_guardian($1, $2, $3) as allowed',
          [userId, patientId, capability],
        );
        return result.rows[0]!.allowed;
      };
      expect(await check(users.parentOne, patients.childOne, 'book')).toBe(true);
      expect(await check(users.parentOne, patients.childOne, null)).toBe(true);
      expect(await check(users.parentTwo, patients.childTwo, null)).toBe(false); // still pending
      expect(await check(users.parentOne, patients.childTwo, null)).toBe(false); // not their child
      expect(await check(users.parentOne, patients.childOne, 'something_else')).toBe(false);

      await tx.query('update guardian_relationships set can_book = false where id = $1', [
        guardianLinks.childOneParentOne,
      ]);
      expect(await check(users.parentOne, patients.childOne, 'book')).toBe(false);
      expect(await check(users.parentOne, patients.childOne, 'message')).toBe(true);

      await tx.query("update users set status = 'suspended' where id = $1", [users.parentOne]);
      expect(await check(users.parentOne, patients.childOne, 'message')).toBe(false);
    }));

  it('requires a clinical director other than the therapist to approve clinical access', () =>
    inRollback(testDb.db, async (tx) => {
      const { userId, employeeId } = await newTherapistEmployee(tx);
      await expectSqlState(tx, 'CH005', APPROVED_PROFILE, [employeeId, userId]); // self-approval
      await expectSqlState(tx, 'CH005', APPROVED_PROFILE, [employeeId, users.speechTherapist]); // not a director
      await expectSqlState(tx, 'CH005', APPROVED_PROFILE, [employeeId, users.superAdmin]); // admins cannot
      await tx.query(APPROVED_PROFILE, [employeeId, users.clinicalDirector]);
    }));

  it('keeps therapist profiles tied to clinical employees with therapist logins', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH003', 'update employee_profiles set is_clinical = false where id = $1', [
        employees.speechTherapist,
      ]);
      await expectSqlState(tx, 'CH003', 'insert into therapist_profiles (employee_profile_id) values ($1)', [
        employees.frontDesk,
      ]);
      await expectSqlState(tx, 'CH003', 'insert into parent_profiles (user_id) values ($1)', [
        users.frontDesk,
      ]);
    }));

  it('never invites staff straight into elevated clinical roles, and invitations expire within 7 days', () =>
    inRollback(testDb.db, async (tx) => {
      const invite = `
        insert into invitations (email, account_type, role_id, employee_profile_id, token_hash, expires_at, invited_by)
        select 'invitee@example.com', 'therapist', r.id, $1, sha256(gen_random_uuid()::text::bytea), now() + $3::interval, $4
        from roles r where r.key = $2`;
      const { employeeId } = await newTherapistEmployee(tx);
      await expectSqlState(tx, 'CH005', invite, [
        employeeId,
        'clinical_director',
        '72 hours',
        users.clinicAdmin,
      ]);
      await expectSqlState(tx, '23514', invite, [employeeId, 'therapist', '8 days', users.clinicAdmin]);
      await expectSqlState(tx, 'CH003', invite, [employeeId, 'therapist', '72 hours', users.speechTherapist]);
      await tx.query(invite, [employeeId, 'therapist', '72 hours', users.clinicAdmin]);
    }));
});
