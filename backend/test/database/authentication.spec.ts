import { type SqlExecutor } from '../../src/core/database/database';
import { ACCOUNT_CONSENT_KINDS } from '../../src/modules/consents/consents.service';
import { consentDocuments, users } from '../helpers/fixtures';
import { createTestDatabase, inRollback, type TestDatabase } from '../helpers/test-database';

/** Migration 0010: which consent documents an account must accept before using the app. */
describe('Required consent documents (consent gate)', () => {
  let t: TestDatabase;

  const pendingKinds = async (tx: SqlExecutor, userId: string) =>
    (
      await tx.query<{ kind: string }>('select kind from pending_consent_documents($1) order by kind', [
        userId,
      ])
    ).rows.map((row) => row.kind);
  const requiredIds = async (tx: SqlExecutor, language: string) =>
    (
      await tx.query<{ id: string; language: string }>(
        'select id, language from current_required_consent_documents($1) order by kind',
        [language],
      )
    ).rows;
  /** Publishes a new version of a document, retiring the current one (an admin's action). */
  const publishNewVersion = async (tx: SqlExecutor, kind: string, version: number, language = 'en') => {
    await tx.query(
      `update consent_documents set status = 'retired', retired_at = now()
        where kind = $1 and language = $2 and status = 'published'`,
      [kind, language],
    );
    const { rows } = await tx.query<{ id: string }>(
      `insert into consent_documents (kind, version, language, title, body)
       values ($1, $2, $3, 'Sample title (placeholder)', 'NOT LEGAL TEXT. Sample body.') returning id`,
      [kind, version, language],
    );
    const id = rows[0]!.id;
    await tx.query(
      `update consent_documents set status = 'published', published_by = $2, published_at = now() where id = $1`,
      [id, users.superAdmin],
    );
    return id;
  };
  const record = (tx: SqlExecutor, userId: string, documentId: string, decision: 'granted' | 'withdrawn') =>
    tx.query(
      `insert into consent_records (user_id, consent_document_id, decision, method, created_at)
       values ($1, $2, $3, 'in_app', clock_timestamp())`,
      [userId, documentId, decision],
    );

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
  });
  afterAll(() => t?.close());

  it('requires the published terms of use and privacy notice, never per-child consents', async () => {
    await inRollback(t.db, async (tx) => {
      expect(await requiredIds(tx, 'en')).toEqual([
        { id: consentDocuments.privacyNotice, language: 'en' },
        { id: consentDocuments.terms, language: 'en' },
      ]);
    });
  });

  it('lists the kinds the API requires before it creates an account (ACCOUNT_CONSENT_KINDS)', async () => {
    await inRollback(t.db, async (tx) => {
      // Publish every kind, so the function shows all the kinds it requires.
      for (const kind of ['telehealth_consent', 'media_consent', 'data_sharing_consent']) {
        await publishNewVersion(tx, kind, 1);
      }
      const { rows } = await tx.query<{ kind: string }>(
        "select kind from current_required_consent_documents('en') order by kind",
      );
      expect(rows.map((row) => row.kind)).toEqual([...ACCOUNT_CONSENT_KINDS].sort());
    });
  });

  it('is satisfied once both current versions are accepted, and pending otherwise', async () => {
    await inRollback(t.db, async (tx) => {
      expect(await pendingKinds(tx, users.parentOne)).toEqual([]);
      expect(await pendingKinds(tx, users.clinicAdmin)).toEqual([]);
      expect(await pendingKinds(tx, users.parentTwo)).toEqual(['privacy_notice', 'terms_of_use']);

      await record(tx, users.parentTwo, consentDocuments.privacyNotice, 'granted');
      expect(await pendingKinds(tx, users.parentTwo)).toEqual(['terms_of_use']);
    });
  });

  it('asks again when a new version is published', async () => {
    await inRollback(t.db, async (tx) => {
      const terms2 = await publishNewVersion(tx, 'terms_of_use', 2);
      expect(await pendingKinds(tx, users.parentOne)).toEqual(['terms_of_use']);
      await record(tx, users.parentOne, terms2, 'granted');
      expect(await pendingKinds(tx, users.parentOne)).toEqual([]);
    });
  });

  it('asks again after the user withdraws their consent', async () => {
    await inRollback(t.db, async (tx) => {
      await record(tx, users.parentOne, consentDocuments.privacyNotice, 'withdrawn');
      expect(await pendingKinds(tx, users.parentOne)).toEqual(['privacy_notice']);
      await record(tx, users.parentOne, consentDocuments.privacyNotice, 'granted');
      expect(await pendingKinds(tx, users.parentOne)).toEqual([]);
    });
  });

  it("uses the document in the user's language when one is published, else English", async () => {
    await inRollback(t.db, async (tx) => {
      await tx.query("update users set preferred_language = 'te' where id = $1", [users.parentOne]);
      expect(await pendingKinds(tx, users.parentOne)).toEqual([]);

      const teluguTerms = await publishNewVersion(tx, 'terms_of_use', 1, 'te');
      expect((await requiredIds(tx, 'te')).map((row) => row.language)).toEqual(['en', 'te']);
      expect(await pendingKinds(tx, users.parentOne)).toEqual(['terms_of_use']);
      await record(tx, users.parentOne, teluguTerms, 'granted');
      expect(await pendingKinds(tx, users.parentOne)).toEqual([]);
    });
  });

  it('requires nothing while the clinic has published no documents (D9)', async () => {
    await inRollback(t.db, async (tx) => {
      await tx.query(
        "update consent_documents set status = 'retired', retired_at = now() where status = 'published'",
      );
      expect(await requiredIds(tx, 'en')).toEqual([]);
      expect(await pendingKinds(tx, users.parentTwo)).toEqual([]);
    });
  });
});
