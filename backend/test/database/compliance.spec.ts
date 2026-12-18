import { consentDocuments, patients, users } from '../helpers/fixtures';
import { createTestDatabase, expectSqlState, inRollback, type TestDatabase } from '../helpers/test-database';

const PUBLISH =
  "update consent_documents set status = 'published', published_by = $2, published_at = now() where id = $1";
const CONSENT = `
  insert into consent_records (user_id, patient_id, consent_document_id, decision, method, recorded_by)
  values ($1, $2, $3, $4, $5, $6)`;

describe('compliance rules (database)', () => {
  let testDb: TestDatabase;

  beforeAll(async () => {
    testDb = await createTestDatabase({ seeds: ['reference', 'dev'] });
  });
  afterAll(() => testDb?.close());

  describe('consent documents', () => {
    it('never change once published; a new version replaces them', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(
          tx,
          'CH002',
          "update consent_documents set body = 'Changed text.' where id = $1",
          [consentDocuments.privacyNotice],
        );
        await expectSqlState(
          tx,
          'CH002',
          'update consent_documents set is_placeholder = false where id = $1',
          [consentDocuments.privacyNotice],
        );
        await expectSqlState(tx, 'CH002', 'delete from consent_documents where id = $1', [
          consentDocuments.privacyNotice,
        ]);
        await expectSqlState(
          tx,
          'CH004',
          `insert into consent_documents (kind, version, title, body, status, published_at)
           values ('privacy_notice', 2, 'Privacy notice v2 (placeholder)', 'NOT LEGAL TEXT.', 'published', now())`,
        );

        const next = await tx.query<{ id: string }>(
          `insert into consent_documents (kind, version, title, body)
           values ('privacy_notice', 2, 'Privacy notice v2 (placeholder)', 'NOT LEGAL TEXT. Synthetic v2.') returning id`,
        );
        const v2 = next.rows[0]!.id;
        await expectSqlState(tx, 'CH003', PUBLISH, [v2, users.speechTherapist]);
        // One published version per kind and language: retire v1 first.
        await expectSqlState(tx, '23505', PUBLISH, [v2, users.superAdmin]);
        await tx.query("update consent_documents set status = 'retired', retired_at = now() where id = $1", [
          consentDocuments.privacyNotice,
        ]);
        await tx.query(PUBLISH, [v2, users.superAdmin]);
        await expectSqlState(
          tx,
          'CH004',
          "update consent_documents set status = 'published', retired_at = null where id = $1",
          [consentDocuments.privacyNotice],
        );
      }));
  });

  describe('consent records', () => {
    it('are granted only to published documents, by the patient\u2019s own guardians', () =>
      inRollback(testDb.db, async (tx) => {
        const draft = await tx.query<{ id: string }>(
          `insert into consent_documents (kind, version, title, body)
           values ('media_consent', 1, 'Media consent (placeholder)', 'NOT LEGAL TEXT.') returning id`,
        );
        await expectSqlState(tx, 'CH004', CONSENT, [
          users.parentOne,
          null,
          draft.rows[0]!.id,
          'granted',
          'in_app',
          null,
        ]);

        await expectSqlState(tx, 'CH006', CONSENT, [
          users.parentTwo,
          patients.childOne,
          consentDocuments.treatment,
          'granted',
          'in_app',
          null,
        ]);
        // A guardian whose link is still pending may consent (intake happens before verification).
        await tx.query(CONSENT, [
          users.parentTwo,
          patients.childTwo,
          consentDocuments.treatment,
          'granted',
          'in_app',
          null,
        ]);
        await tx.query(CONSENT, [
          users.parentOne,
          patients.childOne,
          consentDocuments.treatment,
          'withdrawn',
          'in_app',
          null,
        ]);
      }));

    it('record paper consent only through admin staff', () =>
      inRollback(testDb.db, async (tx) => {
        const args = [
          users.parentOne,
          patients.childOne,
          consentDocuments.treatment,
          'granted',
          'paper_recorded_by_staff',
        ];
        await expectSqlState(tx, '23514', CONSENT, [...args, null]);
        await expectSqlState(tx, 'CH003', CONSENT, [...args, users.speechTherapist]);
        await tx.query(CONSENT, [...args, users.frontDesk]);
      }));

    it('are append-only: a change of mind is a new row', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH001', "update consent_records set decision = 'withdrawn'");
        await expectSqlState(tx, 'CH001', 'delete from consent_records');
        await expectSqlState(tx, 'CH001', 'truncate consent_records');
      }));
  });

  describe('privacy requests', () => {
    const SUBMIT = `
      insert into privacy_requests (user_id, patient_id, kind, details, due_at)
      values ($1, $2, 'access', 'Synthetic request for a copy of records.', now() + interval '30 days')
      returning id`;

    it('follow submitted → in review → completed, rejected or withdrawn', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(
          tx,
          'CH004',
          `insert into privacy_requests (user_id, kind, status, due_at)
           values ($1, 'grievance', 'in_review', now() + interval '30 days')`,
          [users.parentOne],
        );
        await expectSqlState(
          tx,
          '23514',
          "insert into privacy_requests (user_id, kind, due_at) values ($1, 'grievance', now() - interval '1 day')",
          [users.parentOne],
        );

        const id = (await tx.query<{ id: string }>(SUBMIT, [users.parentOne, patients.childOne])).rows[0]!.id;
        const complete = `
          update privacy_requests set status = 'completed', closed_at = now(), handled_by = $2,
                 resolution_note = 'Synthetic: records shared in the app.' where id = $1`;
        await expectSqlState(tx, 'CH004', complete, [id, users.clinicAdmin]);
        await tx.query("update privacy_requests set status = 'in_review' where id = $1", [id]);
        await expectSqlState(
          tx,
          '23514',
          "update privacy_requests set status = 'completed', closed_at = now(), handled_by = $2 where id = $1",
          [id, users.clinicAdmin],
        );
        await expectSqlState(tx, 'CH003', complete, [id, users.speechTherapist]);
        await tx.query(complete, [id, users.clinicAdmin]);
        await expectSqlState(
          tx,
          'CH004',
          "update privacy_requests set status = 'in_review', closed_at = null where id = $1",
          [id],
        );
        await expectSqlState(tx, 'CH002', 'delete from privacy_requests where id = $1', [id]);
      }));
  });

  describe('legal holds', () => {
    const PLACE = `
      insert into legal_holds (patient_id, reason, placed_by)
      values ($1, 'Synthetic: records requested by a court.', $2)
      returning id`;

    it('are placed by admin staff and released once, never removed', () =>
      inRollback(testDb.db, async (tx) => {
        await expectSqlState(tx, 'CH003', PLACE, [patients.childOne, users.speechTherapist]);
        const id = (await tx.query<{ id: string }>(PLACE, [patients.childOne, users.superAdmin])).rows[0]!.id;
        await expectSqlState(
          tx,
          'CH002',
          "update legal_holds set reason = 'Synthetic: rewritten reason.' where id = $1",
          [id],
        );

        const release = 'update legal_holds set released_by = $2, released_at = now() where id = $1';
        await tx.query(release, [id, users.superAdmin]);
        await expectSqlState(tx, 'CH002', release, [id, users.superAdmin]);
        await expectSqlState(
          tx,
          'CH002',
          'update legal_holds set released_by = null, released_at = null where id = $1',
          [id],
        );
        await expectSqlState(tx, 'CH002', 'delete from legal_holds where id = $1', [id]);
      }));
  });

  describe('audit log', () => {
    const RECORD = `
      insert into audit_logs (actor_user_id, actor_account_type, action, outcome, entity_type, entity_id, patient_id,
                              request_id, ip_address, details)
      values ($1, 'parent', $2, 'denied', 'patient', gen_random_uuid(), gen_random_uuid(), 'synthetic-request-0001',
              '203.0.113.7', $3::jsonb)`;

    it('keeps entries about records that do not exist, with structured details', () =>
      inRollback(testDb.db, async (tx) => {
        // Denied requests may name ids that do not exist: no foreign keys on entity_id / patient_id.
        await tx.query(RECORD, [users.parentTwo, 'patient.read', '{"reason": "no_relationship"}']);
        await expectSqlState(tx, '23514', RECORD, [users.parentTwo, 'Patient Read', '{}']);
        await expectSqlState(tx, '23514', RECORD, [
          users.parentTwo,
          'patient.read',
          '["not", "an", "object"]',
        ]);
      }));

    it('is append-only: no update, delete or truncate', () =>
      inRollback(testDb.db, async (tx) => {
        await tx.query(RECORD, [users.parentOne, 'patient.read', '{}']);
        await expectSqlState(tx, 'CH001', "update audit_logs set outcome = 'success'");
        await expectSqlState(tx, 'CH001', 'delete from audit_logs');
        await expectSqlState(tx, 'CH001', 'truncate audit_logs');
      }));
  });

  describe('idempotency keys', () => {
    const STORE = `
      insert into idempotency_keys (user_id, key, request_method, request_path, request_hash)
      values ($1, $2, 'POST', '/api/v1/appointments', $3::bytea)`;
    const SHA256 = "sha256('synthetic request body'::bytea)";

    it('accept only well-formed keys and SHA-256 request hashes, once per user', () =>
      inRollback(testDb.db, async (tx) => {
        const hash = (await tx.query<{ hash: Uint8Array }>(`select ${SHA256} as hash`)).rows[0]!.hash;
        await tx.query(STORE, [users.parentOne, 'synthetic-key-000000000001', hash]);
        await expectSqlState(tx, '23505', STORE, [users.parentOne, 'synthetic-key-000000000001', hash]);
        await tx.query(STORE, [users.parentTwo, 'synthetic-key-000000000001', hash]);

        await expectSqlState(tx, '23514', STORE, [users.parentOne, 'short', hash]);
        await expectSqlState(tx, '23514', STORE, [users.parentOne, 'synthetic key with spaces', hash]);
        await expectSqlState(tx, '23514', STORE, [
          users.parentOne,
          'synthetic-key-000000000002',
          hash.subarray(0, 16),
        ]);
        await expectSqlState(
          tx,
          '23514',
          "update idempotency_keys set status = 'completed' where user_id = $1 and key = 'synthetic-key-000000000001'",
          [users.parentOne],
        );
      }));
  });
});
