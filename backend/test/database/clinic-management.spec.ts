import { type SqlExecutor } from '../../src/core/database/database';
import { assignments, employees, guardianLinks, patients, therapists, users } from '../helpers/fixtures';
import { createTestDatabase, expectSqlState, inRollback, type TestDatabase } from '../helpers/test-database';

/** Dev seed 0004. */
const seeded = {
  occupationalTherapist: '00000000-0002-4000-8000-000000000007',
  occupationalTherapistProfile: '00000000-0003-4000-8000-000000000007',
  pendingChange: '00000000-0015-4000-8000-000000000001',
} as const;

const PROPOSE = `
  insert into employee_profile_changes (employee_profile_id, bio, experience_years, consultation_languages,
                                        specializations, submitted_by)
  values ($1, 'Sample proposed biography.', 3, '{en}', '{Sample focus}', $2)
  returning id`;

const ASSIGN = `
  insert into therapist_assignments (patient_id, therapist_profile_id, service_id, starts_on, assigned_by)
  select $1, $2, id, clinic_today(), $3 from services where code = $4
  returning id`;

const END_ASSIGNMENT = `
  update therapist_assignments
     set status = 'ended', ends_on = clinic_today(), ended_by = $2, end_reason = 'Synthetic: ended.'
   where id = $1`;

const versionOf = async (tx: SqlExecutor, table: string, id: string) =>
  (await tx.query<{ version: number }>(`select version from ${table} where id = $1`, [id])).rows[0]!.version;

describe('clinic management rules (database, M04)', () => {
  let testDb: TestDatabase;

  beforeAll(async () => {
    testDb = await createTestDatabase({ seeds: ['reference', 'dev'] });
  });
  afterAll(() => testDb?.close());

  describe('versions for If-Match updates', () => {
    it.each([
      ['employee_profiles', employees.speechTherapist, "designation = 'Speech-Language Pathologist'"],
      ['patient_profiles', patients.childOne, "preferred_language = 'te'"],
      ['guardian_relationships', guardianLinks.childOneParentOne, 'can_book = false'],
    ])('counts every update of %s', (table, id, change) =>
      inRollback(testDb.db, async (tx) => {
        const before = await versionOf(tx, table, id);
        await tx.query(`update ${table} set ${change} where id = $1`, [id]);
        expect(await versionOf(tx, table, id)).toBe(before + 1);
      }),
    );

    it('counts updates of services and branches, and refuses a version below 1', () =>
      inRollback(testDb.db, async (tx) => {
        const service = await tx.query<{ version: number }>(
          "update services set sort_order = sort_order + 1 where code = 'memory_clinic' returning version",
        );
        expect(service.rows[0]!.version).toBe(2);
        const branch = await tx.query<{ version: number }>(
          "update clinic_branches set name = 'CIMHANS Nizampet' where code = 'nizampet' returning version",
        );
        expect(branch.rows[0]!.version).toBeGreaterThan(1);
        await expectSqlState(
          tx,
          '23514',
          `insert into services (code, division, name, version) values ('sample_bad', 'research_csr', 'Sample', 0)`,
        );
      }));
  });

  describe('professional profile changes', () => {
    it('are proposed by the employee’s own therapist account, one pending at a time', () =>
      inRollback(testDb.db, async (tx) => {
        // The speech therapist has a pending proposal from the dev seed.
        await expectSqlState(tx, '23505', PROPOSE, [employees.speechTherapist, users.speechTherapist]);
        await tx.query("update employee_profile_changes set status = 'withdrawn' where id = $1", [
          seeded.pendingChange,
        ]);
        const proposal = await tx.query<{ id: string }>(PROPOSE, [
          employees.speechTherapist,
          users.speechTherapist,
        ]);
        expect(proposal.rows).toHaveLength(1);

        // Somebody else's profile, an admin account, or a profile without an account: refused.
        await expectSqlState(tx, 'CH005', PROPOSE, [employees.traineeTherapist, users.speechTherapist]);
        await expectSqlState(tx, 'CH005', PROPOSE, [employees.frontDesk, users.clinicAdmin]);
        await expectSqlState(tx, 'CH005', PROPOSE, [seeded.occupationalTherapist, users.speechTherapist]);
      }));

    it('refuses non-pending starts, invalid languages and invalid specialisations', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query("update employee_profile_changes set status = 'withdrawn' where id = $1", [
          seeded.pendingChange,
        ]);
        await expectSqlState(
          tx,
          'CH004',
          `insert into employee_profile_changes (employee_profile_id, consultation_languages, submitted_by, status,
                                                 reviewed_by, reviewed_at)
           values ($1, '{en}', $2, 'approved', $3, now())`,
          [employees.speechTherapist, users.speechTherapist, users.clinicAdmin],
        );
        await expectSqlState(
          tx,
          '23514',
          `insert into employee_profile_changes (employee_profile_id, consultation_languages, submitted_by)
           values ($1, '{English}', $2)`,
          [employees.speechTherapist, users.speechTherapist],
        );
        for (const specializations of ['{x}', '{" padded "}', `{${'a'.repeat(61)}}`]) {
          await expectSqlState(
            tx,
            '23514',
            `insert into employee_profile_changes (employee_profile_id, consultation_languages, specializations,
                                                   submitted_by)
             values ($1, '{en}', $2, $3)`,
            [employees.speechTherapist, specializations, users.speechTherapist],
          );
        }
      }));

    it('are decided once, by an admin; a rejection needs a note; nothing is edited or deleted', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(
          tx,
          'CH003',
          `update employee_profile_changes set status = 'approved', reviewed_by = $2, reviewed_at = now() where id = $1`,
          [seeded.pendingChange, users.clinicalDirector],
        );
        await expectSqlState(
          tx,
          '23514',
          `update employee_profile_changes set status = 'rejected', reviewed_by = $2, reviewed_at = now() where id = $1`,
          [seeded.pendingChange, users.clinicAdmin],
        );
        await expectSqlState(
          tx,
          'CH002',
          "update employee_profile_changes set bio = 'Changed.' where id = $1",
          [seeded.pendingChange],
        );

        await tx.query(
          `update employee_profile_changes
              set status = 'rejected', reviewed_by = $2, reviewed_at = now(), review_note = 'Sample note.'
            where id = $1`,
          [seeded.pendingChange, users.clinicAdmin],
        );
        await expectSqlState(
          tx,
          'CH002',
          "update employee_profile_changes set status = 'approved' where id = $1",
          [seeded.pendingChange],
        );
        await expectSqlState(tx, 'CH002', 'delete from employee_profile_changes where id = $1', [
          seeded.pendingChange,
        ]);
      }));

    it('checks text items: trimmed, 2 to the limit, an empty list passes', async () => {
      const { rows } = await testDb.db.query<{
        ok: boolean;
        empty: boolean;
        short: boolean;
        padded: boolean;
      }>(
        `select text_items_valid('{Sample focus,Ab}', 60) as ok, text_items_valid('{}', 60) as empty,
                text_items_valid('{a}', 60) as short, text_items_valid('{" a b"}', 60) as padded`,
      );
      expect(rows[0]).toEqual({ ok: true, empty: true, short: false, padded: false });
    });
  });

  describe('therapist assignments', () => {
    it('start as active, only for patients who are active or on hold', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH004', ASSIGN, [
          patients.childTwo,
          therapists.speech,
          users.clinicAdmin,
          'speech_language_therapy',
        ]);
        await expectSqlState(
          tx,
          'CH004',
          `insert into therapist_assignments (patient_id, therapist_profile_id, starts_on, assigned_by, status,
                                              ends_on, ended_by)
           values ($1, $2, clinic_today(), $3, 'ended', clinic_today(), $3)`,
          [patients.childFour, therapists.speech, users.clinicAdmin],
        );
        await tx.query("update patient_profiles set status = 'on_hold' where id = $1", [patients.childFour]);
        const created = await tx.query(ASSIGN, [
          patients.childFour,
          therapists.speech,
          users.clinicAdmin,
          'speech_language_therapy',
        ]);
        expect(created.rows).toHaveLength(1);
      }));

    it('only end, keep their patient, therapist, service and start, and never reopen', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query("update therapist_assignments set assignment_role = 'secondary' where id = $1", [
          assignments.childOneSpeech,
        ]);
        await expectSqlState(
          tx,
          'CH002',
          'update therapist_assignments set therapist_profile_id = $2 where id = $1',
          [assignments.childOneSpeech, therapists.trainee],
        );
        await expectSqlState(
          tx,
          'CH002',
          'update therapist_assignments set starts_on = starts_on - 1 where id = $1',
          [assignments.childOneSpeech],
        );

        await tx.query(END_ASSIGNMENT, [assignments.childOneSpeech, users.clinicAdmin]);
        const access = await tx.query<{ allowed: boolean }>(
          'select has_active_assignment($1, $2) as allowed',
          [users.speechTherapist, patients.childOne],
        );
        expect(access.rows[0]!.allowed).toBe(false);
        await expectSqlState(
          tx,
          'CH002',
          "update therapist_assignments set status = 'active', ends_on = null, ended_by = null where id = $1",
          [assignments.childOneSpeech],
        );
        await expectSqlState(
          tx,
          'CH002',
          "update therapist_assignments set end_reason = 'Changed.' where id = $1",
          [assignments.childOneSpeech],
        );
      }));
  });

  describe('patient discharge and archive', () => {
    it('wait until no therapist assignment is active', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH004', "update patient_profiles set status = 'discharged' where id = $1", [
          patients.childOne,
        ]);
        await tx.query(END_ASSIGNMENT, [assignments.childOneSpeech, users.clinicAdmin]);
        await tx.query("update patient_profiles set status = 'discharged' where id = $1", [
          patients.childOne,
        ]);
        await tx.query("update patient_profiles set status = 'archived' where id = $1", [patients.childOne]);
        const status = await tx.query<{ status: string }>(
          'select status from patient_profiles where id = $1',
          [patients.childOne],
        );
        expect(status.rows[0]!.status).toBe('archived');
      }));

    it('leave holds alone: a patient on hold keeps the care team', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query("update patient_profiles set status = 'on_hold' where id = $1", [patients.childOne]);
        const access = await tx.query<{ allowed: boolean }>(
          'select has_active_assignment($1, $2) as allowed',
          [users.speechTherapist, patients.childOne],
        );
        expect(access.rows[0]!.allowed).toBe(true);
      }));

    it('archive a registration that was never activated without a patient number (0012)', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query("update patient_profiles set status = 'archived' where id = $1", [patients.childTwo]);
        const archived = await tx.query<{ status: string; patient_number: string | null }>(
          'select status, patient_number from patient_profiles where id = $1',
          [patients.childTwo],
        );
        expect(archived.rows[0]).toEqual({ status: 'archived', patient_number: null });
      }));

    it('keep the number of every activated patient (0012)', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, '23514', 'update patient_profiles set patient_number = null where id = $1', [
          patients.childOne,
        ]);
        // An archived record has a number and an activation, or neither.
        await expectSqlState(
          tx,
          '23514',
          "update patient_profiles set status = 'archived', patient_number = 'CIM-2026-999999' where id = $1",
          [patients.childTwo],
        );
      }));
  });

  describe('therapist profiles of clinical employees', () => {
    it('exist for every clinical employee with a therapist account or none, without clinical access', async () => {
      const { rows } = await testDb.db.query<{ missing: number; occupational_access: string | null }>(
        `select (select count(*)::int
                   from employee_profiles ep
                   left join users u on u.id = ep.user_id
                  where ep.is_clinical and (ep.user_id is null or u.account_type = 'therapist')
                    and not exists (select 1 from therapist_profiles tp where tp.employee_profile_id = ep.id)) as missing,
                (select clinical_access_approved_at::text from therapist_profiles where id = $1) as occupational_access`,
        [seeded.occupationalTherapistProfile],
      );
      expect(rows[0]).toEqual({ missing: 0, occupational_access: null });
    });
  });
});
