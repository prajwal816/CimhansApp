import { ago, Api, expectProblem, MINUTE } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { guardianLinks, patients, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Parent {
  userId: string;
  fullName: string;
  email: string;
  status: string;
  links: { verified: number; pending: number };
  deactivatedAt: string | null;
  guardianLinks: Array<{ id: string; status: string; patient: { id: string } }>;
}

const PARENT_FIELDS = [
  'createdAt',
  'deactivatedAt',
  'email',
  'emailVerified',
  'fullName',
  'guardianLinks',
  'links',
  'phoneE164',
  'preferredLanguage',
  'status',
  'userId',
];

describe('Parent accounts (ADM-03, PRD §7.7)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let admin: string;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    admin = api.token(subjects.clinicAdmin);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it.each([
    ['get', '/admin/parents'],
    ['get', `/admin/parents/${users.parentOne}`],
    ['post', `/admin/parents/${users.parentOne}/suspend`],
    ['post', `/admin/parents/${users.parentOne}/reactivate`],
    ['post', `/admin/parents/${users.parentOne}/deactivate`],
  ] as const)('%s %s needs parents.manage', async (method, path) => {
    const send = (token?: string) => (method === 'get' ? api.get(path, token) : api.post(path, token, {}));
    expectProblem(await send(), 401, 'authentication_required');
    for (const subject of [
      subjects.frontDesk,
      subjects.superAdmin,
      subjects.speechTherapist,
      subjects.parentOne,
    ]) {
      expectProblem(await send(api.token(subject)), 403, 'forbidden');
    }
  });

  it('lists parent accounts by name with their link counts', async () => {
    const { items } = (await api.get('/admin/parents', admin)).body as { items: Parent[] };
    expect(items.map((parent) => [parent.fullName, parent.links])).toEqual([
      ['Sample Parent One', { verified: 1, pending: 0 }],
      ['Sample Parent Three', { verified: 2, pending: 0 }],
      ['Sample Parent Two', { verified: 0, pending: 1 }],
    ]);
    const byEmail = (await api.get('/admin/parents?q=parent.two%40', admin)).body as { items: Parent[] };
    expect(byEmail.items.map((parent) => parent.userId)).toEqual([users.parentTwo]);
    const page = (await api.get('/admin/parents?limit=2', admin)).body as {
      items: Parent[];
      nextCursor: string;
    };
    const next = (await api.get(`/admin/parents?limit=2&cursor=${page.nextCursor}`, admin)).body as {
      items: Parent[];
      nextCursor: string | null;
    };
    expect(next.items.map((parent) => parent.fullName)).toEqual(['Sample Parent Two']);
    expect(next.nextCursor).toBeNull();
    expectProblem(await api.get('/admin/parents?status=gone', admin), 422, 'validation_failed');
  });

  it('shows the account details and guardian links, and only parent accounts', async () => {
    const response = await api.get(`/admin/parents/${users.parentThree}`, admin);
    expect(response.status).toBe(200);
    const body = response.body as Parent;
    expect(Object.keys(body).sort()).toEqual(PARENT_FIELDS);
    expect(body).toMatchObject({
      email: 'parent.three@example.com',
      status: 'active',
      emailVerified: true,
      deactivatedAt: null,
      guardianLinks: [
        { id: guardianLinks.childThreeParentThree, status: 'verified', patient: { id: patients.childThree } },
        { id: guardianLinks.childFourParentThree, status: 'verified', patient: { id: patients.childFour } },
      ],
    });
    for (const userId of [users.frontDesk, users.speechTherapist, '00000000-0000-4000-8000-000000000000']) {
      expectProblem(await api.get(`/admin/parents/${userId}`, admin), 404, 'not_found');
      expectProblem(await api.post(`/admin/parents/${userId}/suspend`, admin), 404, 'not_found');
    }
  });

  it('suspends and reactivates; suspension blocks from the next request on', async () => {
    const parentOne = api.token(subjects.parentOne);
    const path = `/admin/parents/${users.parentOne}`;
    expect((await api.get('/me', parentOne)).status).toBe(200);
    const suspended = await api.post(`${path}/suspend`, admin);
    expect(suspended.status).toBe(200);
    expect(suspended.body).toMatchObject({ status: 'suspended' });
    expectProblem(await api.get('/me', parentOne), 401, 'account_inactive');
    expectProblem(await api.get(`/parent/children/${patients.childOne}`, parentOne), 401, 'account_inactive');
    expectProblem(await api.post(`${path}/suspend`, admin), 409, 'invalid_status_change');
    // A suspended guardian gives no access, whatever the link says.
    const { rows } = await t.db.query<{ allowed: boolean }>(
      'select is_verified_guardian($1, $2) as allowed',
      [users.parentOne, patients.childOne],
    );
    expect(rows[0]!.allowed).toBe(false);

    expect((await api.post(`${path}/reactivate`, admin)).body).toMatchObject({ status: 'active' });
    expect((await api.get('/me', parentOne)).status).toBe(200);
    expectProblem(await api.post(`${path}/reactivate`, admin), 409, 'invalid_status_change');
  });

  it('deactivates with a recent sign-in and a reason, finally, ending the sessions', async () => {
    const path = `/admin/parents/${users.parentTwo}/deactivate`;
    const reason = { reason: 'Synthetic request to close the account.' };
    expectProblem(
      await api.post(path, api.token(subjects.clinicAdmin, { authTime: ago(10 * MINUTE) }), reason),
      401,
      'reauthentication_required',
    );
    expectProblem(await api.post(path, admin, {}), 422, 'validation_failed');
    expectProblem(await api.post(path, admin, { reason: 'no' }), 422, 'validation_failed');
    const revokedBefore = testApp.identities.revokedSubjects.length;
    const response = await api.post(path, admin, reason);
    expect(response.status).toBe(200);
    expect(response.body).toMatchObject({
      status: 'deactivated',
      deactivatedAt: expect.any(String) as unknown,
    });
    expect(testApp.identities.revokedSubjects.slice(revokedBefore)).toEqual([subjects.parentTwo]);
    expectProblem(await api.get('/me', api.token(subjects.parentTwo)), 401, 'account_inactive');
    expectProblem(await api.post(path, admin, reason), 409, 'account_deactivated');
    expectProblem(
      await api.post(`/admin/parents/${users.parentTwo}/reactivate`, admin),
      409,
      'account_deactivated',
    );
    const stored = await t.db.query<{ deactivation_reason: string; tokens_valid_after: Date | null }>(
      'select deactivation_reason, tokens_valid_after from users where id = $1',
      [users.parentTwo],
    );
    expect(stored.rows[0]).toMatchObject({ deactivation_reason: reason.reason });
    expect(stored.rows[0]!.tokens_valid_after).not.toBeNull();
  });

  it('records each change', async () => {
    const { rows } = await t.db.query<{ action: string; entity_id: string; details: unknown }>(
      `select action, entity_id, details from audit_logs where action like 'account.%' order by id`,
    );
    expect(rows).toEqual([
      {
        action: 'account.suspend',
        entity_id: users.parentOne,
        details: { accountType: 'parent', from: 'active' },
      },
      {
        action: 'account.reactivate',
        entity_id: users.parentOne,
        details: { accountType: 'parent', from: 'suspended' },
      },
      {
        action: 'account.deactivate',
        entity_id: users.parentTwo,
        details: { accountType: 'parent', from: 'active' },
      },
    ]);
  });
});
