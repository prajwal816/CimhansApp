import { randomBytes } from 'node:crypto';
import { type IdentityProvider } from '../../src/core/auth/identity';
import { bootstrapFirstAccounts } from '../../src/modules/accounts/bootstrap';
import { Api, expectProblem } from '../helpers/api';
import { AuthEmulator, type EmulatorSession } from '../helpers/auth-emulator';
import { subjects } from '../helpers/fake-identity-provider';
import { consentDocuments } from '../helpers/fixtures';
import { createEmulatorTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

/**
 * The access pipeline with the real FirebaseIdentityProvider and real ID tokens from the Firebase
 * Auth emulator. Runs when FIREBASE_AUTH_EMULATOR_HOST is set, e.g. in
 * infrastructure/local/firebase-emulator: npm run test:backend. Every endpoint's cases are
 * covered with the fake provider in test/e2e; this suite runs each kind of case through Firebase.
 */
describe.skipIf(!process.env.FIREBASE_AUTH_EMULATOR_HOST)('Firebase Auth emulator: real ID tokens', () => {
  // Emulator accounts only; a new random password every run.
  const password = randomBytes(18).toString('base64url');
  const parentEmail = 'sample.emulator.parent@example.com';
  const now = () => Math.floor(Date.now() / 1000);
  const nextSecond = () => new Promise((resolve) => setTimeout(resolve, 1100));

  let t: TestDatabase;
  let testApp: TestApp<IdentityProvider>;
  let api: Api;
  let emulator: AuthEmulator;
  let parent: EmulatorSession;

  beforeAll(async () => {
    emulator = new AuthEmulator();
    await emulator.reset();
    // Sign-ins for synthetic accounts of the dev seed (same uids and addresses).
    await emulator.admin.createUser({
      uid: subjects.superAdmin,
      email: 'super.admin@example.com',
      emailVerified: true,
      password,
    });
    await emulator.admin.createUser({
      uid: subjects.parentTwo,
      email: 'parent.two@example.com',
      emailVerified: true,
      password,
    });
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createEmulatorTestApp(t.db);
    api = new Api(testApp);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
    await emulator?.reset();
    await emulator?.close();
  });

  it('accepts the emulator’s ID tokens, and refuses foreign, expired and impossible ones', async () => {
    const session = await emulator.signUp('sample.emulator.new@example.com', password);
    expect(AuthEmulator.claims(session.idToken)).toMatchObject({
      aud: 'demo-cimhans-care',
      sub: session.uid,
    });
    // Verified by firebase-admin; no account yet.
    expectProblem(await api.get('/me', session.idToken), 403, 'registration_required');
    // The control for the refusals below: an unsigned token is accepted only with the emulator.
    expectProblem(
      await api.get('/me', AuthEmulator.unsignedToken({ sub: session.uid })),
      403,
      'registration_required',
    );

    const refused = {
      'no token': undefined,
      'not a token': 'not-a-token',
      'another project': AuthEmulator.unsignedToken({
        sub: session.uid,
        aud: 'demo-other-clinic',
        iss: 'https://securetoken.google.com/demo-other-clinic',
      }),
      expired: AuthEmulator.unsignedToken({
        sub: session.uid,
        auth_time: now() - 7200,
        iat: now() - 7200,
        exp: now() - 3600,
      }),
      'signed in after it was issued': AuthEmulator.unsignedToken({
        sub: session.uid,
        auth_time: now() + 120,
      }),
    };
    for (const [why, token] of Object.entries(refused)) {
      const response = await api.get('/me', token);
      expect({ why, status: response.status }).toEqual({ why, status: 401 });
      expectProblem(response, 401, 'authentication_required');
    }
  });

  it('registers a parent only with a verified email address, and serves them as a parent', async () => {
    const body = {
      fullName: 'Sample Emulator Parent',
      phoneE164: '+15555550199',
      preferredLanguage: 'en',
      acceptedConsentDocumentIds: [consentDocuments.privacyNotice, consentDocuments.terms],
    };
    const unverified = await emulator.signUp(parentEmail, password);
    expectProblem(
      await api.post('/auth/register-parent', unverified.idToken, body),
      403,
      'email_not_verified',
    );

    parent = await emulator.verifyEmail(unverified);
    expect(AuthEmulator.claims(parent.idToken)).toMatchObject({ email_verified: true });
    const created = await api.post('/auth/register-parent', parent.idToken, body);
    expect(created.status).toBe(201);
    expect(created.body).toMatchObject({ accountType: 'parent', email: parentEmail, emailVerified: true });

    expect((await api.get('/me', parent.idToken)).body).toMatchObject({
      accountType: 'parent',
      roles: ['parent'],
      pendingConsents: [],
    });
    expectProblem(await api.post('/auth/register-parent', parent.idToken, body), 409, 'already_registered');
    // Wrong account type: a parent never reaches admin routes.
    expectProblem(await api.get('/admin/roles', parent.idToken), 403, 'forbidden');
  });

  it('holds an account with documents to accept at the consent gate', async () => {
    const session = await emulator.signIn('parent.two@example.com', password);
    expectProblem(await api.get('/admin/roles', session.idToken), 403, 'consent_required');
    expect((await api.get('/me', session.idToken)).status).toBe(200);
  });

  it('lets staff without a second factor reach only their own account, until they enrol one', async () => {
    const withoutSecondFactor = await emulator.signIn('super.admin@example.com', password);
    expect((await api.get('/me', withoutSecondFactor.idToken)).body).toMatchObject({
      accountType: 'admin',
      mfaRequired: true,
      mfaSatisfied: false,
    });
    expectProblem(await api.get('/admin/invitations', withoutSecondFactor.idToken), 403, 'mfa_required');

    // Synthetic number from the 555-01xx range reserved for fiction.
    const enrolled = await emulator.enrolPhone(withoutSecondFactor, '+15555550123');
    expect(AuthEmulator.claims(enrolled.idToken)).toMatchObject({
      firebase: { sign_in_second_factor: 'phone' },
    });
    expect((await api.get('/admin/invitations', enrolled.idToken)).status).toBe(200);

    // Next time, the password alone is not enough.
    await expect(emulator.signIn('super.admin@example.com', password)).rejects.toThrow(/second factor/);
    const signedIn = await emulator.signInWithPhone('super.admin@example.com', password);
    expect((await api.get('/me', signedIn.idToken)).body).toMatchObject({ mfaSatisfied: true });
    // A fresh sign-in passes the step-up check of an SU route (the guard runs before validation).
    expectProblem(await api.post('/admin/invitations', signedIn.idToken, {}), 422, 'validation_failed');
  });

  it('asks for a fresh sign-in on step-up routes when the last one is over five minutes old', async () => {
    const session = await emulator.signInWithPhone('super.admin@example.com', password);
    // Six minutes later for the API process (the emulator cannot backdate a sign-in); the token
    // itself stays valid for another 54 minutes.
    vi.useFakeTimers({ toFake: ['Date'] });
    try {
      vi.setSystemTime(Date.now() + 6 * 60_000);
      expect((await api.get('/admin/invitations', session.idToken)).status).toBe(200);
      expectProblem(
        await api.post('/admin/invitations', session.idToken, {}),
        401,
        'reauthentication_required',
      );
    } finally {
      vi.useRealTimers();
    }
  });

  it('accepts a staff invitation only from a sign-in with the invited, verified email address', async () => {
    const employeeProfileId = '00000000-0002-4000-8000-0000000000e1';
    await t.db.query(
      `insert into employee_profiles (id, branch_id, full_name, designation, directory_category, is_clinical)
       select $1, b.id, 'Sample Emulator Therapist', 'Occupational Therapist', 'occupational_therapist', true
         from clinic_branches b where b.code = 'nizampet'`,
      [employeeProfileId],
    );
    const admin = await emulator.signInWithPhone('super.admin@example.com', password);
    const sent = await api.post('/admin/invitations', admin.idToken, {
      employeeProfileId,
      email: 'sample.emulator.invited@example.com',
      roleKey: 'therapist',
    });
    expect(sent.status).toBe(201);
    const body = {
      token: (sent.body as { token: string }).token,
      acceptedConsentDocumentIds: [consentDocuments.privacyNotice, consentDocuments.terms],
    };
    const accept = (session: EmulatorSession) => api.post('/auth/accept-invitation', session.idToken, body);

    // The invited address, before Firebase has confirmed it; then another, confirmed address.
    const unverified = await emulator.signUp('sample.emulator.invited@example.com', password);
    expectProblem(await accept(unverified), 403, 'email_not_verified');
    const other = await emulator.verifyEmail(
      await emulator.signUp('sample.emulator.other@example.com', password),
    );
    expectProblem(await accept(other), 403, 'invitation_email_mismatch');

    const invited = await emulator.verifyEmail(unverified);
    const accepted = await accept(invited);
    expect(accepted.status).toBe(201);
    expect(accepted.body).toMatchObject({
      accountType: 'therapist',
      roles: ['therapist'],
      fullName: 'Sample Emulator Therapist',
      email: 'sample.emulator.invited@example.com',
      mfaRequired: true,
      mfaSatisfied: false,
    });
    // Until the new staff account enrols a second factor it reaches only its own account; with
    // one, it is still refused what its role does not allow.
    expectProblem(await api.get('/admin/roles', invited.idToken), 403, 'mfa_required');
    // Synthetic number from the 555-01xx range reserved for fiction.
    const enrolled = await emulator.enrolPhone(invited, '+15555550124');
    expect((await api.get('/me', enrolled.idToken)).body).toMatchObject({ mfaSatisfied: true });
    expectProblem(await api.get('/admin/roles', enrolled.idToken), 403, 'forbidden');
  });

  it('signs out everywhere: Firebase revokes the sessions, and earlier sign-ins are refused', async () => {
    const before = await emulator.admin.getUser(parent.uid);
    await nextSecond();
    expect((await api.post('/me/sign-out-everywhere', parent.idToken)).status).toBe(204);

    // The API told Firebase: the account's sessions are revoked from this second on.
    const after = await emulator.admin.getUser(parent.uid);
    expect(Date.parse(after.tokensValidAfterTime!)).toBeGreaterThan(
      Date.parse(before.tokensValidAfterTime ?? '0'),
    );
    // Refused twice over: by the API's own check (auth_time before users.tokens_valid_after),
    // which is what decides in production, and, with the emulator only, by firebase-admin, which
    // there checks every token against Firebase's revocation time too.
    expectProblem(await api.get('/me', parent.idToken), 401, 'authentication_required');
    // Unlike Firebase, the emulator still refreshes revoked sessions. The refreshed token keeps
    // the old sign-in time, so it is refused all the same.
    const refreshed = await emulator.refresh(parent);
    expect(AuthEmulator.claims(refreshed.idToken).auth_time).toBe(
      AuthEmulator.claims(parent.idToken).auth_time,
    );
    expectProblem(await api.get('/me', refreshed.idToken), 401, 'authentication_required');

    parent = await emulator.signIn(parentEmail, password);
    expect((await api.get('/me', parent.idToken)).status).toBe(200);
  });

  it('refuses an account the clinic deactivated, although its Firebase sign-in still works', async () => {
    await t.db.query(
      `update users set status = 'deactivated', deactivated_at = now(), deactivation_reason = 'Sample'
        where auth_subject = $1`,
      [parent.uid],
    );
    const session = await emulator.signIn(parentEmail, password);
    expectProblem(await api.get('/me', session.idToken), 401, 'account_inactive');
  });

  it('bootstraps the first accounts from sign-ins it finds at Firebase', async () => {
    const fresh = await createTestDatabase({ seeds: ['reference'] });
    try {
      await emulator.admin.createUser({
        uid: 'sample-emulator-admin',
        email: 'sample.emulator.admin@example.com',
        emailVerified: true,
        password,
      });
      await emulator.admin.createUser({
        uid: 'sample-emulator-director',
        email: 'sample.emulator.director@example.com',
        emailVerified: false,
        password,
      });
      const input = {
        superAdmin: { subject: 'sample-emulator-admin', fullName: 'Sample Emulator Admin' },
        clinicalDirector: {
          subject: 'sample-emulator-director',
          fullName: 'Sample Emulator Director',
          designation: 'Clinical Director',
          directoryCategory: 'clinical_psychologist',
        },
      };
      await expect(
        bootstrapFirstAccounts(fresh.db, testApp.identities, {
          ...input,
          superAdmin: { ...input.superAdmin, subject: 'sample-unknown-uid' },
        }),
      ).rejects.toThrow(/not found/);
      await expect(bootstrapFirstAccounts(fresh.db, testApp.identities, input)).rejects.toThrow(
        /must verify their email address/,
      );
      await emulator.admin.updateUser('sample-emulator-director', { emailVerified: true });
      const result = await bootstrapFirstAccounts(fresh.db, testApp.identities, input);
      const { rows } = await fresh.db.query('select id, email from users order by account_type');
      expect(rows).toEqual([
        { id: result.superAdminUserId, email: 'sample.emulator.admin@example.com' },
        { id: result.clinicalDirectorUserId, email: 'sample.emulator.director@example.com' },
      ]);
    } finally {
      await fresh.close();
    }
  });
});
