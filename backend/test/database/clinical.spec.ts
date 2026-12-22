import { type SqlExecutor } from '../../src/core/database/database';
import { notes, patients, plans, reports, tasks, therapists, users } from '../helpers/fixtures';
import { createTestDatabase, expectSqlState, inRollback, type TestDatabase } from '../helpers/test-database';

const WRITE_NOTE = `
  insert into clinical_notes (patient_id, author_user_id, note_type, body, amends_note_id)
  values ($1, $2, 'observation', 'Synthetic note text.', $3)
  returning id`;

const SUBMIT = `
  insert into task_submissions (occurrence_id, submitted_by, completion_status, completed_on)
  select id, $3, 'done', clinic_today() from task_occurrences where task_id = $1 and sequence = $2`;

const occurrenceStatus = async (tx: SqlExecutor, sequence: number) =>
  (
    await tx.query<{ status: string }>(
      'select status from task_occurrences where task_id = $1 and sequence = $2',
      [tasks.pictureNaming, sequence],
    )
  ).rows[0]!.status;

/** Assigns the trainee (who requires supervision) to Child One and lets them draft a plan. */
async function traineePlan(tx: SqlExecutor): Promise<string> {
  await tx.query(
    `insert into therapist_assignments (patient_id, therapist_profile_id, service_id, starts_on, assigned_by)
     select $1, $2, id, clinic_today(), $3 from services where code = 'behaviour_therapy'`,
    [patients.childOne, therapists.trainee, users.clinicAdmin],
  );
  const plan = await tx.query<{ id: string }>(
    `insert into therapy_plans (patient_id, therapist_profile_id, title, created_by)
     values ($1, $2, 'Sample behaviour plan', $3) returning id`,
    [patients.childOne, therapists.trainee, users.traineeTherapist],
  );
  return plan.rows[0]!.id;
}

const ACTIVATE_PLAN = `
  update therapy_plans set status = 'active', approved_by = $2, approved_at = now(), starts_on = clinic_today()
   where id = $1`;

describe('clinical rules (database)', () => {
  let testDb: TestDatabase;

  beforeAll(async () => {
    testDb = await createTestDatabase({ seeds: ['reference', 'dev'] });
  });
  afterAll(() => testDb?.close());

  describe('clinical notes', () => {
    it('never change or disappear once signed', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH002', "update clinical_notes set body = 'changed' where id = $1", [
          notes.signedSession,
        ]);
        await expectSqlState(
          tx,
          'CH002',
          "update clinical_notes set visibility = 'care_team' where id = $1",
          [notes.signedSession],
        );
        await expectSqlState(tx, 'CH002', 'delete from clinical_notes where id = $1', [notes.signedSession]);
      }));

    it('are corrected by an amending note that refers to a signed note', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query(WRITE_NOTE, [patients.childOne, users.speechTherapist, notes.signedSession]);
        const draft = await tx.query<{ id: string }>(WRITE_NOTE, [
          patients.childOne,
          users.speechTherapist,
          null,
        ]);
        await expectSqlState(tx, 'CH003', WRITE_NOTE, [
          patients.childOne,
          users.speechTherapist,
          draft.rows[0]!.id,
        ]);
        await tx.query("update clinical_notes set status = 'signed', signed_at = now() where id = $1", [
          draft.rows[0]!.id,
        ]);
        await expectSqlState(
          tx,
          'CH002',
          "update clinical_notes set status = 'draft', signed_at = null where id = $1",
          [draft.rows[0]!.id],
        );
      }));

    it('are written only by therapists with clinical access to the patient', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH006', WRITE_NOTE, [patients.childOne, users.traineeTherapist, null]);
        await expectSqlState(tx, 'CH006', WRITE_NOTE, [patients.childOne, users.clinicAdmin, null]);
        await expectSqlState(tx, 'CH006', WRITE_NOTE, [patients.childTwo, users.speechTherapist, null]);
      }));
  });

  describe('break-glass access', () => {
    const OPEN = `
      insert into break_glass_sessions (user_id, patient_id, reason, expires_at)
      values ($1, $2, 'Synthetic reason: urgent review requested by the family.', now() + interval '1 hour')
      returning id`;

    it('is limited to active clinical directors, time-boxed, and can only be ended', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH005', OPEN, [users.speechTherapist, patients.childTwo]);
        await expectSqlState(tx, 'CH006', WRITE_NOTE, [patients.childTwo, users.clinicalDirector, null]);

        const session = await tx.query<{ id: string }>(OPEN, [users.clinicalDirector, patients.childTwo]);
        await tx.query(WRITE_NOTE, [patients.childTwo, users.clinicalDirector, null]);

        const id = session.rows[0]!.id;
        await expectSqlState(
          tx,
          'CH002',
          "update break_glass_sessions set reason = 'Rewritten reason text here.' where id = $1",
          [id],
        );
        await tx.query('update break_glass_sessions set ended_at = now() where id = $1', [id]);
        await expectSqlState(tx, 'CH002', 'update break_glass_sessions set ended_at = now() where id = $1', [
          id,
        ]);
        await expectSqlState(tx, 'CH006', WRITE_NOTE, [patients.childTwo, users.clinicalDirector, null]);
        await expectSqlState(
          tx,
          '23514',
          `insert into break_glass_sessions (user_id, patient_id, reason, expires_at)
           values ($1, $2, 'Synthetic reason: urgent review requested.', now() + interval '5 hours')`,
          [users.clinicalDirector, patients.childTwo],
        );
      }));
  });

  describe('therapy plans', () => {
    it('need the supervisor (or a director) to approve a supervised therapist\u2019s plan', () =>
      inRollback(testDb.db, async (tx) => {
        const planId = await traineePlan(tx);
        await expectSqlState(tx, 'CH005', ACTIVATE_PLAN, [planId, users.traineeTherapist]);
        await expectSqlState(tx, 'CH005', ACTIVATE_PLAN, [planId, users.speechTherapist]);
        await tx.query(ACTIVATE_PLAN, [planId, users.clinicalDirector]);
      }));

    it('are created only by a therapist assigned to the patient', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(
          tx,
          'CH006',
          `insert into therapy_plans (patient_id, therapist_profile_id, title, created_by)
           values ($1, $2, 'Sample plan', $3)`,
          [patients.childTwo, therapists.speech, users.speechTherapist],
        );
        await expectSqlState(
          tx,
          'CH006',
          `insert into therapy_plans (patient_id, therapist_profile_id, title, created_by)
           values ($1, $2, 'Sample plan', $3)`,
          [patients.childOne, therapists.speech, users.clinicalDirector],
        );
      }));

    it('keep a full snapshot of every change, and freeze once completed', () =>
      inRollback(testDb.db, async (tx) => {
        const count = async () =>
          (
            await tx.query<{ n: number }>(
              'select count(*)::int as n from therapy_plan_revisions where plan_id = $1',
              [plans.childOneSpeech],
            )
          ).rows[0]!.n;
        const before = await count();
        await tx.query('update therapy_plans set review_on = clinic_today() + 30 where id = $1', [
          plans.childOneSpeech,
        ]);
        expect(await count()).toBe(before + 1);

        const latest = await tx.query<{ snapshot: { plan: { review_on: string }; goals: unknown[] } }>(
          'select snapshot from therapy_plan_revisions where plan_id = $1 order by id desc limit 1',
          [plans.childOneSpeech],
        );
        expect(latest.rows[0]!.snapshot.goals).toHaveLength(2);

        await tx.query(
          "update therapy_plans set status = 'completed', ends_on = clinic_today() where id = $1",
          [plans.childOneSpeech],
        );
        await expectSqlState(tx, 'CH002', "update therapy_plans set title = 'Changed' where id = $1", [
          plans.childOneSpeech,
        ]);
        await expectSqlState(
          tx,
          'CH002',
          "insert into therapy_plan_goals (plan_id, description) values ($1, 'A late goal')",
          [plans.childOneSpeech],
        );
        await tx.query("update therapy_plans set status = 'archived' where id = $1", [plans.childOneSpeech]);
        await expectSqlState(tx, 'CH004', "update therapy_plans set status = 'active' where id = $1", [
          plans.childOneSpeech,
        ]);
      }));
  });

  describe('home activities', () => {
    it('accept submissions only from verified guardians, never edited afterwards', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH006', SUBMIT, [tasks.pictureNaming, 3, users.parentTwo]);
        await expectSqlState(tx, 'CH006', SUBMIT, [tasks.pictureNaming, 3, users.speechTherapist]);
        await tx.query(SUBMIT, [tasks.pictureNaming, 3, users.parentOne]);

        await expectSqlState(tx, 'CH001', "update task_submissions set observations = 'edited'");
        await expectSqlState(tx, 'CH001', 'delete from task_submissions');
      }));

    it('close an occurrence to submissions once it is reviewed or cancelled', () =>
      inRollback(testDb.db, async (tx) => {
        expect(await occurrenceStatus(tx, 1)).toBe('reviewed');
        await expectSqlState(tx, 'CH004', SUBMIT, [tasks.pictureNaming, 1, users.parentOne]);
        await expectSqlState(
          tx,
          'CH004',
          "update task_occurrences set status = 'submitted' where task_id = $1 and sequence = 1",
          [tasks.pictureNaming],
        );

        // Late submissions are welcome: overdue → submitted.
        expect(await occurrenceStatus(tx, 2)).toBe('overdue');
        await tx.query(SUBMIT, [tasks.pictureNaming, 2, users.parentOne]);
        await tx.query(
          "update task_occurrences set status = 'submitted' where task_id = $1 and sequence = 2",
          [tasks.pictureNaming],
        );
      }));

    it('take feedback only from therapists assigned to the patient', () =>
      inRollback(testDb.db, async (tx) => {
        const feedback = `
          insert into task_feedback (occurrence_id, author_user_id, kind, body)
          select id, $2, 'comment', 'Synthetic comment.' from task_occurrences where task_id = $1 and sequence = 2`;
        await expectSqlState(tx, 'CH006', feedback, [tasks.pictureNaming, users.traineeTherapist]);
        await expectSqlState(tx, 'CH006', feedback, [tasks.pictureNaming, users.parentOne]);
        await tx.query(feedback, [tasks.pictureNaming, users.speechTherapist]);
        await expectSqlState(tx, 'CH001', "update task_feedback set body = 'edited'");
      }));

    it('link only approved resources and are cancelled rather than deleted once assigned', () =>
      inRollback(testDb.db, async (tx) => {
        const draft = await tx.query<{ id: string }>(
          `insert into resources (title, kind, external_url, created_by)
           values ('Sample draft resource', 'link', 'https://example.com/draft', $1) returning id`,
          [users.speechTherapist],
        );
        await expectSqlState(
          tx,
          'CH005',
          'insert into task_resources (task_id, resource_id) values ($1, $2)',
          [tasks.pictureNaming, draft.rows[0]!.id],
        );
        await expectSqlState(
          tx,
          'CH005',
          "update resources set status = 'approved', approved_by = $2, approved_at = now() where id = $1",
          [draft.rows[0]!.id, users.speechTherapist],
        );
        await expectSqlState(tx, 'CH002', 'delete from therapy_tasks where id = $1', [tasks.pictureNaming]);
      }));
  });

  describe('progress reports', () => {
    it('freeze content once approved and released, and can be withdrawn but not re-released', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query(
          "update progress_reports set status = 'approved', approved_by = $2, approved_at = now() where id = $1",
          [reports.draft, users.speechTherapist],
        );
        await expectSqlState(tx, 'CH002', "update progress_reports set body = 'changed' where id = $1", [
          reports.draft,
        ]);

        // Reopen as a draft to edit, then approve again.
        await tx.query(
          "update progress_reports set status = 'draft', approved_by = null, approved_at = null where id = $1",
          [reports.draft],
        );
        await tx.query("update progress_reports set body = 'Corrected synthetic text.' where id = $1", [
          reports.draft,
        ]);
        await tx.query(
          "update progress_reports set status = 'approved', approved_by = $2, approved_at = now() where id = $1",
          [reports.draft, users.speechTherapist],
        );

        await expectSqlState(
          tx,
          'CH006',
          "update progress_reports set status = 'released', released_by = $2, released_at = now() where id = $1",
          [reports.draft, users.traineeTherapist],
        );
        await tx.query(
          "update progress_reports set status = 'released', released_by = $2, released_at = now() where id = $1",
          [reports.draft, users.speechTherapist],
        );
        await expectSqlState(tx, 'CH002', "update progress_reports set title = 'Changed' where id = $1", [
          reports.draft,
        ]);
        await expectSqlState(tx, 'CH002', 'delete from progress_reports where id = $1', [reports.draft]);

        await tx.query(
          `update progress_reports set status = 'withdrawn', withdrawn_by = $2, withdrawn_at = now(),
                  withdrawal_reason = 'Released to the wrong family by mistake.' where id = $1`,
          [reports.draft, users.clinicalDirector],
        );
        await expectSqlState(tx, 'CH004', "update progress_reports set status = 'released' where id = $1", [
          reports.draft,
        ]);
      }));

    it('are approved by a supervisor when the author is supervised', () =>
      inRollback(testDb.db, async (tx) => {
        await traineePlan(tx);
        const report = await tx.query<{ id: string }>(
          `insert into progress_reports (patient_id, therapist_profile_id, title, period_start, period_end, body, created_by)
           values ($1, $2, 'Sample report', clinic_today() - 30, clinic_today(), 'Synthetic text.', $3) returning id`,
          [patients.childOne, therapists.trainee, users.traineeTherapist],
        );
        const approve =
          "update progress_reports set status = 'approved', approved_by = $2, approved_at = now() where id = $1";
        await expectSqlState(tx, 'CH005', approve, [report.rows[0]!.id, users.traineeTherapist]);
        await tx.query(approve, [report.rows[0]!.id, users.clinicalDirector]);
      }));
  });
});
