import { Api, expectProblem } from '../helpers/api';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

const OPEN_DAYS = [1, 2, 3, 4, 5, 6];

describe('Clinic information (GET /clinic)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;

  // Reference data only, as in production: the endpoint must not depend on synthetic records.
  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('answers without a sign-in, from the reference data and settings', async () => {
    const response = await api.get('/clinic');
    expect(response.status).toBe(200);
    expect(response.body).toEqual({
      name: 'CIMHANS – Child Development Center and Psychology Clinic',
      website: 'https://cimhans.com/',
      consultationModes: ['in_person', 'online'],
      languages: ['en', 'te', 'hi'],
      // D15: supplied for development, not yet confirmed by CIMHANS.
      detailsConfirmed: false,
      branches: [
        {
          code: 'nizampet',
          name: 'CIMHANS Nizampet',
          addressLines: [
            'Plot No. 20, AS Raju Nagar, High Tension Line Road',
            'Nizampet Main Road, Prashant Nagar Colony, Kukatpally',
          ],
          city: 'Hyderabad',
          state: 'Telangana',
          // Two official sources disagree (500072, 500085): no PIN code until CIMHANS confirms one.
          postalCode: null,
          countryCode: 'IN',
          phoneE164: '+919515690010',
          email: 'cognizance.guru@gmail.com',
          timezone: 'Asia/Kolkata',
          hours: OPEN_DAYS.map((weekday) => ({
            weekday,
            opensAt: '09:00',
            closesAt: weekday === 6 ? '16:00' : '18:00',
          })),
        },
      ],
      services: expect.any(Array) as unknown,
      support: {
        urgentHelp: [
          { label: 'National emergency number', phone: '112' },
          { label: 'Tele-MANAS national mental health helpline', phone: '14416' },
        ],
        messagingNotice:
          'Messages are answered during clinic hours. This app is not monitored for emergencies.',
        confirmed: false,
      },
    });
  });

  it('lists the services without durations, fees or booking flags (D5)', async () => {
    const { services } = (await api.get('/clinic')).body as {
      services: Array<Record<string, unknown>>;
    };
    // 16 clinical and assessment services plus the 8 programmes of reference seed 0003.
    expect(services).toHaveLength(24);
    expect(services.find((service) => service.code === 'internships')).toEqual({
      code: 'internships',
      division: 'training_internships',
      name: 'Internships',
      description: null,
    });
    expect(services[0]).toEqual({
      code: 'early_intervention',
      division: 'child_development_centre',
      name: 'Early Intervention (ages 0–6)',
      description: expect.any(String) as unknown,
    });
    for (const service of services) {
      expect(Object.keys(service).sort()).toEqual(['code', 'description', 'division', 'name']);
    }
  });

  it('follows the clinic’s changes: confirmation, inactive services and branches', async () => {
    await t.db.exec(`
      update system_settings set value = 'true' where key in ('clinic.details_confirmed', 'support.details_confirmed');
      update services set is_active = false where code = 'early_intervention';
      insert into clinic_branches (code, name, is_active) values ('sample-closed', 'Sample Closed Branch', false);
    `);
    const body = (await api.get('/clinic')).body as {
      detailsConfirmed: boolean;
      support: { confirmed: boolean };
      services: Array<{ code: string }>;
      branches: Array<{ code: string }>;
    };
    expect(body.detailsConfirmed).toBe(true);
    expect(body.support.confirmed).toBe(true);
    expect(body.services.map((service) => service.code)).not.toContain('early_intervention');
    expect(body.branches.map((branch) => branch.code)).toEqual(['nizampet']);
  });

  it('refuses to show a setting with the wrong shape, without revealing it', async () => {
    await t.db.exec(`update system_settings set value = '"112"' where key = 'support.urgent_help'`);
    const response = await api.get('/clinic');
    expectProblem(response, 500, 'internal_error');
    expect(JSON.stringify(response.body)).not.toContain('112');
    await t.db.exec(
      `update system_settings set value = '[{"label": "Sample help line", "phone": "not a number"}]'
        where key = 'support.urgent_help'`,
    );
    expectProblem(await api.get('/clinic'), 500, 'internal_error');
    await t.db.exec(
      `update system_settings set value = '[{"label": "Sample help line", "phone": "112"}]' where key = 'support.urgent_help'`,
    );
    expect((await api.get('/clinic')).status).toBe(200);

    // Each kind of value is checked: text, a closed list, a flag, a required notice.
    for (const [key, value] of [
      ['clinic.name', '42'],
      ['clinic.languages', '["en", "sample"]'],
      ['clinic.details_confirmed', '"yes"'],
      ['messaging.notice', '"  "'],
    ]) {
      const { rows } = await t.db.query<{ value: unknown }>(
        'select value from system_settings where key = $1',
        [key],
      );
      await t.db.query('update system_settings set value = $2::jsonb where key = $1', [key, value]);
      expectProblem(await api.get('/clinic'), 500, 'internal_error');
      await t.db.query('update system_settings set value = $2::jsonb where key = $1', [
        key,
        JSON.stringify(rows[0]?.value),
      ]);
    }
    expect((await api.get('/clinic')).status).toBe(200);
  });

  it('shows optional details as empty and unconfirmed ones as unconfirmed when they are missing', async () => {
    await t.db.exec(`delete from system_settings
                      where key in ('clinic.name', 'clinic.website', 'clinic.languages', 'clinic.details_confirmed')`);
    expect((await api.get('/clinic')).body).toMatchObject({
      name: null,
      website: null,
      languages: [],
      detailsConfirmed: false,
    });
  });
});
