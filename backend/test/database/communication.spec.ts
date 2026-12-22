import { type SqlExecutor } from '../../src/core/database/database';
import { assignments, conversations, guardianLinks, patients, users } from '../helpers/fixtures';
import { createTestDatabase, expectSqlState, inRollback, type TestDatabase } from '../helpers/test-database';

const JOIN = 'insert into conversation_participants (conversation_id, user_id, role) values ($1, $2, $3)';
const SEND =
  "insert into messages (conversation_id, sender_user_id, body) values ($1, $2, 'Synthetic message.') returning id";
const CHAT = conversations.childOneHomePractice;

async function startConversation(
  tx: SqlExecutor,
  kind: 'guardian_therapist' | 'guardian_support' | 'care_team',
  patientId: string | null,
  createdBy: string,
): Promise<string> {
  const result = await tx.query<{ id: string }>(
    'insert into conversations (kind, patient_id, created_by) values ($1, $2, $3) returning id',
    [kind, patientId, createdBy],
  );
  return result.rows[0]!.id;
}

const removeMessagingPermission = (tx: SqlExecutor) =>
  tx.query('update guardian_relationships set can_message = false where id = $1', [
    guardianLinks.childOneParentOne,
  ]);

describe('communication rules (database)', () => {
  let testDb: TestDatabase;

  beforeAll(async () => {
    testDb = await createTestDatabase({ seeds: ['reference', 'dev'] });
  });
  afterAll(() => testDb?.close());

  describe('conversation participants', () => {
    it('keep parents out of care-team discussions and therapists out of support conversations', () =>
      inRollback(testDb.db, async (tx) => {
        const careTeam = await startConversation(tx, 'care_team', patients.childOne, users.speechTherapist);
        await expectSqlState(tx, 'CH006', JOIN, [careTeam, users.parentOne, 'guardian']);
        await expectSqlState(tx, 'CH006', JOIN, [careTeam, users.frontDesk, 'support']);
        await tx.query(JOIN, [careTeam, users.speechTherapist, 'therapist']);

        const support = await startConversation(tx, 'guardian_support', patients.childOne, users.parentOne);
        await expectSqlState(tx, 'CH006', JOIN, [support, users.speechTherapist, 'therapist']);
        await tx.query(JOIN, [support, users.parentOne, 'guardian']);
        await tx.query(JOIN, [support, users.frontDesk, 'support']);
      }));

    it('admit only guardians allowed to message and therapists assigned to the patient', () =>
      inRollback(testDb.db, async (tx) => {
        const chat = await startConversation(tx, 'guardian_therapist', patients.childOne, users.parentOne);
        await expectSqlState(tx, 'CH006', JOIN, [chat, users.parentTwo, 'guardian']);
        await expectSqlState(tx, 'CH006', JOIN, [chat, users.traineeTherapist, 'therapist']);
        await expectSqlState(tx, 'CH003', JOIN, [chat, users.parentOne, 'therapist']);
        await expectSqlState(tx, 'CH003', JOIN, [chat, users.speechTherapist, 'support']);

        await removeMessagingPermission(tx);
        await expectSqlState(tx, 'CH006', JOIN, [chat, users.parentOne, 'guardian']);
      }));

    it('change only read state, mute or leaving, and are never removed', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query(
          'update conversation_participants set last_read_at = now(), muted = true where conversation_id = $1 and user_id = $2',
          [CHAT, users.parentOne],
        );
        await expectSqlState(
          tx,
          'CH002',
          "update conversation_participants set role = 'support' where conversation_id = $1 and user_id = $2",
          [CHAT, users.parentOne],
        );
        await expectSqlState(
          tx,
          'CH002',
          'delete from conversation_participants where conversation_id = $1',
          [CHAT],
        );
      }));
  });

  describe('messages', () => {
    it('are sent only by active participants of open conversations', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query(SEND, [CHAT, users.parentOne]);
        await expectSqlState(tx, 'CH006', SEND, [CHAT, users.parentTwo]);
        await expectSqlState(tx, 'CH006', SEND, [CHAT, users.clinicalDirector]);

        await tx.query(
          'update conversation_participants set left_at = now() where conversation_id = $1 and user_id = $2',
          [CHAT, users.speechTherapist],
        );
        await expectSqlState(tx, 'CH006', SEND, [CHAT, users.speechTherapist]);

        await tx.query("update conversations set status = 'closed', closed_at = now() where id = $1", [CHAT]);
        await expectSqlState(tx, 'CH006', SEND, [CHAT, users.parentOne]);
      }));

    it('stop as soon as the sender no longer qualifies, even after joining', () =>
      inRollback(testDb.db, async (tx) => {
        await removeMessagingPermission(tx);
        await expectSqlState(tx, 'CH006', SEND, [CHAT, users.parentOne]);

        await tx.query(SEND, [CHAT, users.speechTherapist]);
        await tx.query(
          `update therapist_assignments
              set status = 'ended', ends_on = clinic_today(), ended_by = $2, end_reason = 'Synthetic: case transferred.'
            where id = $1`,
          [assignments.childOneSpeech, users.clinicAdmin],
        );
        await expectSqlState(tx, 'CH006', SEND, [CHAT, users.speechTherapist]);
      }));

    it('are never edited or deleted, and can be hidden once by a moderator', () =>
      inRollback(testDb.db, async (tx) => {
        const sent = await tx.query<{ id: string }>(SEND, [CHAT, users.parentOne]);
        const id = sent.rows[0]!.id;
        await expectSqlState(tx, 'CH002', "update messages set body = 'edited' where id = $1", [id]);
        await expectSqlState(
          tx,
          'CH004',
          `insert into messages (conversation_id, sender_user_id, body, hidden_at, hidden_by, hidden_reason)
           values ($1, $2, 'Synthetic message.', now(), $3, 'Synthetic reason.')`,
          [CHAT, users.parentOne, users.clinicAdmin],
        );

        const hide = `update messages set hidden_at = now(), hidden_by = $2,
                        hidden_reason = 'Synthetic: personal phone number shared by mistake.' where id = $1`;
        await tx.query(hide, [id, users.clinicAdmin]);
        await expectSqlState(tx, 'CH002', hide, [id, users.clinicAdmin]);
        await expectSqlState(
          tx,
          'CH002',
          'update messages set hidden_at = null, hidden_by = null, hidden_reason = null where id = $1',
          [id],
        );
        const kept = await tx.query<{ body: string }>('select body from messages where id = $1', [id]);
        expect(kept.rows[0]!.body).toBe('Synthetic message.');

        await expectSqlState(tx, 'CH001', 'delete from messages where id = $1', [id]);
        await expectSqlState(tx, 'CH001', 'truncate messages cascade');
      }));
  });

  describe('escalations', () => {
    const RAISE = `
      insert into escalations (kind, patient_id, raised_by, summary, assigned_to)
      values ($1, $2, $3, 'Synthetic escalation summary.', $4)
      returning id`;

    it('are raised by staff and routed to a handler who may act on them', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH003', RAISE, ['clinical', patients.childOne, users.parentOne, null]);
        await expectSqlState(tx, 'CH005', RAISE, [
          'clinical',
          patients.childOne,
          users.speechTherapist,
          users.clinicAdmin,
        ]);
        await expectSqlState(tx, 'CH005', RAISE, [
          'safeguarding',
          patients.childOne,
          users.speechTherapist,
          users.speechTherapist,
        ]);
        await expectSqlState(tx, 'CH003', RAISE, [
          'administrative',
          null,
          users.speechTherapist,
          users.speechTherapist,
        ]);
        await tx.query(RAISE, ['administrative', null, users.speechTherapist, users.frontDesk]);
      }));

    it('move from open to acknowledged to resolved, never back', () =>
      inRollback(testDb.db, async (tx) => {
        const raised = await tx.query<{ id: string }>(RAISE, [
          'safeguarding',
          patients.childOne,
          users.speechTherapist,
          users.clinicalDirector,
        ]);
        const id = raised.rows[0]!.id;
        await expectSqlState(
          tx,
          '23514',
          "update escalations set status = 'resolved', resolved_at = now(), acknowledged_at = now() where id = $1",
          [id],
        );
        await tx.query(
          "update escalations set status = 'acknowledged', acknowledged_at = now() where id = $1",
          [id],
        );
        await expectSqlState(tx, 'CH004', "update escalations set status = 'open' where id = $1", [id]);
        await tx.query(
          `update escalations set status = 'resolved', resolved_at = now(),
                  resolution_note = 'Synthetic: followed up with the family.' where id = $1`,
          [id],
        );
        await expectSqlState(tx, 'CH004', "update escalations set status = 'acknowledged' where id = $1", [
          id,
        ]);
        await expectSqlState(tx, 'CH002', 'delete from escalations where id = $1', [id]);
      }));
  });

  describe('announcements', () => {
    const WRITE = `
      insert into announcements (audience, title, body, created_by)
      values ('parents', 'Synthetic notice', 'Synthetic announcement text.', $1)
      returning id`;

    it('are written by admin staff and follow draft → published → expired or withdrawn', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH003', WRITE, [users.speechTherapist]);
        await expectSqlState(
          tx,
          'CH004',
          `insert into announcements (audience, title, body, created_by, status, published_by, published_at)
           values ('parents', 'Synthetic notice', 'Synthetic text.', $1, 'published', $1, now())`,
          [users.clinicAdmin],
        );

        const id = (await tx.query<{ id: string }>(WRITE, [users.clinicAdmin])).rows[0]!.id;
        await expectSqlState(tx, '23514', "update announcements set status = 'published' where id = $1", [
          id,
        ]);
        await expectSqlState(
          tx,
          'CH003',
          "update announcements set status = 'published', published_by = $2, published_at = now() where id = $1",
          [id, users.speechTherapist],
        );
        await tx.query(
          "update announcements set status = 'published', published_by = $2, published_at = now() where id = $1",
          [id, users.clinicAdmin],
        );
        await expectSqlState(tx, 'CH004', "update announcements set status = 'draft' where id = $1", [id]);
        await tx.query("update announcements set status = 'withdrawn' where id = $1", [id]);
        await expectSqlState(tx, 'CH004', "update announcements set status = 'published' where id = $1", [
          id,
        ]);
      }));
  });

  describe('notifications', () => {
    const NOTIFY = `
      insert into notifications (user_id, category, event_type, title, body, push_title, push_body, link_path)
      values ($1, 'task', 'task.assigned', 'New home activity', 'Picture naming for Sample Child One.', $2, $3, $4)`;

    it('push only fixed, generic text, so a locked screen reveals nothing about therapy', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query(NOTIFY, [users.parentOne, 'CIMHANS Care', 'You have a reminder.', '/parent/tasks']);
        await expectSqlState(tx, '23514', NOTIFY, [
          users.parentOne,
          'Speech therapy',
          'You have a reminder.',
          null,
        ]);
        await expectSqlState(tx, '23514', NOTIFY, [
          users.parentOne,
          'CIMHANS Care',
          'Sample Child One has a new speech activity.',
          null,
        ]);
        await expectSqlState(tx, '23514', NOTIFY, [
          users.parentOne,
          'CIMHANS Care',
          'You have a reminder.',
          '/parent/tasks?child=Sample Child One',
        ]);

        const defaults = await tx.query<{ push_title: string; push_body: string }>(
          `insert into notifications (user_id, category, event_type, title, body)
           values ($1, 'message', 'message.received', 'New message', 'Synthetic preview.')
           returning push_title, push_body`,
          [users.parentOne],
        );
        expect(defaults.rows[0]).toEqual({ push_title: 'CIMHANS Care', push_body: 'You have a new update.' });
      }));

    it('cannot be switched off for account and security notices', () =>
      inRollback(testDb.db, async (tx) => {
        const prefer =
          'insert into notification_preferences (user_id, category, push_enabled, email_enabled) values ($1, $2, $3, $4)';
        await tx.query(prefer, [users.parentOne, 'announcement', false, false]);
        await expectSqlState(tx, '23514', prefer, [users.parentOne, 'security', false, true]);
        await expectSqlState(tx, '23514', prefer, [users.parentOne, 'account', true, false]);
        await tx.query(prefer, [users.parentOne, 'account', true, true]);
      }));

    it('register each device push token once', () =>
      inRollback(testDb.db, async (tx) => {
        const register =
          "insert into user_devices (user_id, platform, fcm_token) values ($1, 'android', 'synthetic-token-0123456789abcdef')";
        await tx.query(register, [users.parentOne]);
        await expectSqlState(tx, '23505', register, [users.parentTwo]);
      }));
  });
});
