import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Service {
  id: string;
  version: number;
  code: string;
  division: string;
  name: string;
  description: string | null;
  isClinical: boolean;
  isActive: boolean;
  consultationModes: string[];
  defaultDurationMinutes: number | null;
  feePaise: number | null;
  bookableByParent: boolean;
  bookableForProspective: boolean;
  sortOrder: number;
  offeredBy: number;
  activeAssignments: number;
  readyForParentBooking: boolean;
}

const NIL = '00000000-0000-4000-8000-000000000000';

describe('Service catalogue (ADM-07, E6)', () => {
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

  const catalogue = async (query = '') =>
    ((await api.get(`/admin/services${query}`, admin)).body as { items: Service[] }).items;
  const byCode = async (code: string) => (await catalogue()).find((service) => service.code === code)!;
  const update = (service: Pick<Service, 'id' | 'version'>, body: Record<string, unknown>) =>
    api.patch(`/admin/services/${service.id}`, admin, body, { 'If-Match': `"${service.version}"` });
  const create = (body: Record<string, unknown>) => api.post('/admin/services', admin, body);
  const audit = async (action: string, entityId: string) =>
    (
      await t.db.query<{ details: Record<string, unknown> }>(
        'select details from audit_logs where action = $1 and entity_id = $2 order by id',
        [action, entityId],
      )
    ).rows.map((row) => row.details);

  const send = (method: 'get' | 'post' | 'patch', path: string, token?: string) =>
    method === 'get'
      ? api.get(path, token)
      : method === 'post'
        ? api.post(path, token, {})
        : api.patch(path, token, {});

  it.each([
    ['get', '/admin/services'],
    ['post', '/admin/services'],
    ['get', `/admin/services/${NIL}`],
    ['patch', `/admin/services/${NIL}`],
  ] as const)('%s %s needs services.manage', async (method, path) => {
    expectProblem(await send(method, path), 401, 'authentication_required');
    for (const subject of [
      subjects.frontDesk,
      subjects.superAdmin,
      subjects.clinicalDirector,
      subjects.speechTherapist,
      subjects.parentOne,
    ]) {
      expectProblem(await send(method, path, api.token(subject)), 403, 'forbidden');
    }
  });

  it('lists the catalogue as seeded: no fee is published and only synthetic dev values are set', async () => {
    const items = await catalogue();
    expect(items).toHaveLength(24);
    expect(items.every((service) => service.feePaise === null)).toBe(true);
    // The reference seed leaves every duration and booking flag empty (D5); the dev seed sets a
    // few synthetic durations and lets parents book speech therapy, for M05 to build on.
    const configured = items.filter((service) => service.defaultDurationMinutes !== null);
    expect(configured.map((service) => service.code).sort()).toEqual([
      'behaviour_therapy',
      'individual_counselling',
      'psychological_assessment',
      'speech_language_therapy',
    ]);
    expect(items.filter((service) => service.bookableByParent).map((service) => service.code)).toEqual([
      'speech_language_therapy',
    ]);
    expect(items.some((service) => service.bookableForProspective)).toBe(false);

    const programmes = items.filter((service) => !service.isClinical);
    expect(programmes.length).toBeGreaterThan(0);
    expect(
      programmes.every(
        (service) =>
          !service.bookableByParent &&
          service.defaultDurationMinutes === null &&
          !service.readyForParentBooking,
      ),
    ).toBe(true);

    const speech = items.find((service) => service.code === 'speech_language_therapy')!;
    expect(speech).toMatchObject({ isClinical: true, isActive: true, readyForParentBooking: true });
    expect(speech.offeredBy).toBeGreaterThanOrEqual(1);
    expect(speech.activeAssignments).toBeGreaterThanOrEqual(1);
  });

  it('filters by division, status and name or code', async () => {
    const memory = await catalogue('?division=psychology_memory_clinic');
    expect(memory.length).toBeGreaterThan(0);
    expect(memory.every((service) => service.division === 'psychology_memory_clinic')).toBe(true);
    expect((await catalogue('?q=SPEECH')).map((service) => service.code)).toContain(
      'speech_language_therapy',
    );
    expect((await catalogue('?q=behaviour_')).map((service) => service.code)).toEqual(['behaviour_therapy']);
    expect((await catalogue('?isActive=false')).length).toBe(0);
    expectProblem(await api.get('/admin/services?isActive=maybe', admin), 422, 'validation_failed');
    expectProblem(await api.get('/admin/services?division=elsewhere', admin), 422, 'validation_failed');
  });

  it('creates a service unconfigured and not bookable unless asked, and audits it', async () => {
    const res = await create({
      code: 'sample_group_session',
      division: 'child_development_centre',
      name: 'Sample Group Session',
      isClinical: true,
    });
    expect(res.status).toBe(201);
    expect(res.headers.etag).toBe('"1"');
    expect(res.body).toMatchObject({
      code: 'sample_group_session',
      isActive: true,
      consultationModes: ['in_person'],
      defaultDurationMinutes: null,
      feePaise: null,
      bookableByParent: false,
      bookableForProspective: false,
      readyForParentBooking: false,
      offeredBy: 0,
      activeAssignments: 0,
    });
    const created = res.body as Service;
    expect(await audit('service.create', created.id)).toEqual([
      { code: 'sample_group_session', isClinical: true, bookableByParent: false },
    ]);
    const fetched = await api.get(`/admin/services/${created.id}`, admin);
    expect(fetched.status).toBe(200);
    expect(fetched.headers.etag).toBe('"1"');
  });

  it('refuses duplicate codes and names', async () => {
    expectProblem(
      await create({
        code: 'speech_language_therapy',
        division: 'child_development_centre',
        name: 'Sample Speech',
        isClinical: true,
      }),
      409,
      'already_exists',
    );
    const res = await create({
      code: 'sample_speech_copy',
      division: 'child_development_centre',
      name: '  speech and LANGUAGE therapy ',
      isClinical: true,
    });
    expectProblem(res, 409, 'already_exists');
    expect((res.body as { errors: unknown[] }).errors).toEqual([
      { field: 'name', message: 'another service has this name' },
    ]);
  });

  it.each([
    ['a code with capitals', { code: 'Sample_Code' }],
    ['a fee in rupees with decimals', { feePaise: 499.5 }],
    ['a fee given as text', { feePaise: '50000' }],
    ['a negative fee', { feePaise: -1 }],
    ['a duration below five minutes', { defaultDurationMinutes: 4 }],
    ['an unknown consultation mode', { consultationModes: ['home_visit'] }],
    ['no consultation mode', { consultationModes: [] }],
    ['an unknown division', { division: 'elsewhere' }],
    ['an unknown field', { colour: 'black' }],
  ])('refuses %s', async (_case, change) => {
    const res = await create({
      code: 'sample_refused',
      division: 'child_development_centre',
      name: 'Sample Refused',
      isClinical: true,
      ...change,
    });
    expectProblem(res, 422, 'validation_failed');
  });

  it.each([
    [
      'parent booking without a duration',
      { isClinical: true, bookableByParent: true },
      'defaultDurationMinutes',
    ],
    [
      'parent booking of a programme',
      { isClinical: false, bookableByParent: true, defaultDurationMinutes: 30 },
      'bookableByParent',
    ],
    [
      'parent booking of an inactive service',
      { isClinical: true, isActive: false, bookableByParent: true, defaultDurationMinutes: 30 },
      'bookableByParent',
    ],
    [
      'booking for prospective patients without parent booking',
      { isClinical: true, bookableForProspective: true, defaultDurationMinutes: 30 },
      'bookableForProspective',
    ],
  ])('refuses %s at creation', async (_case, change, field) => {
    const res = await create({
      code: 'sample_unbookable',
      division: 'child_development_centre',
      name: 'Sample Unbookable',
      ...change,
    });
    expectProblem(res, 422, 'rule_violated');
    expect((res.body as { errors: Array<{ field: string }> }).errors.map((error) => error.field)).toContain(
      field,
    );
    expect((await catalogue('?q=sample_unbookable')).length).toBe(0);
  });

  it('configures a service step by step: a duration alone never turns booking on', async () => {
    let service = await byCode('sample_group_session');
    const path = `/admin/services/${service.id}`;
    expectProblem(await api.patch(path, admin, { feePaise: 100 }), 428, 'precondition_required');
    expectProblem(await update({ ...service, version: 9 }, { feePaise: 100 }), 412, 'precondition_failed');
    expectProblem(await update(service, {}), 422, 'validation_failed');
    expectProblem(await update(service, { code: 'sample_renamed' }), 422, 'validation_failed');
    expectProblem(await update(service, { isClinical: false }), 422, 'validation_failed');
    expectProblem(await update(service, { name: null }), 422, 'validation_failed');
    expectProblem(await update(service, { bookableByParent: true }), 422, 'rule_violated');

    let res = await update(service, {
      defaultDurationMinutes: 40,
      feePaise: 75_000,
      consultationModes: ['in_person', 'online'],
    });
    expect(res.status).toBe(200);
    expect(res.headers.etag).toBe('"2"');
    service = res.body as Service;
    expect(service).toMatchObject({
      defaultDurationMinutes: 40,
      feePaise: 75_000,
      bookableByParent: false,
      readyForParentBooking: true,
    });

    res = await update(service, { bookableByParent: true, bookableForProspective: true });
    expect(res.status).toBe(200);
    service = res.body as Service;
    expect(service).toMatchObject({ bookableByParent: true, bookableForProspective: true, version: 3 });

    // Turning it off or clearing the duration needs the booking flags off in the same change.
    expectProblem(await update(service, { isActive: false }), 422, 'rule_violated');
    expectProblem(await update(service, { defaultDurationMinutes: null }), 422, 'rule_violated');
    expectProblem(await update(service, { bookableByParent: false }), 422, 'rule_violated');
    res = await update(service, { isActive: false, bookableByParent: false, bookableForProspective: false });
    expect(res.status).toBe(200);
    service = res.body as Service;
    expect(service).toMatchObject({ isActive: false, bookableByParent: false, readyForParentBooking: false });

    // Reactivating keeps booking off until someone turns it on again.
    res = await update(service, { isActive: true, feePaise: null, description: 'Sample description.' });
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ isActive: true, bookableByParent: false, feePaise: null });
    expect(await audit('service.update', service.id)).toEqual([
      { fields: 'consultationModes,defaultDurationMinutes,feePaise' },
      { fields: 'bookableByParent,bookableForProspective' },
      { fields: 'bookableByParent,bookableForProspective,isActive' },
      { fields: 'description,feePaise,isActive' },
    ]);
  });

  it('refuses renaming to an existing name and answers 404 for an unknown service', async () => {
    const service = await byCode('sample_group_session');
    const res = await update(service, { name: 'SPEECH AND LANGUAGE THERAPY' });
    expectProblem(res, 409, 'already_exists');
    expectProblem(await update({ id: NIL, version: 1 }, { feePaise: 0 }), 404, 'not_found');
    expectProblem(await api.get(`/admin/services/${NIL}`, admin), 404, 'not_found');
    expectProblem(await api.get('/admin/services/not-a-uuid', admin), 400, 'bad_request');
  });

  it('takes a deactivated service out of the clinic information parents see', async () => {
    const clinicServices = async () =>
      (
        (await api.get('/clinic', api.token(subjects.parentOne))).body as {
          services: Array<{ code: string }>;
        }
      ).services.map((service) => service.code);
    expect(await clinicServices()).toContain('sample_group_session');
    const service = await byCode('sample_group_session');
    expect((await update(service, { isActive: false })).status).toBe(200);
    expect(await clinicServices()).not.toContain('sample_group_session');
  });

  it('keeps the booking rules in the database too', async () => {
    const error = await t.db
      .query("update services set default_duration_minutes = null where code = 'speech_language_therapy'")
      .then(
        () => null,
        (failure: { code?: string }) => failure.code,
      );
    expect(error).toBe('23514');
  });
});
