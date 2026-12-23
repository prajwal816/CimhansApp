import { ago, Api, expectProblem, MINUTE } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { consentDocuments, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface AuditRow {
  actor_account_type: string | null;
  outcome: string;
  entity_type: string | null;
  entity_id: string | null;
  request_id: string | null;
  details: Record<string, unknown>;
}

describe('/me: own account, consents, sign-out everywhere', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;

  const auditOf = async (action: string, userId: string) =>
    (
      await t.db.query<AuditRow>(
        `select actor_account_type, outcome, entity_type, entity_id, request_id, details
           from audit_logs where action = $1 and actor_user_id = $2 order by id`,
        [action, userId],
      )
    ).rows;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('answers the signed-in parent’s own account, which decides the app’s shell', async () => {
    const response = await api.get('/me', api.token(subjects.parentOne));
    expect(response.status).toBe(200);
    expect(response.body).toEqual({
      id: users.parentOne,
      accountType: 'parent',
      fullName: 'Sample Parent One',
      email: 'parent.one@example.com',
      emailVerified: true,
      phoneE164: null,
      phoneVerified: false,
      preferredLanguage: 'en',
      roles: ['parent'],
      permissions: expect.arrayContaining(['profile.manage_own', 'children.view_own']) as unknown,
      mfaRequired: false,
      mfaSatisfied: false,
      idleLockMinutes: null,
      pendingConsents: [],
    });
    expect((response.body as { permissions: string[] }).permissions).not.toContain('patients.view_assigned');
  });

  it('shows staff whether this sign-in used the second factor they need', async () => {
    const before = await api.get('/me', api.token(subjects.speechTherapist, { secondFactor: null }));
    expect(before.status).toBe(200);
    expect(before.body).toMatchObject({
      accountType: 'therapist',
      roles: ['therapist'],
      mfaRequired: true,
      mfaSatisfied: false,
    });
    const after = await api.get('/me', api.token(subjects.speechTherapist));
    expect(after.body).toMatchObject({ mfaRequired: true, mfaSatisfied: true });
  });

  it('gives staff the idle time after which the web app ends their session (AUTH-11)', async () => {
    for (const subject of [subjects.speechTherapist, subjects.frontDesk, subjects.superAdmin]) {
      // security.staff_idle_lock_minutes: 30, a development value until CIMHANS sets one.
      expect((await api.get('/me', api.token(subject))).body).toMatchObject({ idleLockMinutes: 30 });
    }
    expect((await api.get('/me', api.token(subjects.parentThree))).body).toMatchObject({
      idleLockMinutes: null,
    });

    // A value outside 5–240 minutes is a configuration error, not a lock that never or always fires.
    for (const minutes of ['4', '241', '"30"']) {
      await t.db.query(
        "update system_settings set value = $1::jsonb where key = 'security.staff_idle_lock_minutes'",
        [minutes],
      );
      expectProblem(await api.get('/me', api.token(subjects.speechTherapist)), 500, 'internal_error');
    }
    await t.db.exec("update system_settings set value = '30' where key = 'security.staff_idle_lock_minutes'");
    expect((await api.get('/me', api.token(subjects.speechTherapist))).body).toMatchObject({
      idleLockMinutes: 30,
    });
  });

  it('lists the documents a user still has to accept', async () => {
    const response = await api.get('/me', api.token(subjects.parentTwo));
    expect(response.status).toBe(200);
    expect(response.body).toHaveProperty('pendingConsents', [
      {
        id: consentDocuments.privacyNotice,
        kind: 'privacy_notice',
        version: 1,
        language: 'en',
        title: 'Privacy notice (placeholder)',
        isPlaceholder: true,
      },
      {
        id: consentDocuments.terms,
        kind: 'terms_of_use',
        version: 1,
        language: 'en',
        title: 'Terms of use (placeholder)',
        isPlaceholder: true,
      },
    ]);
  });

  it('changes name and language, audited without the values', async () => {
    const token = api.token(subjects.parentOne);
    const response = await api.patch('/me', token, {
      fullName: '  Sample Parent Renamed  ',
      preferredLanguage: 'te',
    });
    expect(response.status).toBe(200);
    // No Telugu documents are published, so the English ones (already accepted) still apply.
    expect(response.body).toMatchObject({
      fullName: 'Sample Parent Renamed',
      preferredLanguage: 'te',
      pendingConsents: [],
    });
    expect(await auditOf('user.update', users.parentOne)).toEqual([
      {
        actor_account_type: 'parent',
        outcome: 'success',
        entity_type: 'user',
        entity_id: users.parentOne,
        request_id: expect.any(String) as unknown,
        details: { fields: 'full_name,preferred_language' },
      },
    ]);
    const restored = await api.patch('/me', token, {
      fullName: 'Sample Parent One',
      preferredLanguage: 'en',
    });
    expect(restored.status).toBe(200);
  });

  it('refuses empty, invalid and unknown profile fields', async () => {
    const token = api.token(subjects.parentOne);
    for (const body of [
      {},
      { fullName: '   ' },
      { fullName: 'x'.repeat(121) },
      { preferredLanguage: 'fr' },
      // Account type, roles, email and status cannot be changed here (or anywhere: no role switching).
      { accountType: 'admin' },
      { roles: ['super_admin'] },
      { email: 'sample.other@example.com' },
      { status: 'active' },
    ]) {
      expectProblem(await api.patch('/me', token, body), 422, 'validation_failed');
    }
    expect((await api.get('/me', token)).body).toMatchObject({ accountType: 'parent', roles: ['parent'] });
  });

  it('refuses documents that are not the current required ones', async () => {
    const token = api.token(subjects.parentOne);
    for (const ids of [[consentDocuments.treatment], ['00000000-0000-4000-8000-000000000000']]) {
      expectProblem(
        await api.post('/me/consents', token, { consentDocumentIds: ids }),
        409,
        'consents_outdated',
      );
    }
    for (const body of [
      {},
      { consentDocumentIds: [] },
      { consentDocumentIds: ['not-a-uuid'] },
      { consentDocumentIds: [consentDocuments.terms, consentDocuments.terms] },
    ]) {
      expectProblem(await api.post('/me/consents', token, body), 422, 'validation_failed');
    }
  });

  it('records acceptance of the current documents, which opens the consent gate', async () => {
    const token = api.token(subjects.parentTwo);
    expectProblem(await api.get('/admin/roles', token), 403, 'consent_required');

    const response = await api.post('/me/consents', token, {
      consentDocumentIds: [consentDocuments.privacyNotice, consentDocuments.terms],
    });
    expect(response.status).toBe(200);
    expect(response.body).toHaveProperty('pendingConsents', []);
    const { rows } = await t.db.query(
      `select consent_document_id, decision, method from consent_records
        where user_id = $1 and patient_id is null order by consent_document_id`,
      [users.parentTwo],
    );
    expect(rows).toEqual([
      { consent_document_id: consentDocuments.privacyNotice, decision: 'granted', method: 'in_app' },
      { consent_document_id: consentDocuments.terms, decision: 'granted', method: 'in_app' },
    ]);
    const grants = await auditOf('consent.grant', users.parentTwo);
    expect(grants.map((entry) => entry.details)).toEqual([
      { kind: 'privacy_notice', version: 1 },
      { kind: 'terms_of_use', version: 1 },
    ]);

    // The gate is open: a parent now meets the permission check of an admin route instead.
    expectProblem(await api.get('/admin/roles', token), 403, 'forbidden');
    // Accepting again records nothing new.
    expect(
      (await api.post('/me/consents', token, { consentDocumentIds: [consentDocuments.terms] })).status,
    ).toBe(200);
    expect(await auditOf('consent.grant', users.parentTwo)).toHaveLength(2);
  });

  it('signs out of every device: earlier sign-ins are refused from the next request on', async () => {
    const earlier = api.token(subjects.frontDesk, { authTime: ago(MINUTE) });
    expect((await api.get('/me', earlier)).status).toBe(200);
    try {
      const response = await api.post('/me/sign-out-everywhere', earlier);
      expect(response.status).toBe(204);
      expect(response.text).toBe('');
      expectProblem(await api.get('/me', earlier), 401, 'authentication_required');
      expect(testApp.identities.revokedSubjects).toContain(subjects.frontDesk);
      // Signing in again works.
      expect((await api.get('/me', api.token(subjects.frontDesk))).status).toBe(200);
      expect(await auditOf('user.sign_out_everywhere', users.frontDesk)).toEqual([
        expect.objectContaining({ outcome: 'success', entity_type: 'user', entity_id: users.frontDesk }),
      ]);
    } finally {
      await t.db.query('update users set tokens_valid_after = null where id = $1', [users.frontDesk]);
    }
  });

  it('signs out everywhere before a second factor exists, and when the provider is unreachable', async () => {
    const original = testApp.identities.revokeSessions.bind(testApp.identities);
    testApp.identities.revokeSessions = () => Promise.reject(new Error('provider unavailable'));
    const token = api.token(subjects.traineeTherapist, { secondFactor: null, authTime: ago(MINUTE) });
    try {
      expect((await api.post('/me/sign-out-everywhere', token)).status).toBe(204);
      // The database check alone refuses the earlier sign-in.
      expectProblem(await api.get('/me', token), 401, 'authentication_required');
    } finally {
      testApp.identities.revokeSessions = original;
      await t.db.query('update users set tokens_valid_after = null where id = $1', [users.traineeTherapist]);
    }
  });
});
