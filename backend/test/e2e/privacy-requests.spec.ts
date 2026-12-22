import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { patients, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

const UNKNOWN_PATIENT = '00000000-0005-4000-8000-0000000000ff';

describe('Privacy requests (/me/privacy-requests)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;

  const denials = async (userId: string) =>
    (
      await t.db.query(
        `select action, outcome, entity_type, entity_id, patient_id from audit_logs
          where actor_user_id = $1 and outcome = 'denied' order by id`,
        [userId],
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

  it('records a request with the clinic’s response target, audited without its text', async () => {
    const response = await api.post('/me/privacy-requests', api.token(subjects.parentOne), {
      kind: 'access',
      details: '  Sample request: a copy of my data.  ',
    });
    expect(response.status).toBe(201);
    expect(response.body).toEqual({
      id: expect.any(String) as unknown,
      kind: 'access',
      status: 'submitted',
      details: 'Sample request: a copy of my data.',
      patientId: null,
      createdAt: expect.any(String) as unknown,
      closedAt: null,
    });
    const id = (response.body as { id: string }).id;
    const { rows } = await t.db.query(
      'select user_id, (extract(epoch from due_at - created_at) / 86400)::int as days from privacy_requests where id = $1',
      [id],
    );
    // privacy.request_response_days (30): an internal target until legal advice sets it (D10).
    expect(rows).toEqual([{ user_id: users.parentOne, days: 30 }]);
    const { rows: audit } = await t.db.query(
      "select actor_user_id, entity_type, entity_id, patient_id, details from audit_logs where action = 'privacy_request.submit'",
    );
    expect(audit).toEqual([
      {
        actor_user_id: users.parentOne,
        entity_type: 'privacy_request',
        entity_id: id,
        patient_id: null,
        details: { kind: 'access' },
      },
    ]);
  });

  it('accepts a request about a child only from the child’s verified guardian', async () => {
    const parentOne = api.token(subjects.parentOne);
    const own = await api.post('/me/privacy-requests', parentOne, {
      kind: 'correction',
      patientId: patients.childOne,
    });
    expect(own.status).toBe(201);
    expect(own.body).toMatchObject({ kind: 'correction', patientId: patients.childOne, details: null });

    // Another family's child and a child that does not exist look the same: 404, audited as denied.
    for (const patientId of [patients.childTwo, UNKNOWN_PATIENT]) {
      expectProblem(
        await api.post('/me/privacy-requests', parentOne, { kind: 'access', patientId }),
        404,
        'not_found',
      );
    }
    expect(await denials(users.parentOne)).toEqual([
      {
        action: 'privacy_request.submit',
        outcome: 'denied',
        entity_type: 'patient',
        entity_id: patients.childTwo,
        patient_id: patients.childTwo,
      },
      {
        action: 'privacy_request.submit',
        outcome: 'denied',
        entity_type: 'patient',
        entity_id: UNKNOWN_PATIENT,
        patient_id: UNKNOWN_PATIENT,
      },
    ]);

    // A guardian link that is not verified yet does not count (Parent Two and Child Two).
    expectProblem(
      await api.post('/me/privacy-requests', api.token(subjects.parentTwo), {
        kind: 'access',
        patientId: patients.childTwo,
      }),
      404,
      'not_found',
    );
    // Staff are never a child's guardian, even the child's own therapist.
    expectProblem(
      await api.post('/me/privacy-requests', api.token(subjects.speechTherapist), {
        kind: 'access',
        patientId: patients.childOne,
      }),
      404,
      'not_found',
    );
    expect(await denials(users.speechTherapist)).toHaveLength(1);
    const { rows } = await t.db.query(
      'select count(*) as count from privacy_requests where patient_id is not null',
    );
    expect(rows).toEqual([{ count: 1 }]);
  });

  it('can be used while consents are pending, to withdraw consent or ask for deletion', async () => {
    const response = await api.post('/me/privacy-requests', api.token(subjects.parentTwo), {
      kind: 'consent_withdrawal',
    });
    expect(response.status).toBe(201);
    // Staff need their second factor, like everywhere else.
    expectProblem(
      await api.post('/me/privacy-requests', api.token(subjects.frontDesk, { secondFactor: null }), {
        kind: 'grievance',
      }),
      403,
      'mfa_required',
    );
    expect(
      (await api.post('/me/privacy-requests', api.token(subjects.frontDesk), { kind: 'account_deletion' }))
        .status,
    ).toBe(201);
  });

  it('lists only the user’s own requests, newest first, without the clinic’s internal fields', async () => {
    const token = api.token(subjects.parentOne);
    const response = await api.get('/me/privacy-requests', token);
    expect(response.status).toBe(200);
    expect(response.body).toMatchObject({
      items: [
        { kind: 'correction', patientId: patients.childOne },
        { kind: 'access', patientId: null },
      ],
      nextCursor: null,
    });
    for (const item of (response.body as { items: object[] }).items) {
      expect(Object.keys(item).sort()).toEqual([
        'closedAt',
        'createdAt',
        'details',
        'id',
        'kind',
        'patientId',
        'status',
      ]);
    }
    const first = await api.get('/me/privacy-requests?limit=1', token);
    const page = first.body as { items: Array<{ kind: string }>; nextCursor: string };
    expect(page.items.map((item) => item.kind)).toEqual(['correction']);
    const second = await api.get(`/me/privacy-requests?limit=1&cursor=${page.nextCursor}`, token);
    expect(second.body).toMatchObject({ items: [{ kind: 'access' }], nextCursor: null });

    const other = await api.get('/me/privacy-requests', api.token(subjects.parentTwo));
    expect(other.body).toMatchObject({ items: [{ kind: 'consent_withdrawal' }], nextCursor: null });
  });

  it('refuses invalid requests', async () => {
    const token = api.token(subjects.parentOne);
    for (const body of [
      {},
      { kind: 'everything' },
      { kind: 'access', details: 'x'.repeat(4001) },
      { kind: 'access', patientId: 'not-a-uuid' },
      { kind: 'access', status: 'completed' },
      { kind: 'access', dueAt: '2027-01-01T00:00:00Z' },
    ]) {
      expectProblem(await api.post('/me/privacy-requests', token, body), 422, 'validation_failed');
    }
    expectProblem(await api.get('/me/privacy-requests?cursor=bad', token), 400, 'bad_request');
  });
});
