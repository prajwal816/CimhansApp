import { createHash } from 'node:crypto';
import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { consentDocuments, employees, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

const REQUIRED = [consentDocuments.privacyNotice, consentDocuments.terms];

/** Employees without accounts, created for this file. */
const staff = {
  therapist: '00000000-0002-4000-8000-0000000000a1',
  coordinator: '00000000-0002-4000-8000-0000000000a2',
  former: '00000000-0002-4000-8000-0000000000a3',
  concurrent: '00000000-0002-4000-8000-0000000000a4',
} as const;

interface Invitation {
  id: string;
  status: string;
  expiresAt: string;
  createdAt: string;
}

describe('Staff invitations (/admin/invitations, POST /auth/accept-invitation)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let admin: string;
  let therapistToken: string;
  let coordinatorInvitation: string;

  const invite = (body: Record<string, unknown>) => api.post('/admin/invitations', admin, body);
  const accept = (token: string, body: Record<string, unknown>) =>
    api.post('/auth/accept-invitation', token, { acceptedConsentDocumentIds: REQUIRED, ...body });
  const signIn = (subject: string, email: string, emailVerified = true) =>
    api.token(subject, { email, emailVerified, secondFactor: null });

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    await t.db.query(
      `insert into employee_profiles (id, branch_id, full_name, designation, directory_category, is_clinical)
       select v.id::uuid, b.id, v.full_name, v.designation, v.category, v.clinical
         from clinic_branches b
        cross join (values
          ($1, 'Sample Invited Therapist', 'Occupational Therapist', 'occupational_therapist', true),
          ($2, 'Sample Invited Coordinator', 'Front Desk Coordinator', 'administration', false),
          ($3, 'Sample Former Employee', 'Special Educator', 'special_educator', true),
          ($4, 'Sample Concurrent Therapist', 'Occupational Therapist', 'occupational_therapist', true)
        ) as v (id, full_name, designation, category, clinical)
        where b.code = 'nizampet'`,
      [staff.therapist, staff.coordinator, staff.former, staff.concurrent],
    );
    await t.db.query("update employee_profiles set employment_status = 'inactive' where id = $1", [
      staff.former,
    ]);
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    admin = api.token(subjects.clinicAdmin);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('invites an employee with a single-use token of which only the hash is stored', async () => {
    const response = await invite({
      employeeProfileId: staff.therapist,
      email: 'sample.invited.therapist@example.com',
      roleKey: 'therapist',
    });
    expect(response.status).toBe(201);
    const body = response.body as { invitation: Invitation; token: string };
    expect(body.invitation).toEqual({
      id: expect.any(String) as unknown,
      email: 'sample.invited.therapist@example.com',
      accountType: 'therapist',
      roleKey: 'therapist',
      employeeProfileId: staff.therapist,
      employeeName: 'Sample Invited Therapist',
      status: 'open',
      expiresAt: expect.any(String) as unknown,
      invitedBy: users.clinicAdmin,
      createdAt: expect.any(String) as unknown,
      acceptedAt: null,
      revokedAt: null,
    });
    // invitations.expiry_hours (72) from the clinic's settings.
    expect(Date.parse(body.invitation.expiresAt) - Date.parse(body.invitation.createdAt)).toBe(
      72 * 3_600_000,
    );
    expect(body.token).toMatch(/^[A-Za-z0-9_-]{43}$/);
    therapistToken = body.token;

    const { rows } = await t.db.query<{ hash: string }>(
      "select encode(token_hash, 'hex') as hash from invitations where id = $1",
      [body.invitation.id],
    );
    expect(rows).toEqual([{ hash: createHash('sha256').update(body.token).digest('hex') }]);
    const { rows: audit } = await t.db.query(
      "select actor_user_id, entity_id, details from audit_logs where action = 'invitation.create'",
    );
    expect(audit).toEqual([
      {
        actor_user_id: users.clinicAdmin,
        entity_id: body.invitation.id,
        details: { accountType: 'therapist', role: 'therapist', employeeProfileId: staff.therapist },
      },
    ]);
  });

  it('refuses invitations that do not fit the employee or the role', async () => {
    const cases: Array<[Record<string, unknown>, number, string]> = [
      [{ employeeProfileId: staff.therapist, roleKey: 'therapist' }, 409, 'invitation_open'],
      [{ employeeProfileId: employees.speechTherapist, roleKey: 'therapist' }, 409, 'employee_has_account'],
      [{ employeeProfileId: staff.former, roleKey: 'therapist' }, 409, 'employee_inactive'],
      [{ employeeProfileId: staff.coordinator, roleKey: 'therapist' }, 422, 'account_type_mismatch'],
      [{ employeeProfileId: staff.therapist, roleKey: 'clinical_director' }, 422, 'role_not_invitable'],
      [{ employeeProfileId: staff.therapist, roleKey: 'clinical_supervisor' }, 422, 'role_not_invitable'],
      [{ employeeProfileId: staff.coordinator, roleKey: 'parent' }, 422, 'role_not_invitable'],
      [{ employeeProfileId: staff.coordinator, roleKey: 'no_such_role' }, 422, 'invalid_reference'],
      [
        { employeeProfileId: '00000000-0000-4000-8000-000000000000', roleKey: 'front_desk' },
        422,
        'invalid_reference',
      ],
      [
        { employeeProfileId: staff.coordinator, roleKey: 'front_desk', email: 'Parent.One@example.com' },
        409,
        'email_in_use',
      ],
    ];
    for (const [body, status, code] of cases) {
      const response = await invite({ email: 'sample.someone@example.com', ...body });
      expect(`${response.status} ${(response.body as { code: string }).code}`, JSON.stringify(body)).toBe(
        `${status} ${code}`,
      );
    }
    for (const body of [
      { employeeProfileId: staff.coordinator, email: 'not-an-email', roleKey: 'front_desk' },
      { employeeProfileId: 'not-a-uuid', email: 'sample.someone@example.com', roleKey: 'front_desk' },
      { employeeProfileId: staff.coordinator, email: 'sample.someone@example.com' },
      {
        employeeProfileId: staff.coordinator,
        email: 'sample.someone@example.com',
        roleKey: 'front_desk',
        accountType: 'admin',
      },
    ]) {
      expectProblem(await invite(body), 422, 'validation_failed');
    }
    const { rows } = await t.db.query('select count(*) as count from invitations');
    expect(rows).toEqual([{ count: 1 }]);
  });

  it('lists invitations newest first, by status, a page at a time, never with tokens', async () => {
    const created = await invite({
      employeeProfileId: staff.coordinator,
      email: 'sample.invited.coordinator@example.com',
      roleKey: 'front_desk',
    });
    expect(created.status).toBe(201);
    coordinatorInvitation = (created.body as { invitation: Invitation }).invitation.id;

    const all = await api.get('/admin/invitations', admin);
    expect(all.status).toBe(200);
    expect(all.body).toMatchObject({
      items: [{ employeeProfileId: staff.coordinator }, { employeeProfileId: staff.therapist }],
      nextCursor: null,
    });
    expect(JSON.stringify(all.body)).not.toContain(therapistToken);
    expect((await api.get('/admin/invitations?status=open', admin)).body).toHaveProperty('items.length', 2);
    expect((await api.get('/admin/invitations?status=accepted', admin)).body).toEqual({
      items: [],
      nextCursor: null,
    });

    const first = await api.get('/admin/invitations?limit=1', admin);
    const firstPage = first.body as { items: Invitation[]; nextCursor: string };
    expect(firstPage.items).toHaveLength(1);
    expect(firstPage.nextCursor).toEqual(expect.any(String));
    const second = await api.get(`/admin/invitations?limit=1&cursor=${firstPage.nextCursor}`, admin);
    expect(second.body).toMatchObject({ items: [{ employeeProfileId: staff.therapist }], nextCursor: null });

    expectProblem(await api.get('/admin/invitations?cursor=not-a-cursor', admin), 400, 'bad_request');
    for (const query of ['limit=0', 'limit=101', 'status=pending']) {
      expectProblem(await api.get(`/admin/invitations?${query}`, admin), 422, 'validation_failed');
    }
  });

  it('creates the invited account, with the employee’s name and the invited role', async () => {
    // The email address matches in any letter case.
    const token = signIn('sample-invited-therapist', 'Sample.Invited.Therapist@example.com');
    const response = await accept(token, { token: therapistToken, preferredLanguage: 'te' });
    expect(response.status).toBe(201);
    const me = response.body as { id: string };
    expect(response.body).toMatchObject({
      accountType: 'therapist',
      fullName: 'Sample Invited Therapist',
      email: 'Sample.Invited.Therapist@example.com',
      preferredLanguage: 'te',
      roles: ['therapist'],
      mfaRequired: true,
      mfaSatisfied: false,
      pendingConsents: [],
    });
    const { rows } = await t.db.query(
      `select e.user_id as employee_user, i.accepted_user_id, i.accepted_at is not null as accepted, ur.granted_by
         from invitations i
         join employee_profiles e on e.id = i.employee_profile_id
         join user_roles ur on ur.user_id = i.accepted_user_id
        where e.id = $1`,
      [staff.therapist],
    );
    expect(rows).toEqual([
      { employee_user: me.id, accepted_user_id: me.id, accepted: true, granted_by: users.clinicAdmin },
    ]);
    const { rows: audit } = await t.db.query(
      "select action, details from audit_logs where actor_user_id = $1 and action <> 'consent.grant' order by id",
      [me.id],
    );
    expect(audit).toEqual([
      {
        action: 'invitation.accept',
        details: { accountType: 'therapist', role: 'therapist', employeeProfileId: staff.therapist },
      },
      { action: 'user.register', details: { accountType: 'therapist' } },
    ]);
    expect((await api.get('/admin/invitations?status=accepted', admin)).body).toMatchObject({
      items: [{ employeeProfileId: staff.therapist, status: 'accepted' }],
    });
    // Like all staff, the new therapist enrols a second factor before using anything but /me.
    expectProblem(await api.get('/me/privacy-requests', token), 403, 'mfa_required');
    expect((await api.get('/me', token)).status).toBe(200);
  });

  it('answers used, revoked, expired and unknown tokens alike', async () => {
    const reuse = signIn('sample-second-try', 'sample.invited.therapist@example.com');
    expectProblem(await accept(reuse, { token: therapistToken }), 404, 'invitation_invalid');

    // Revoking: only open invitations, once.
    const revoked = await api.post(`/admin/invitations/${coordinatorInvitation}/revoke`, admin);
    expect(revoked.status).toBe(200);
    expect(revoked.body).toMatchObject({
      id: coordinatorInvitation,
      status: 'revoked',
      revokedAt: expect.any(String),
    });
    expectProblem(
      await api.post(`/admin/invitations/${coordinatorInvitation}/revoke`, admin),
      409,
      'invalid_status_change',
    );
    expectProblem(
      await api.post('/admin/invitations/00000000-0000-4000-8000-000000000000/revoke', admin),
      404,
      'not_found',
    );
    expectProblem(await api.post('/admin/invitations/not-a-uuid/revoke', admin), 400, 'bad_request');

    // An invitation that expired.
    const again = await invite({
      employeeProfileId: staff.coordinator,
      email: 'sample.invited.coordinator@example.com',
      roleKey: 'front_desk',
    });
    const expired = again.body as { invitation: Invitation; token: string };
    await t.db.query(
      "update invitations set created_at = now() - interval '80 hours', expires_at = now() - interval '8 hours' where id = $1",
      [expired.invitation.id],
    );
    const coordinator = signIn('sample-invited-coordinator', 'sample.invited.coordinator@example.com');
    expectProblem(await accept(coordinator, { token: expired.token }), 404, 'invitation_invalid');
    expect((await api.get('/admin/invitations?status=expired', admin)).body).toMatchObject({
      items: [{ id: expired.invitation.id, status: 'expired' }],
    });

    expectProblem(await accept(coordinator, { token: 'A'.repeat(43) }), 404, 'invitation_invalid');
    for (const token of ['too-short', 'A'.repeat(44), `${'A'.repeat(42)}=`]) {
      expectProblem(await accept(coordinator, { token }), 422, 'validation_failed');
    }

    // A new invitation closes the expired one, which can no longer be used anyway.
    const replacement = await invite({
      employeeProfileId: staff.coordinator,
      email: 'sample.invited.coordinator@example.com',
      roleKey: 'front_desk',
    });
    expect(replacement.status).toBe(201);
    const { rows } = await t.db.query(
      "select details from audit_logs where action = 'invitation.revoke' and entity_id = $1",
      [expired.invitation.id],
    );
    expect(rows).toEqual([{ details: { reason: 'expired' } }]);
    coordinatorInvitation = (replacement.body as { token: string }).token;
  });

  it('requires the verified email address the invitation was sent to', async () => {
    const token = coordinatorInvitation;
    expectProblem(
      await accept(signIn('sample-someone-else', 'sample.someone.else@example.com'), { token }),
      403,
      'invitation_email_mismatch',
    );
    expectProblem(
      await accept(signIn('sample-unverified', 'sample.invited.coordinator@example.com', false), { token }),
      403,
      'email_not_verified',
    );
    const coordinator = signIn('sample-invited-coordinator', 'sample.invited.coordinator@example.com');
    expectProblem(
      await accept(coordinator, { token, acceptedConsentDocumentIds: [consentDocuments.terms] }),
      409,
      'consents_outdated',
    );
    const response = await accept(coordinator, { token });
    expect(response.status).toBe(201);
    expect(response.body).toMatchObject({
      accountType: 'admin',
      roles: ['front_desk'],
      fullName: 'Sample Invited Coordinator',
    });
  });

  it('creates one account when the same invitation is accepted twice at the same time', async () => {
    const sent = await invite({
      employeeProfileId: staff.concurrent,
      email: 'sample.concurrent.therapist@example.com',
      roleKey: 'therapist',
    });
    expect(sent.status).toBe(201);
    const { token, invitation } = sent.body as { token: string; invitation: Invitation };
    const person = signIn('sample-concurrent-therapist', 'sample.concurrent.therapist@example.com');
    const acceptTwice = () => Promise.all([accept(person, { token }), accept(person, { token })]);

    let responses: Awaited<ReturnType<typeof acceptTwice>>;
    if (t.db.driver === 'postgres') {
      // Hold the invitation's row lock until both acceptances wait for it, then let them race.
      const waitingForLocks = async () =>
        (
          await t.db.query<{ n: number }>(
            `select count(*)::int as n from pg_stat_activity
              where datname = current_database() and wait_event_type = 'Lock'`,
          )
        ).rows[0]?.n;
      const held = await t.db.transaction(async (tx) => {
        await tx.query('select 1 from invitations where id = $1 for update', [invitation.id]);
        const attempts = acceptTwice();
        await expect.poll(waitingForLocks, { timeout: 10_000 }).toBe(2);
        // Wrapped, so that committing does not wait for the acceptances (which wait for this lock).
        return { attempts };
      });
      responses = await held.attempts;
    } else {
      // PGlite has one connection, so the two acceptances run one after the other.
      responses = await acceptTwice();
    }

    const [winner, loser] = [...responses].sort((a, b) => a.status - b.status);
    expect(winner?.status).toBe(201);
    const outcome = `${loser?.status} ${(loser?.body as { code?: string } | undefined)?.code}`;
    if (t.db.driver === 'postgres') {
      expect(outcome).toBe('404 invitation_invalid');
    } else {
      // Run one after the other, the second request may already find the new account.
      expect(['404 invitation_invalid', '409 already_registered']).toContain(outcome);
    }
    const { rows } = await t.db.query(
      `select (select count(*)::int from users where lower(email) = 'sample.concurrent.therapist@example.com') as accounts,
              (select count(*)::int from employee_profiles where id = $2 and user_id is not null) as linked,
              (select count(*)::int from audit_logs where action = 'invitation.accept' and entity_id = $1) as accepted`,
      [invitation.id, staff.concurrent],
    );
    expect(rows).toEqual([{ accounts: 1, linked: 1, accepted: 1 }]);
  });

  it('is only for sign-ins without an account', async () => {
    expectProblem(
      await accept(api.token(subjects.frontDesk), { token: 'A'.repeat(43) }),
      409,
      'already_registered',
    );
    expectProblem(
      await api.post('/auth/accept-invitation', undefined, {
        token: 'A'.repeat(43),
        acceptedConsentDocumentIds: REQUIRED,
      }),
      401,
      'authentication_required',
    );
  });
});
