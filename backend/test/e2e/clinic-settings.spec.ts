import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Branch {
  id: string;
  version: number;
  code: string;
  name: string;
  postalCode: string | null;
  phoneE164: string | null;
  email: string | null;
  isActive: boolean;
  hours: Array<{ weekday: number; opensAt: string; closesAt: string }>;
}

interface Settings {
  name: string | null;
  website: string | null;
  consultationModes: string[];
  languages: string[];
  detailsConfirmed: boolean;
  supportDetailsConfirmed: boolean;
  branches: Branch[];
}

interface Holiday {
  id: string;
  date: string;
  name: string;
  branchCode: string | null;
}

const NIL = '00000000-0000-4000-8000-000000000000';
const SEEDED_HOURS = [1, 2, 3, 4, 5, 6].map((weekday) => ({
  weekday,
  opensAt: '09:00',
  closesAt: weekday === 6 ? '16:00' : '18:00',
}));

describe('Clinic settings (ADM-15)', () => {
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

  const settings = async () => (await api.get('/admin/clinic-settings', admin)).body as Settings;
  const nizampet = async () => (await settings()).branches.find((branch) => branch.code === 'nizampet')!;
  const publicClinic = async () =>
    (await api.get('/clinic')).body as {
      name: string;
      website: string | null;
      languages: string[];
      detailsConfirmed: boolean;
      branches: Array<{ code: string; phoneE164: string | null; hours: Branch['hours'] }>;
    };
  const day = async (offset: number) =>
    (await t.db.query<{ date: string }>('select (clinic_today() + $1::int)::text as date', [offset])).rows[0]!
      .date;
  const audit = async (action: string) =>
    (
      await t.db.query<{ entity_id: string | null; details: Record<string, unknown> }>(
        'select entity_id, details from audit_logs where action = $1 order by id',
        [action],
      )
    ).rows;
  const storedSetting = async (key: string) =>
    (
      await t.db.query<{ value: unknown }>(
        'select value from system_settings where key = $1 and branch_id is null',
        [key],
      )
    ).rows[0]?.value;

  const send = (method: 'get' | 'post' | 'patch' | 'put' | 'delete', path: string, token?: string) => {
    switch (method) {
      case 'get':
        return api.get(path, token);
      case 'post':
        return api.post(path, token, {});
      case 'patch':
        return api.patch(path, token, {});
      case 'put':
        return api.put(path, token, {});
      case 'delete':
        return api.delete(path, token);
    }
  };

  it.each([
    ['get', '/admin/clinic-settings'],
    ['patch', '/admin/clinic-settings'],
    ['patch', `/admin/branches/${NIL}`],
    ['put', `/admin/branches/${NIL}/hours`],
    ['get', '/admin/holidays'],
    ['post', '/admin/holidays'],
    ['delete', `/admin/holidays/${NIL}`],
  ] as const)('%s %s needs settings.manage', async (method, path) => {
    expectProblem(await send(method, path), 401, 'authentication_required');
    for (const subject of [
      subjects.frontDesk,
      subjects.clinicalDirector,
      subjects.speechTherapist,
      subjects.parentOne,
    ]) {
      expectProblem(await send(method, path, api.token(subject)), 403, 'forbidden');
    }
  });

  it('shows the settings as seeded, unconfirmed, to clinic and super admins', async () => {
    const seeded = await settings();
    expect(seeded).toMatchObject({
      name: 'CIMHANS – Child Development Center and Psychology Clinic',
      website: 'https://cimhans.com/',
      consultationModes: ['in_person', 'online'],
      languages: ['en', 'te', 'hi'],
      detailsConfirmed: false,
      supportDetailsConfirmed: false,
    });
    expect(seeded.branches).toHaveLength(1);
    expect(seeded.branches[0]).toMatchObject({
      code: 'nizampet',
      postalCode: null,
      isActive: true,
      hours: SEEDED_HOURS,
    });
    expect((await api.get('/admin/clinic-settings', api.token(subjects.superAdmin))).status).toBe(200);
  });

  it('edits the clinic details without confirming them', async () => {
    const res = await api.patch('/admin/clinic-settings', admin, {
      name: '  Sample Clinic Name  ',
      website: null,
      languages: ['en', 'te'],
    });
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({
      name: 'Sample Clinic Name',
      website: null,
      languages: ['en', 'te'],
      consultationModes: ['in_person', 'online'],
      detailsConfirmed: false,
      supportDetailsConfirmed: false,
    });
    expect(await storedSetting('clinic.details_confirmed')).toBe(false);
    expect(await storedSetting('support.details_confirmed')).toBe(false);
    expect(await publicClinic()).toMatchObject({
      name: 'Sample Clinic Name',
      website: null,
      languages: ['en', 'te'],
      detailsConfirmed: false,
    });
    expect((await audit('settings.update')).map((row) => row.details)).toEqual([
      { keys: 'clinic.name,clinic.website,clinic.languages' },
    ]);

    const restored = await api.patch('/admin/clinic-settings', admin, {
      name: 'CIMHANS – Child Development Center and Psychology Clinic',
      website: 'https://cimhans.com/',
      languages: ['en', 'te', 'hi'],
    });
    expect(restored.status).toBe(200);
  });

  it.each([
    ['nothing to change', {}],
    ['a website without https', { website: 'http://example.com/' }],
    ['no language', { languages: [] }],
    ['an unknown language', { languages: ['en', 'fr'] }],
    ['a repeated consultation mode', { consultationModes: ['online', 'online'] }],
    ['an empty name', { name: null }],
    ['confirming the details', { detailsConfirmed: true }],
    ['the staff idle lock', { staffIdleLockMinutes: 15 }],
  ])('refuses %s', async (_case, body) => {
    expectProblem(await api.patch('/admin/clinic-settings', admin, body), 422, 'validation_failed');
  });

  it('edits a branch with If-Match and keeps the clinic with an active branch', async () => {
    let branch = await nizampet();
    const path = `/admin/branches/${branch.id}`;
    const current = { 'If-Match': `"${branch.version}"` };
    expectProblem(
      await api.patch(path, admin, { email: 'sample.branch@example.com' }),
      428,
      'precondition_required',
    );
    expectProblem(
      await api.patch(
        path,
        admin,
        { email: 'sample.branch@example.com' },
        { 'If-Match': `"${branch.version + 10}"` },
      ),
      412,
      'precondition_failed',
    );
    for (const body of [
      { postalCode: '5000' },
      { phoneE164: '040 1234' },
      { email: 'not-an-email' },
      { name: null },
      { code: 'elsewhere' },
      {},
    ]) {
      expectProblem(await api.patch(path, admin, body, current), 422, 'validation_failed');
    }
    expectProblem(await api.patch(path, admin, { isActive: false }, current), 409, 'conflict');

    const res = await api.patch(
      path,
      admin,
      {
        phoneE164: '+910000000000',
        email: 'sample.branch@example.com',
        postalCode: '500000',
        addressLine2: null,
      },
      current,
    );
    expect(res.status).toBe(200);
    expect(res.headers.etag).toBe(`"${branch.version + 1}"`);
    const before = branch.version;
    branch = res.body as Branch;
    expect(branch).toMatchObject({ phoneE164: '+910000000000', postalCode: '500000', version: before + 1 });
    expect((await publicClinic()).branches[0]!.phoneE164).toBe('+910000000000');
    expect((await audit('branch.update')).map((row) => row.details)).toEqual([
      { fields: 'addressLine2,email,phoneE164,postalCode' },
    ]);
    expectProblem(
      await api.patch(`/admin/branches/${NIL}`, admin, { name: 'Sample' }, { 'If-Match': '"1"' }),
      404,
      'not_found',
    );

    // With a second active branch, either one may be closed.
    await t.db.query(
      "insert into clinic_branches (code, name, city, state) values ('sample-second', 'Sample Second Branch', 'Hyderabad', 'Telangana')",
    );
    const second = (await settings()).branches.find((row) => row.code === 'sample-second')!;
    const closed = await api.patch(
      `/admin/branches/${second.id}`,
      admin,
      { isActive: false },
      { 'If-Match': '"1"' },
    );
    expect(closed.status).toBe(200);
    expect(closed.body).toMatchObject({ isActive: false, hours: [] });
    expect((await settings()).branches.map((row) => row.code)).toEqual(['nizampet', 'sample-second']);
    expect((await publicClinic()).branches.map((row) => row.code)).toEqual(['nizampet']);
    expectProblem(
      await api.patch(path, admin, { isActive: false }, { 'If-Match': `"${branch.version}"` }),
      409,
      'conflict',
    );
  });

  it('replaces the opening hours of a branch', async () => {
    const branch = await nizampet();
    const path = `/admin/branches/${branch.id}/hours`;
    for (const hours of [
      [{ weekday: 1, opensAt: '09:00', closesAt: '09:00' }],
      [{ weekday: 1, opensAt: '18:00', closesAt: '09:00' }],
      [
        { weekday: 2, opensAt: '09:00', closesAt: '12:00' },
        { weekday: 2, opensAt: '13:00', closesAt: '17:00' },
      ],
      [{ weekday: 8, opensAt: '09:00', closesAt: '12:00' }],
      [{ weekday: 1, opensAt: '24:00', closesAt: '25:00' }],
      [{ weekday: 1, opensAt: '9:00', closesAt: '12:00' }],
    ]) {
      expectProblem(await api.put(path, admin, { hours }), 422, 'validation_failed');
    }
    expectProblem(await api.put(path, admin, {}), 422, 'validation_failed');
    expectProblem(await api.put(`/admin/branches/${NIL}/hours`, admin, { hours: [] }), 404, 'not_found');

    const changed = [
      { weekday: 6, opensAt: '10:00', closesAt: '14:00' },
      { weekday: 1, opensAt: '08:30', closesAt: '17:30' },
    ];
    const res = await api.put(path, admin, { hours: changed });
    expect(res.status).toBe(200);
    expect((res.body as Branch).hours).toEqual([changed[1], changed[0]]);
    expect((res.body as Branch).version).toBe(branch.version);
    expect((await publicClinic()).branches[0]!.hours).toEqual([changed[1], changed[0]]);
    expect((await audit('branch_hours.update')).map((row) => [row.entity_id, row.details])).toEqual([
      [branch.id, { openDays: 2 }],
    ]);

    const restored = await api.put(path, admin, { hours: SEEDED_HOURS });
    expect((restored.body as Branch).hours).toEqual(SEEDED_HOURS);
  });

  it('adds, lists and removes holidays; past ones are kept', async () => {
    const inAWeek = await day(7);
    const inAMonth = await day(30);
    const yesterday = await day(-1);

    expectProblem(await api.get('/admin/holidays?from=2026-02-30', admin), 422, 'validation_failed');
    expectProblem(
      await api.get(`/admin/holidays?from=${inAMonth}&to=${inAWeek}`, admin),
      422,
      'validation_failed',
    );
    expectProblem(await api.get('/admin/holidays?branchCode=nowhere', admin), 422, 'invalid_reference');

    const everywhere = await api.post('/admin/holidays', admin, {
      date: inAWeek,
      name: 'Sample Clinic Holiday',
    });
    expect(everywhere.status).toBe(201);
    expect(everywhere.body).toMatchObject({ date: inAWeek, name: 'Sample Clinic Holiday', branchCode: null });
    const local = await api.post('/admin/holidays', admin, {
      date: inAMonth,
      name: 'Sample Branch Holiday',
      branchCode: 'nizampet',
    });
    expect(local.status).toBe(201);
    expect(local.body).toMatchObject({ branchCode: 'nizampet' });

    expectProblem(
      await api.post('/admin/holidays', admin, { date: inAWeek, name: 'Sample Again' }),
      409,
      'already_exists',
    );
    expectProblem(
      await api.post('/admin/holidays', admin, { date: yesterday, name: 'Sample Past' }),
      422,
      'validation_failed',
    );
    expectProblem(
      await api.post('/admin/holidays', admin, {
        date: inAMonth,
        name: 'Sample Closed',
        branchCode: 'sample-second',
      }),
      422,
      'invalid_reference',
    );
    expectProblem(
      await api.post('/admin/holidays', admin, { date: inAMonth, name: 'X' }),
      422,
      'validation_failed',
    );

    const list = async (query = '') =>
      ((await api.get(`/admin/holidays${query}`, admin)).body as { items: Holiday[] }).items.map(
        (holiday) => holiday.name,
      );
    expect(await list()).toEqual(['Sample Clinic Holiday', 'Sample Branch Holiday']);
    expect(await list(`?to=${inAWeek}`)).toEqual(['Sample Clinic Holiday']);
    expect(await list('?branchCode=sample-second')).toEqual(['Sample Clinic Holiday']);
    expect(await list('?branchCode=nizampet')).toEqual(['Sample Clinic Holiday', 'Sample Branch Holiday']);

    const removed = (everywhere.body as Holiday).id;
    const res = await api.delete(`/admin/holidays/${removed}`, admin);
    expect(res.status).toBe(204);
    expectProblem(await api.delete(`/admin/holidays/${removed}`, admin), 404, 'not_found');
    expect(await list()).toEqual(['Sample Branch Holiday']);

    const { rows } = await t.db.query<{ id: string }>(
      "insert into clinic_holidays (holiday_date, name) values (clinic_today() - 3, 'Sample Past Holiday') returning id",
    );
    expectProblem(await api.delete(`/admin/holidays/${rows[0]!.id}`, admin), 409, 'conflict');
    expect(await list(`?from=${await day(-10)}`)).toEqual(['Sample Past Holiday', 'Sample Branch Holiday']);

    expect((await audit('holiday.create')).map((row) => row.details)).toEqual([
      { date: inAWeek, branchCode: null },
      { date: inAMonth, branchCode: 'nizampet' },
    ]);
    expect(await audit('holiday.delete')).toEqual([{ entity_id: removed, details: { date: inAWeek } }]);
  });
});
