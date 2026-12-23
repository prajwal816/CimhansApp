import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { consentDocuments } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

const REQUIRED = [consentDocuments.privacyNotice, consentDocuments.terms];

describe('Parent registration (POST /auth/register-parent) and the documents it accepts', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let sequence = 0;

  /** A new sign-in with a verified email and no account yet. */
  const newIdentity = (email?: string, verified = true) => {
    sequence += 1;
    return api.token(`sample-new-parent-${sequence}`, {
      email: email ?? `sample.new.parent.${sequence}@example.com`,
      emailVerified: verified,
    });
  };
  const registration = (overrides: Record<string, unknown> = {}) => ({
    fullName: 'Sample New Parent',
    phoneE164: '+15555550100',
    preferredLanguage: 'en',
    acceptedConsentDocumentIds: REQUIRED,
    ...overrides,
  });

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('shows the current documents to anyone, marked as placeholders', async () => {
    const response = await api.get('/consent-documents/current');
    expect(response.status).toBe(200);
    expect(response.body).toEqual({
      items: [
        {
          id: consentDocuments.privacyNotice,
          kind: 'privacy_notice',
          version: 1,
          language: 'en',
          title: 'Privacy notice (placeholder)',
          isPlaceholder: true,
          body: expect.stringContaining('NOT LEGAL TEXT') as unknown,
        },
        {
          id: consentDocuments.terms,
          kind: 'terms_of_use',
          version: 1,
          language: 'en',
          title: 'Terms of use (placeholder)',
          isPlaceholder: true,
          body: expect.stringContaining('NOT LEGAL TEXT') as unknown,
        },
      ],
    });
    // Falls back to English where nothing is published in the language.
    const telugu = await api.get('/consent-documents/current?language=te');
    expect(telugu.body).toEqual(response.body);
    expectProblem(await api.get('/consent-documents/current?language=fr'), 422, 'validation_failed');
  });

  it('creates an active parent account with its profile, role and consent records', async () => {
    const token = newIdentity('Sample.Mixed.Case@example.com');
    const response = await api.post(
      '/auth/register-parent',
      token,
      registration({ fullName: '  Sample Parent  ' }),
    );
    expect(response.status).toBe(201);
    const me = response.body as { id: string };
    expect(response.body).toEqual({
      id: expect.any(String) as unknown,
      accountType: 'parent',
      fullName: 'Sample Parent',
      email: 'Sample.Mixed.Case@example.com',
      emailVerified: true,
      phoneE164: '+15555550100',
      phoneVerified: false,
      preferredLanguage: 'en',
      roles: ['parent'],
      permissions: expect.arrayContaining(['children.register', 'privacy.submit_own']) as unknown,
      mfaRequired: false,
      mfaSatisfied: false,
      idleLockMinutes: null,
      pendingConsents: [],
    });

    const { rows: accounts } = await t.db.query(
      `select u.status, u.auth_subject, u.email_verified_at is not null as verified,
              (select count(*) from parent_profiles p where p.user_id = u.id) as profiles,
              (select granted_by from user_roles ur where ur.user_id = u.id) as granted_by
         from users u where u.id = $1`,
      [me.id],
    );
    expect(accounts).toEqual([
      {
        status: 'active',
        auth_subject: `sample-new-parent-${sequence}`,
        verified: true,
        profiles: 1,
        granted_by: null,
      },
    ]);
    const { rows: consents } = await t.db.query(
      'select consent_document_id from consent_records where user_id = $1 order by consent_document_id',
      [me.id],
    );
    expect(consents.map((row) => row.consent_document_id)).toEqual(REQUIRED);
    const { rows: audit } = await t.db.query(
      'select action, actor_user_id, actor_account_type, details from audit_logs where actor_user_id = $1 order by id',
      [me.id],
    );
    expect(audit).toEqual([
      expect.objectContaining({ action: 'consent.grant', actor_account_type: 'parent' }),
      expect.objectContaining({ action: 'consent.grant', actor_account_type: 'parent' }),
      {
        action: 'user.register',
        actor_user_id: me.id,
        actor_account_type: 'parent',
        details: { accountType: 'parent' },
      },
    ]);

    // The account exists now: the same sign-in can use the app, and cannot register again.
    expect((await api.get('/me', token)).status).toBe(200);
    expectProblem(await api.post('/auth/register-parent', token, registration()), 409, 'already_registered');
  });

  it('requires a verified email address', async () => {
    expectProblem(
      await api.post('/auth/register-parent', newIdentity(undefined, false), registration()),
      403,
      'email_not_verified',
    );
    const noEmail = api.token('sample-phone-only', { email: null, emailVerified: false });
    expectProblem(
      await api.post('/auth/register-parent', noEmail, registration()),
      403,
      'email_not_verified',
    );
  });

  it('refuses an email address that another account uses, in any letter case', async () => {
    for (const email of [
      'parent.one@example.com',
      'PARENT.ONE@example.com',
      'speech.therapist@example.com',
    ]) {
      expectProblem(
        await api.post('/auth/register-parent', newIdentity(email), registration()),
        409,
        'email_in_use',
      );
    }
  });

  it('requires accepting exactly the current documents', async () => {
    for (const accepted of [
      [consentDocuments.terms],
      [...REQUIRED, consentDocuments.treatment],
      [consentDocuments.terms, consentDocuments.treatment],
    ]) {
      expectProblem(
        await api.post(
          '/auth/register-parent',
          newIdentity(),
          registration({ acceptedConsentDocumentIds: accepted }),
        ),
        409,
        'consents_outdated',
      );
    }
    const { rows } = await t.db.query(
      "select count(*) as count from users where auth_subject like 'sample-new-parent-%'",
    );
    expect(rows).toEqual([{ count: 1 }]);
  });

  it('validates the details and refuses fields a parent may not choose', async () => {
    for (const body of [
      registration({ fullName: undefined }),
      registration({ fullName: ' ' }),
      registration({ phoneE164: undefined }),
      registration({ phoneE164: '5555550100' }),
      registration({ phoneE164: '+1 555 555 0100' }),
      registration({ preferredLanguage: 'fr' }),
      registration({ acceptedConsentDocumentIds: [] }),
      registration({ accountType: 'admin' }),
      registration({ roles: ['super_admin'] }),
      registration({ email: 'sample.other@example.com' }),
    ]) {
      expectProblem(await api.post('/auth/register-parent', newIdentity(), body), 422, 'validation_failed');
    }
  });

  it('needs a valid sign-in', async () => {
    expectProblem(
      await api.post('/auth/register-parent', undefined, registration()),
      401,
      'authentication_required',
    );
    expectProblem(
      await api.post('/auth/register-parent', api.token(subjects.speechTherapist), registration()),
      409,
      'already_registered',
    );
  });

  // Last: retiring a document cannot be undone in this database.
  it('is unavailable while a required document is not published', async () => {
    await t.db.query("update consent_documents set status = 'retired', retired_at = now() where id = $1", [
      consentDocuments.terms,
    ]);
    expectProblem(
      await api.post(
        '/auth/register-parent',
        newIdentity(),
        registration({ acceptedConsentDocumentIds: [consentDocuments.privacyNotice] }),
      ),
      503,
      'registration_unavailable',
    );
  });
});
