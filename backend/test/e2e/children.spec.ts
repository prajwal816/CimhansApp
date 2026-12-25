import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { consentDocuments, employees, guardianLinks, patients, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface ChildItem {
  patientId: string;
  displayName: string;
  linkStatus: string;
  relationship: string;
  patientStatus: string | null;
  patientNumber: string | null;
}

/** Every key of a child profile; anything else would be a leak (PAR-04, COM-08). */
const PROFILE_FIELDS = [
  'branchName',
  'careTeam',
  'dateOfBirth',
  'displayName',
  'firstName',
  'isPrimary',
  'lastName',
  'otherGuardians',
  'patientId',
  'patientNumber',
  'permissions',
  'preferredLanguage',
  'preferredName',
  'relationship',
  'services',
  'status',
];

const registration = {
  firstName: 'Sample',
  lastName: 'Child Five',
  dateOfBirth: '2021-05-01',
  preferredLanguage: 'te',
  relationship: 'mother',
};

describe('Children of a parent (PAR-03, PAR-04, PAR-07)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let parentOne: string;
  let parentThree: string;
  let frontDesk: string;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    parentOne = api.token(subjects.parentOne);
    parentThree = api.token(subjects.parentThree);
    frontDesk = api.token(subjects.frontDesk);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  const items = async (token: string) =>
    ((await api.get('/parent/children', token)).body as { items: ChildItem[] }).items;

  describe('access', () => {
    it.each([
      ['get', '/parent/children'],
      ['post', '/parent/children'],
      ['get', `/parent/children/${patients.childOne}`],
      ['get', `/parent/children/${patients.childOne}/care-team`],
    ] as const)('%s %s is for parents only', async (method, path) => {
      const send = (token?: string) =>
        method === 'get' ? api.get(path, token) : api.post(path, token, registration);
      expectProblem(await send(), 401, 'authentication_required');
      for (const subject of [
        subjects.frontDesk,
        subjects.clinicAdmin,
        subjects.superAdmin,
        subjects.speechTherapist,
      ]) {
        expectProblem(await send(api.token(subject)), 403, 'forbidden');
      }
    });

    it('answers 400 for an id that is not a uuid', async () => {
      expectProblem(await api.get('/parent/children/not-a-uuid', parentOne), 400, 'bad_request');
    });
  });

  describe('the list', () => {
    it('shows verified children with their status and number', async () => {
      const list = await items(parentOne);
      expect(list).toEqual([
        {
          patientId: patients.childOne,
          displayName: 'Sample Child One',
          linkStatus: 'verified',
          relationship: 'mother',
          requestedAt: expect.any(String) as unknown,
          patientStatus: 'active',
          patientNumber: expect.stringMatching(/^CIM-\d{4}-\d{6,}$/) as unknown,
        },
      ]);
      expect((await items(parentThree)).map((child) => child.patientId)).toEqual([
        patients.childThree,
        patients.childFour,
      ]);
    });

    it('shows a pending registration by name and status only', async () => {
      await t.db.query(
        `insert into consent_records (user_id, consent_document_id, decision, method)
         values ($1, $2, 'granted', 'in_app'), ($1, $3, 'granted', 'in_app')`,
        [users.parentTwo, consentDocuments.privacyNotice, consentDocuments.terms],
      );
      expect(await items(api.token(subjects.parentTwo))).toEqual([
        {
          patientId: patients.childTwo,
          displayName: 'Sample Child Two',
          linkStatus: 'pending',
          relationship: 'father',
          requestedAt: expect.any(String) as unknown,
          patientStatus: null,
          patientNumber: null,
        },
      ]);
    });

    it('is empty for a parent without children', async () => {
      await t.db.query(
        `insert into users (id, auth_subject, account_type, email, email_verified_at, full_name, status)
         values ('00000000-0001-4000-8000-0000000000a1', 'sample-new-parent', 'parent',
                 'sample.new.parent@example.com', now(), 'Sample New Parent', 'active')`,
      );
      await t.db.query(
        `insert into parent_profiles (user_id) values ('00000000-0001-4000-8000-0000000000a1')`,
      );
      await t.db.query(
        `insert into user_roles (user_id, role_id)
         select '00000000-0001-4000-8000-0000000000a1', id from roles where key = 'parent'`,
      );
      await t.db.query(
        `insert into consent_records (user_id, consent_document_id, decision, method)
         values ('00000000-0001-4000-8000-0000000000a1', $1, 'granted', 'in_app'),
                ('00000000-0001-4000-8000-0000000000a1', $2, 'granted', 'in_app')`,
        [consentDocuments.privacyNotice, consentDocuments.terms],
      );
      expect((await api.get('/parent/children', api.token('sample-new-parent'))).body).toEqual({ items: [] });
    });
  });

  describe('registration', () => {
    let registered: string;

    it('creates a prospective patient and a pending link in one transaction', async () => {
      const response = await api.post('/parent/children', parentOne, registration);
      expect(response.status).toBe(201);
      expect(response.body).toEqual({
        patientId: expect.any(String) as unknown,
        displayName: 'Sample Child Five',
        linkStatus: 'pending',
        relationship: 'mother',
        requestedAt: expect.any(String) as unknown,
        patientStatus: null,
        patientNumber: null,
      });
      registered = (response.body as ChildItem).patientId;
      const { rows } = await t.db.query<{
        status: string;
        patient_number: string | null;
        preferred_language: string;
        registered_by_user_id: string;
        verification_status: string;
        relationship: string;
      }>(
        `select p.status, p.patient_number, p.preferred_language, p.registered_by_user_id,
                gr.verification_status, gr.relationship
           from patient_profiles p join guardian_relationships gr on gr.patient_id = p.id
          where p.id = $1`,
        [registered],
      );
      expect(rows).toEqual([
        {
          status: 'prospective',
          patient_number: null,
          preferred_language: 'te',
          registered_by_user_id: users.parentOne,
          verification_status: 'pending',
          relationship: 'mother',
        },
      ]);
      const audit = await t.db.query<{
        action: string;
        entity_type: string;
        patient_id: string;
        details: unknown;
      }>(
        `select action, entity_type, patient_id, details from audit_logs where patient_id = $1 order by id`,
        [registered],
      );
      expect(audit.rows).toEqual([
        {
          action: 'child.register',
          entity_type: 'guardian_link',
          patient_id: registered,
          details: { relationship: 'mother' },
        },
      ]);
      expect((await items(parentOne)).map((child) => [child.patientId, child.linkStatus])).toEqual([
        [patients.childOne, 'verified'],
        [registered, 'pending'],
      ]);
    });

    it('shows nothing more about a pending child (404, audited)', async () => {
      for (const path of [`/parent/children/${registered}`, `/parent/children/${registered}/care-team`]) {
        expectProblem(await api.get(path, parentOne), 404, 'not_found');
      }
      const denied = await t.db.query<{ action: string }>(
        `select action from audit_logs where patient_id = $1 and outcome = 'denied' and actor_user_id = $2 order by id`,
        [registered, users.parentOne],
      );
      expect(denied.rows.map((row) => row.action)).toEqual(['child.read', 'care_team.view']);
    });

    it('refuses the same child twice from the same parent, whatever the spelling', async () => {
      expectProblem(
        await api.post('/parent/children', parentOne, {
          ...registration,
          firstName: '  sAMPLE ',
          lastName: 'Other',
        }),
        409,
        'already_exists',
      );
      // Two submissions at once (a double tap): exactly one is accepted.
      const twin = { ...registration, dateOfBirth: '2022-02-02' };
      const results = await Promise.all([
        api.post('/parent/children', parentOne, twin),
        api.post('/parent/children', parentOne, twin),
      ]);
      expect(results.map((result) => result.status).sort()).toEqual([201, 409]);
    });

    it('never consults other families: another parent registers the same details', async () => {
      const response = await api.post('/parent/children', parentThree, registration);
      expect(response.status).toBe(201);
      const other = (response.body as ChildItem).patientId;
      expect(other).not.toBe(registered);
      expect((await items(parentOne)).map((child) => child.patientId)).not.toContain(other);
      expect((await items(parentThree)).map((child) => child.patientId)).not.toContain(registered);
    });

    it.each([
      [{ ...registration, dateOfBirth: '2999-01-01' }, 'dateOfBirth'],
      [{ ...registration, dateOfBirth: '1899-12-31' }, 'dateOfBirth'],
      [{ ...registration, dateOfBirth: '2021-02-30' }, 'dateOfBirth'],
      [{ ...registration, firstName: '   ' }, 'firstName'],
      [{ ...registration, firstName: 'x'.repeat(81) }, 'firstName'],
      [{ ...registration, preferredLanguage: 'fr' }, 'preferredLanguage'],
      [{ ...registration, relationship: 'neighbour' }, 'relationship'],
      [{ ...registration, diagnosis: 'anything' }, 'diagnosis'],
    ])('refuses invalid registrations (%#)', async (body, field) => {
      const response = await api.post('/parent/children', parentOne, body);
      expectProblem(response, 422, 'validation_failed');
      expect(
        (response.body as { errors: Array<{ field: string }> }).errors.map((error) => error.field),
      ).toContain(field);
      expect(JSON.stringify(response.body)).not.toContain('anything');
    });

    it('refuses an unknown branch', async () => {
      expectProblem(
        await api.post('/parent/children', parentOne, {
          ...registration,
          firstName: 'Branch',
          branchCode: 'nowhere',
        }),
        422,
        'invalid_reference',
      );
    });

    it('explains a rejected registration and allows a corrected one', async () => {
      const link = await t.db.query<{ id: string }>(
        'select id from guardian_relationships where patient_id = $1',
        [registered],
      );
      expect(
        (
          await api.post(`/admin/guardian-links/${link.rows[0]!.id}/reject`, frontDesk, {
            reason: 'Documents did not match.',
          })
        ).status,
      ).toBe(200);
      const rejected = (await items(parentOne)).find((child) => child.patientId === registered);
      expect(rejected).toMatchObject({ linkStatus: 'rejected', patientStatus: null, patientNumber: null });
      // The reason is the clinic's internal note: the parent sees the status only.
      expect(JSON.stringify(await items(parentOne))).not.toContain('Documents did not match');
      expect((await api.post('/parent/children', parentOne, registration)).status).toBe(201);
    });
  });

  describe('a verified child', () => {
    it('shows the authorised details, care team and services, without contact details', async () => {
      const response = await api.get(`/parent/children/${patients.childOne}`, parentOne);
      expect(response.status).toBe(200);
      const body = response.body as Record<string, unknown>;
      expect(Object.keys(body).sort()).toEqual(PROFILE_FIELDS);
      expect(body).toMatchObject({
        patientId: patients.childOne,
        displayName: 'Sample Child One',
        firstName: 'Sample',
        lastName: 'Child One',
        preferredName: null,
        preferredLanguage: 'en',
        status: 'active',
        relationship: 'mother',
        isPrimary: true,
        permissions: {
          canBook: true,
          canViewClinicalReports: true,
          canMessage: true,
          canManageBilling: true,
        },
        services: [{ code: 'speech_language_therapy', name: 'Speech and Language Therapy' }],
        careTeam: [
          {
            name: 'Sample Speech Therapist',
            designation: expect.any(String) as unknown,
            role: 'primary',
            service: { code: 'speech_language_therapy', name: 'Speech and Language Therapy' },
            directoryId: employees.speechTherapist,
          },
        ],
        otherGuardians: [],
      });
      const text = JSON.stringify(body);
      for (const leak of ['@example.com', 'DEV-00', 'workEmail', 'workPhone', 'employeeCode', 'userId']) {
        expect(text).not.toContain(leak);
      }
    });

    it('lists the care team on its own', async () => {
      expect((await api.get(`/parent/children/${patients.childThree}/care-team`, parentThree)).body).toEqual({
        items: [
          expect.objectContaining({
            name: 'Sample Trainee Therapist',
            role: 'primary',
            service: { code: 'behaviour_therapy', name: expect.any(String) as unknown },
          }),
        ],
      });
      expect((await api.get(`/parent/children/${patients.childFour}/care-team`, parentThree)).body).toEqual({
        items: [],
      });
    });

    it("refuses another family's child like one that does not exist (404, audited)", async () => {
      for (const path of [
        `/parent/children/${patients.childOne}`,
        `/parent/children/${patients.childOne}/care-team`,
      ]) {
        expectProblem(await api.get(path, parentThree), 404, 'not_found');
      }
      expectProblem(
        await api.get('/parent/children/00000000-0000-4000-8000-000000000000', parentThree),
        404,
        'not_found',
      );
      const denied = await t.db.query<{ count: number }>(
        `select count(*)::int as count from audit_logs
          where patient_id = $1 and actor_user_id = $2 and outcome = 'denied'`,
        [patients.childOne, users.parentThree],
      );
      expect(denied.rows[0]!.count).toBe(2);
    });

    it('follows the link: an expired link shows nothing', async () => {
      await t.db.query(
        `update guardian_relationships set valid_from = clinic_today() - 30, valid_until = clinic_today() - 1
          where id = $1`,
        [guardianLinks.childFourParentThree],
      );
      expectProblem(await api.get(`/parent/children/${patients.childFour}`, parentThree), 404, 'not_found');
      expect((await items(parentThree)).map((child) => child.patientId)).not.toContain(patients.childFour);
    });
  });
});
