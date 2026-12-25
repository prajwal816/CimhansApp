import { encodeIdCursor } from '../../src/core/http/pagination';
import { ago, Api, expectProblem, MINUTE } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { patients, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Entry {
  id: string;
  occurredAt: string;
  actor: { userId: string; accountType: string; name: string | null } | null;
  action: string;
  category: string | null;
  outcome: string;
  entityType: string | null;
  entityId: string | null;
  patientId: string | null;
  requestId: string | null;
  ipAddress: string | null;
  details: Array<{ key: string; value: string }>;
}

interface Page {
  items: Entry[];
  nextCursor: string | null;
}

const SERVICE = '00000000-00aa-4000-8000-000000000001';
const LINK = '00000000-00aa-4000-8000-000000000002';

describe('Audit log viewer (ADM-14, E7)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let auditor: string;
  let from: string;
  let to: string;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    auditor = api.token(subjects.superAdmin);
    // Five synthetic entries on five clinic days, oldest first (ids rise with insertion).
    const at = (daysAgo: number, time: string) =>
      `((clinic_today() - ${daysAgo})::timestamp + time '${time}') at time zone 'Asia/Kolkata'`;
    await t.db.query(
      `insert into audit_logs (occurred_at, actor_user_id, actor_account_type, action, outcome, entity_type,
                               entity_id, patient_id, request_id, ip_address, details) values
        (${at(5, '10:00')}, $1, 'admin', 'service.update', 'success', 'service', $5, null,
         'sample-request-0001', '203.0.113.7', '{"fields": "feePaise"}'),
        (${at(4, '11:00')}, $2, 'parent', 'child.register', 'success', 'guardian_link', $6, $7,
         'sample-request-0002', '198.51.100.20', '{"relationship": "mother"}'),
        (${at(3, '12:00')}, $3, 'therapist', 'patient.read', 'denied', 'patient', $8, $8,
         'sample-request-0003', null, '{}'),
        (${at(2, '09:30')}, $4, 'admin', 'role.grant', 'success', 'user', $9, null,
         '=HYPERLINK("http://example.com")', null,
         '{"role": "front_desk", "count": 3, "flag": true, "none": null, "nested": {"a": 1},
           "list": [1, 2], "bad key": "v", "long": "${'x'.repeat(300)}"}'),
        (${at(1, '08:00')}, null, null, 'user.bootstrap', 'success', 'user', $4, null, null, null,
         '{"accountType": "admin"}')`,
      [
        users.clinicAdmin,
        users.parentOne,
        users.speechTherapist,
        users.superAdmin,
        SERVICE,
        LINK,
        patients.childOne,
        patients.childFour,
        users.frontDesk,
      ],
    );
    const days = await t.db.query<{ from: string; to: string }>(
      'select (clinic_today() - 5)::text as from, (clinic_today() - 1)::text as to',
    );
    ({ from, to } = days.rows[0]!);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  const search = async (query: string, token = auditor) => {
    const res = await api.get(`/admin/audit-logs?${query}`, token);
    expect(res.status).toBe(200);
    return res.body as Page;
  };
  const actions = (page: Page) => page.items.map((item) => item.action);
  const recorded = async (action: string) =>
    (
      await t.db.query<{ patient_id: string | null; details: Record<string, unknown> }>(
        'select patient_id, details from audit_logs where action = $1 order by id',
        [action],
      )
    ).rows;

  it.each(['/admin/audit-logs', '/admin/audit-logs/export'])('%s needs audit.view', async (path) => {
    expectProblem(await api.get(path), 401, 'authentication_required');
    for (const subject of [
      subjects.clinicAdmin,
      subjects.frontDesk,
      subjects.clinicalDirector,
      subjects.speechTherapist,
      subjects.parentOne,
    ]) {
      expectProblem(await api.get(path, api.token(subject)), 403, 'forbidden');
    }
    expect(await recorded('audit.search')).toEqual([]);
    expect(await recorded('audit.export')).toEqual([]);
  });

  it('lists entries newest first with the permitted metadata only', async () => {
    const page = await search(`from=${from}&to=${to}`);
    expect(actions(page)).toEqual([
      'user.bootstrap',
      'role.grant',
      'patient.read',
      'child.register',
      'service.update',
    ]);
    expect(page.nextCursor).toBeNull();
    const [bootstrap, grant, denied, registration, update] = page.items;
    expect(bootstrap).toMatchObject({ actor: null, category: 'accounts', outcome: 'success' });
    expect(grant).toMatchObject({
      actor: { userId: users.superAdmin, accountType: 'admin', name: 'Sample Super Admin' },
      category: 'access',
      entityType: 'user',
      entityId: users.frontDesk,
      requestId: '=HYPERLINK("http://example.com")',
    });
    // Only primitive details with plain keys, sorted; nested values, lists, long text are dropped.
    expect(grant!.details).toEqual([
      { key: 'count', value: '3' },
      { key: 'flag', value: 'true' },
      { key: 'none', value: '' },
      { key: 'role', value: 'front_desk' },
    ]);
    expect(denied).toMatchObject({ outcome: 'denied', patientId: patients.childFour, category: 'patients' });
    // Parents appear by account type and id, never by name.
    expect(registration!.actor).toEqual({ userId: users.parentOne, accountType: 'parent', name: null });
    expect(update).toMatchObject({
      category: 'clinic',
      ipAddress: '203.0.113.7',
      details: [{ key: 'fields', value: 'feePaise' }],
    });
    expect(Object.keys(update!).sort()).toEqual(
      [
        'action',
        'actor',
        'category',
        'details',
        'entityId',
        'entityType',
        'id',
        'ipAddress',
        'occurredAt',
        'outcome',
        'patientId',
        'requestId',
      ].sort(),
    );
  });

  it('pages by cursor', async () => {
    const first = await search(`from=${from}&to=${to}&limit=2`);
    expect(actions(first)).toEqual(['user.bootstrap', 'role.grant']);
    const second = await search(`from=${from}&to=${to}&limit=2&cursor=${first.nextCursor}`);
    expect(actions(second)).toEqual(['patient.read', 'child.register']);
    const third = await search(`from=${from}&to=${to}&limit=2&cursor=${second.nextCursor}`);
    expect(actions(third)).toEqual(['service.update']);
    expect(third.nextCursor).toBeNull();
  });

  it('filters by actor, patient, action, category, outcome and clinic dates', async () => {
    const range = `from=${from}&to=${to}`;
    expect(actions(await search(`${range}&actorUserId=${users.clinicAdmin}`))).toEqual(['service.update']);
    expect(actions(await search(`patientId=${patients.childFour}`))).toEqual(['patient.read']);
    expect(actions(await search(`${range}&action=role.grant`))).toEqual(['role.grant']);
    expect(actions(await search(`${range}&category=clinic`))).toEqual(['service.update']);
    expect(actions(await search(`${range}&category=patients`))).toEqual(['patient.read', 'child.register']);
    expect(actions(await search(`${range}&outcome=denied`))).toEqual(['patient.read']);
    expect(actions(await search(`from=${from}&to=${from}`))).toEqual(['service.update']);
  });

  it.each([
    ['an action of another form', 'action=Role.Grant'],
    ['an unknown category', 'category=billing'],
    ['an unknown outcome', 'outcome=maybe'],
    ['a date that does not exist', 'from=2026-02-30'],
    ['a range that ends before it starts', 'from=2026-12-10&to=2026-12-01'],
    ['an actor that is not an id', 'actorUserId=someone'],
    ['a page size of 0', 'limit=0'],
    ['a page size above 100', 'limit=101'],
    ['an unknown filter', 'entityType=user'],
  ])('refuses %s', async (_case, query) => {
    expectProblem(await api.get(`/admin/audit-logs?${query}`, auditor), 422, 'validation_failed');
  });

  it('refuses a cursor it did not issue', async () => {
    expectProblem(await api.get('/admin/audit-logs?cursor=bm90LWEtY3Vyc29y', auditor), 400, 'bad_request');
  });

  it('records every search once, with its filters but not what it found, and never lists itself', async () => {
    const before = (await recorded('audit.search')).length;
    const page = await search(`action=role.grant&from=${from}&to=${to}`);
    const after = await recorded('audit.search');
    expect(after).toHaveLength(before + 1);
    expect(after[after.length - 1]).toEqual({
      patient_id: null,
      details: {
        filters: 'action,from,to',
        action: 'role.grant',
        from,
        to,
        nextPage: false,
        results: page.items.length,
      },
    });

    await search(`patientId=${patients.childFour}`);
    const byPatient = (await recorded('audit.search')).at(-1)!;
    expect(byPatient).toEqual({
      patient_id: patients.childFour,
      details: { filters: 'patientId', nextPage: false, results: 2 },
    });

    // The newest entry shown is older than the search's own record.
    const newest = (await search('limit=1')).items[0]!;
    const { rows } = await t.db.query<{ seq: string; action: string }>(
      'select id::text as seq, action from audit_logs order by id desc limit 1',
    );
    expect(rows[0]!.action).toBe('audit.search');
    expect(BigInt(newest.id)).toBeLessThan(BigInt(rows[0]!.seq));
    expect(newest.action).toBe('audit.search');
  });

  it('exports matching entries as neutralised CSV without IP addresses, after a recent sign-in', async () => {
    expectProblem(
      await api.get(
        `/admin/audit-logs/export?from=${from}&to=${to}`,
        api.token(subjects.superAdmin, { authTime: ago(10 * MINUTE) }),
      ),
      401,
      'reauthentication_required',
    );
    expect(await recorded('audit.export')).toEqual([]);

    const res = await api.get(`/admin/audit-logs/export?from=${from}&to=${to}`, auditor).buffer(true);
    expect(res.status).toBe(200);
    expect(res.headers['content-type']).toBe('text/csv; charset=utf-8');
    expect(res.headers['content-disposition']).toMatch(
      /^attachment; filename="cimhans-audit-\d{8}-\d{4}\.csv"$/,
    );
    expect(res.headers['cache-control']).toBe('no-store');
    const text = res.text;
    expect(text.startsWith('\uFEFF')).toBe(true);
    const lines = text.slice(1).trimEnd().split('\r\n');
    expect(lines[0]).toBe(
      '"id","occurred_at","actor_user_id","actor_account_type","actor_name","action","category","outcome","entity_type","entity_id","patient_id","request_id","details"',
    );
    expect(lines).toHaveLength(6);
    expect(text).not.toContain('203.0.113.7');
    expect(text).not.toContain('198.51.100.20');
    expect(text).not.toContain('xxxxxxxxxx');
    const grant = lines.find((line) => line.includes('"role.grant"'))!;
    expect(grant).toContain('"Sample Super Admin"');
    expect(grant).toContain(`"'=HYPERLINK(""http://example.com"")"`);
    expect(grant).toContain('"count=3; flag=true; none=; role=front_desk"');
    const update = lines.find((line) => line.includes('"service.update"'))!;
    expect(update).toMatch(new RegExp(`^"\\d+","${from}T10:00:00\\+05:30",`));
    const registration = lines.find((line) => line.includes('"child.register"'))!;
    expect(registration).toContain(`"${users.parentOne}","parent","",`);

    expect(await recorded('audit.export')).toEqual([
      { patient_id: null, details: { filters: 'from,to', from, to, rows: 5 } },
    ]);
  });

  it('refuses an export of more than 5,000 entries', async () => {
    await t.db.query(
      `insert into audit_logs (occurred_at, action, outcome, details)
       select ((clinic_today() - 10)::timestamp + time '12:00') at time zone 'Asia/Kolkata', 'service.update', 'success', '{}'
         from generate_series(1, 5001)`,
    );
    const day = (await t.db.query<{ day: string }>('select (clinic_today() - 10)::text as day')).rows[0]!.day;
    const res = await api.get(`/admin/audit-logs/export?from=${day}&to=${day}`, auditor);
    expectProblem(res, 422, 'export_too_large');
    expect(await recorded('audit.export')).toHaveLength(1);
    // Ids are numbers: pages stay in order across digit lengths (…, 100, 99, …).
    const first = await search(`from=${day}&to=${day}&limit=100`);
    const next = await search(`from=${day}&to=${day}&limit=100&cursor=${first.nextCursor}`);
    const ids = [...first.items, ...next.items].map((item) => BigInt(item.id));
    expect(ids).toHaveLength(200);
    expect(ids.every((id, index) => index === 0 || id === ids[index - 1]! - 1n)).toBe(true);
    const lowest = await search(`from=${day}&to=${day}&limit=100&cursor=${next.nextCursor}`);
    expect(BigInt(lowest.items[0]!.id)).toBe(ids[199]! - 1n);
    const across = await search(`from=${day}&to=${day}&limit=3&cursor=${encodeIdCursor('1001')}`);
    expect(across.items.map((item) => item.id)).toEqual(['1000', '999', '998']);
  });
});
