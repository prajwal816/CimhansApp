import { ago, Api, expectProblem, MINUTE } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { employees, patients, therapists } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

/** Dev seed 0004: a clinical employee without an account and without clinical access. */
const occupational = {
  employee: '00000000-0002-4000-8000-000000000007',
  profile: '00000000-0003-4000-8000-000000000007',
};

interface Entry {
  therapistProfileId: string;
  fullName: string;
  state: string;
  approvalMethod: string | null;
  approvedBy: string | null;
  account: { userId: string; status: string; roles: string[] } | null;
  activeAssignments: number;
  isSelf: boolean;
}

describe('Clinical access approval (05-permissions.md §1)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let director: string;
  let speech: string;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    director = api.token(subjects.clinicalDirector);
    speech = api.token(subjects.speechTherapist);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  const entries = async () =>
    ((await api.get('/therapist/clinical-access', director)).body as { items: Entry[] }).items;
  const approve = (id: string, token = director) =>
    api.post(`/therapist/clinical-access/${id}/approve`, token);
  const revoke = (id: string, token = director) => api.post(`/therapist/clinical-access/${id}/revoke`, token);

  it.each([
    ['get', '/therapist/clinical-access'],
    ['post', `/therapist/clinical-access/${therapists.speech}/approve`],
    ['post', `/therapist/clinical-access/${therapists.speech}/revoke`],
  ] as const)('%s %s needs clinical_access.approve', async (method, path) => {
    expectProblem(await api[method](path), 401, 'authentication_required');
    for (const subject of [
      subjects.speechTherapist,
      subjects.traineeTherapist,
      subjects.clinicAdmin,
      subjects.superAdmin,
      subjects.parentOne,
    ]) {
      expectProblem(await api[method](path, api.token(subject)), 403, 'forbidden');
    }
  });

  it('lists every therapist profile with its state', async () => {
    const list = await entries();
    expect(list.map((entry) => [entry.fullName, entry.state, entry.isSelf])).toEqual([
      ['Sample Clinical Director', 'approved', true],
      ['Sample Occupational Therapist', 'pending', false],
      ['Sample Speech Therapist', 'approved', false],
      ['Sample Trainee Therapist', 'approved', false],
    ]);
    expect(list.find((entry) => entry.therapistProfileId === therapists.speech)).toMatchObject({
      approvalMethod: 'clinical_director',
      approvedBy: 'Sample Clinical Director',
      activeAssignments: 1,
      account: { status: 'active', roles: ['therapist'] },
    });
    expect(list.find((entry) => entry.isSelf)?.account?.roles).toEqual(['clinical_director', 'therapist']);
    expect(list.find((entry) => entry.therapistProfileId === occupational.profile)).toMatchObject({
      account: null,
      approvedBy: null,
    });
    const pending = (await api.get('/therapist/clinical-access?state=pending', director)).body as {
      items: Entry[];
    };
    expect(pending.items.map((entry) => entry.therapistProfileId)).toEqual([occupational.profile]);
    expectProblem(await api.get('/therapist/clinical-access?state=gone', director), 422, 'validation_failed');
  });

  it('needs a recent sign-in, and nobody changes their own access', async () => {
    expectProblem(
      await revoke(therapists.speech, api.token(subjects.clinicalDirector, { authTime: ago(10 * MINUTE) })),
      401,
      'reauthentication_required',
    );
    expectProblem(await revoke(therapists.clinicalDirector), 403, 'approval_required');
    expectProblem(await approve(therapists.clinicalDirector), 403, 'approval_required');
    expectProblem(await approve('00000000-0000-4000-8000-000000000000'), 404, 'not_found');
  });

  it('revokes at once and approves again, keeping both in the audit log', async () => {
    expect(((await api.get('/therapist/patients', speech)).body as { items: unknown[] }).items).toHaveLength(
      1,
    );
    const revoked = await revoke(therapists.speech);
    expect(revoked.status).toBe(200);
    expect(revoked.body).toMatchObject({ state: 'revoked', revokedAt: expect.any(String) as unknown });
    expect((await api.get('/therapist/patients', speech)).body).toEqual({
      clinicalAccess: 'revoked',
      items: [],
      nextCursor: null,
    });
    expectProblem(await api.get(`/therapist/patients/${patients.childOne}`, speech), 404, 'not_found');
    expectProblem(await revoke(therapists.speech), 409, 'invalid_status_change');

    const approved = await approve(therapists.speech);
    expect(approved.body).toMatchObject({
      state: 'approved',
      approvalMethod: 'clinical_director',
      approvedBy: 'Sample Clinical Director',
      revokedAt: null,
    });
    expect((await api.get(`/therapist/patients/${patients.childOne}`, speech)).status).toBe(200);
    expectProblem(await approve(therapists.speech), 409, 'invalid_status_change');
    const { rows } = await t.db.query<{ action: string; details: unknown }>(
      `select action, details from audit_logs where entity_id = $1 and action like 'clinical_access.%' order by id`,
      [therapists.speech],
    );
    expect(rows).toEqual([
      { action: 'clinical_access.revoke', details: { from: 'approved', activeAssignments: 1 } },
      { action: 'clinical_access.approve', details: { from: 'revoked', activeAssignments: 1 } },
    ]);
  });

  it('approves a clinical employee before their account exists, never an inactive one', async () => {
    expect((await approve(occupational.profile)).body).toMatchObject({ state: 'approved', account: null });
    expect((await revoke(occupational.profile)).status).toBe(200);
    await t.db.query(
      `update employee_profiles set employment_status = 'inactive', left_on = clinic_today() where id = $1`,
      [occupational.employee],
    );
    expectProblem(await approve(occupational.profile), 409, 'employee_inactive');
  });

  it('is not part of employee management', async () => {
    const employee = await api.get(
      `/admin/employees/${employees.traineeTherapist}`,
      api.token(subjects.clinicAdmin),
    );
    expectProblem(
      await api.patch(
        `/admin/employees/${employees.traineeTherapist}`,
        api.token(subjects.clinicAdmin),
        { clinicalAccess: 'revoked' },
        { 'If-Match': `"${(employee.body as { version: number }).version}"` },
      ),
      422,
      'validation_failed',
    );
  });

  it('is decided only by an active clinical director', async () => {
    // The director's own access revoked by the database owner (a second director would do it).
    await t.db.query('update therapist_profiles set clinical_access_revoked_at = now() where id = $1', [
      therapists.clinicalDirector,
    ]);
    expectProblem(await api.get('/therapist/clinical-access', director), 403, 'approval_required');
    expectProblem(await revoke(therapists.trainee), 403, 'approval_required');
  });
});
