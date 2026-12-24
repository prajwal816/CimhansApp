import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { assignments, guardianLinks, patients, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Patient {
  id: string;
  version: number;
  patientNumber: string | null;
  displayName: string;
  lastName: string | null;
  status: string;
  isMinor: boolean;
  guardians: { verified: number; pending: number };
  activeAssignments: number;
  registeredBy: { userId: string; name: string };
  activatedBy: { userId: string; name: string } | null;
  guardianLinks: Array<{ id: string; status: string; parent: { userId: string; email: string } }>;
  assignments: Array<{ id: string; therapistName: string; service: { code: string } | null }>;
}

/** Every key of the administrative record: demographics and statuses, nothing clinical (E8). */
const PATIENT_FIELDS = [
  'activatedAt',
  'activatedBy',
  'activeAssignments',
  'assignments',
  'branchCode',
  'branchName',
  'createdAt',
  'dateOfBirth',
  'displayName',
  'firstName',
  'guardianLinks',
  'guardians',
  'id',
  'isMinor',
  'lastName',
  'patientNumber',
  'preferredLanguage',
  'preferredName',
  'registeredBy',
  'status',
  'version',
];

describe('Administrative patient records (ADM-02)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let frontDesk: string;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    frontDesk = api.token(subjects.frontDesk);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  const create = async (body: Record<string, unknown>) => {
    const response = await api.post('/admin/patients', frontDesk, {
      firstName: 'Sample',
      preferredLanguage: 'en',
      ...body,
    });
    expect(response.status).toBe(201);
    return response.body as Patient;
  };
  const act = (id: string, action: string) => api.post(`/admin/patients/${id}/${action}`, frontDesk);
  const auditActions = async (patientId: string) =>
    (
      await t.db.query<{ action: string }>(
        `select action from audit_logs where patient_id = $1 and outcome = 'success' order by id`,
        [patientId],
      )
    ).rows.map((row) => row.action);

  describe('access', () => {
    it.each([
      ['get', '/admin/patients'],
      ['get', `/admin/patients/${patients.childOne}`],
    ] as const)('%s %s needs patients.view_admin', async (method, path) => {
      expectProblem(await api[method](path), 401, 'authentication_required');
      for (const subject of [
        subjects.superAdmin,
        subjects.speechTherapist,
        subjects.clinicalDirector,
        subjects.parentOne,
      ]) {
        expectProblem(await api[method](path, api.token(subject)), 403, 'forbidden');
      }
      expect((await api[method](path, api.token(subjects.clinicAdmin))).status).toBe(200);
    });

    it.each([
      '/admin/patients',
      `/admin/patients/${patients.childTwo}/activate`,
      `/admin/patients/${patients.childTwo}/archive`,
      `/admin/patients/${patients.childTwo}/guardian-links`,
    ])('POST %s is refused without the permission', async (path) => {
      expectProblem(await api.post(path), 401, 'authentication_required');
      for (const subject of [subjects.superAdmin, subjects.speechTherapist, subjects.parentOne]) {
        expectProblem(await api.post(path, api.token(subject), {}), 403, 'forbidden');
      }
    });
  });

  describe('list and record', () => {
    it('lists patients by name with counts, filters and pages', async () => {
      const all = (await api.get('/admin/patients', frontDesk)).body as {
        items: Patient[];
        nextCursor: string | null;
      };
      expect(all.items.map((patient) => patient.displayName)).toEqual([
        'Sample Child Four',
        'Sample Child One',
        'Sample Child Three',
        'Sample Child Two',
      ]);
      expect(all.items.find((patient) => patient.id === patients.childOne)).toMatchObject({
        status: 'active',
        isMinor: true,
        guardians: { verified: 1, pending: 0 },
        activeAssignments: 1,
      });
      expect(all.items.find((patient) => patient.id === patients.childTwo)).toMatchObject({
        status: 'prospective',
        patientNumber: null,
        guardians: { verified: 0, pending: 1 },
      });

      const first = (await api.get('/admin/patients?limit=3', frontDesk)).body as {
        items: Patient[];
        nextCursor: string;
      };
      expect(first.items).toHaveLength(3);
      const second = (await api.get(`/admin/patients?limit=3&cursor=${first.nextCursor}`, frontDesk))
        .body as {
        items: Patient[];
        nextCursor: string | null;
      };
      expect(second.items.map((patient) => patient.displayName)).toEqual(['Sample Child Two']);
      expect(second.nextCursor).toBeNull();

      const byStatus = (await api.get('/admin/patients?status=prospective', frontDesk)).body as {
        items: Patient[];
      };
      expect(byStatus.items.map((patient) => patient.id)).toEqual([patients.childTwo]);
      const byName = (await api.get('/admin/patients?q=child%20thr', frontDesk)).body as { items: Patient[] };
      expect(byName.items.map((patient) => patient.id)).toEqual([patients.childThree]);
      const number = all.items.find((patient) => patient.id === patients.childFour)!.patientNumber!;
      const byNumber = (await api.get(`/admin/patients?q=${number}`, frontDesk)).body as { items: Patient[] };
      expect(byNumber.items.map((patient) => patient.id)).toEqual([patients.childFour]);
      expect(
        ((await api.get('/admin/patients?q=%25', frontDesk)).body as { items: Patient[] }).items,
      ).toEqual([]);
      expect(
        ((await api.get('/admin/patients?branchCode=nowhere', frontDesk)).body as { items: Patient[] }).items,
      ).toEqual([]);

      expectProblem(await api.get('/admin/patients?status=deleted', frontDesk), 422, 'validation_failed');
      expectProblem(await api.get('/admin/patients?cursor=bogus', frontDesk), 400, 'bad_request');
    });

    it('shows the record with guardians and assignments, nothing clinical, with its version', async () => {
      const response = await api.get(`/admin/patients/${patients.childOne}`, frontDesk);
      expect(response.status).toBe(200);
      const body = response.body as Patient;
      expect(response.headers.etag).toBe(`"${body.version}"`);
      expect(Object.keys(body).sort()).toEqual(PATIENT_FIELDS);
      expect(body).toMatchObject({
        registeredBy: { userId: users.parentOne, name: 'Sample Parent One' },
        activatedBy: { userId: users.frontDesk, name: 'Sample Front Desk' },
        guardianLinks: [
          {
            id: guardianLinks.childOneParentOne,
            status: 'verified',
            parent: { userId: users.parentOne, email: 'parent.one@example.com' },
          },
        ],
        assignments: [
          {
            id: assignments.childOneSpeech,
            therapistName: 'Sample Speech Therapist',
            service: { code: 'speech_language_therapy' },
          },
        ],
      });
      expectProblem(
        await api.get('/admin/patients/00000000-0000-4000-8000-000000000000', frontDesk),
        404,
        'not_found',
      );
    });
  });

  describe('registration and changes', () => {
    it('registers a prospective patient and edits it with If-Match', async () => {
      const response = await api.post('/admin/patients', frontDesk, {
        firstName: 'Sample',
        lastName: 'Walk In',
        dateOfBirth: '2020-03-04',
        preferredLanguage: 'hi',
      });
      expect(response.status).toBe(201);
      expect(response.headers.etag).toBe('"1"');
      const created = response.body as Patient;
      expect(created).toMatchObject({
        status: 'prospective',
        patientNumber: null,
        isMinor: true,
        registeredBy: { userId: users.frontDesk },
        activatedBy: null,
        guardianLinks: [],
      });
      const path = `/admin/patients/${created.id}`;
      expectProblem(await api.patch(path, frontDesk, { lastName: 'Walk-In' }), 428, 'precondition_required');
      expectProblem(
        await api.patch(path, frontDesk, { lastName: 'Walk-In' }, { 'If-Match': '"9"' }),
        412,
        'precondition_failed',
      );
      const updated = await api.patch(
        path,
        frontDesk,
        { lastName: null, preferredName: 'Walky' },
        { 'If-Match': '"1"' },
      );
      expect(updated.status).toBe(200);
      expect(updated.headers.etag).toBe('"2"');
      expect(updated.body).toMatchObject({ lastName: null, displayName: 'Walky', version: 2 });
      for (const body of [
        {},
        { firstName: null },
        { dateOfBirth: '2999-01-01' },
        { preferredLanguage: 'fr' },
      ]) {
        expectProblem(
          await api.patch(path, frontDesk, body, { 'If-Match': '"2"' }),
          422,
          'validation_failed',
        );
      }
      expectProblem(
        await api.patch(path, frontDesk, { branchCode: 'nowhere' }, { 'If-Match': '"2"' }),
        422,
        'invalid_reference',
      );
      expect(await auditActions(created.id)).toEqual(['patient.create', 'patient.update']);
    });

    it('refuses a date of birth in the future', async () => {
      expectProblem(
        await api.post('/admin/patients', frontDesk, {
          firstName: 'Sample',
          dateOfBirth: '2999-01-01',
          preferredLanguage: 'en',
        }),
        422,
        'validation_failed',
      );
    });
  });

  describe('lifecycle', () => {
    it('activates a minor only with a verified guardian', async () => {
      const minor = await create({ lastName: 'Minor', dateOfBirth: '2019-01-01' });
      expectProblem(await act(minor.id, 'activate'), 409, 'verified_guardian_required');
      expectProblem(await act(patients.childTwo, 'activate'), 409, 'verified_guardian_required');
    });

    it('assigns distinct patient numbers to concurrent activations', async () => {
      const adults = await Promise.all(
        ['Adult A', 'Adult B', 'Adult C'].map((lastName) => create({ lastName, dateOfBirth: '1990-01-01' })),
      );
      const activated = await Promise.all(adults.map((adult) => act(adult.id, 'activate')));
      expect(activated.map((response) => response.status)).toEqual([200, 200, 200]);
      const numbers = activated.map((response) => (response.body as Patient).patientNumber);
      expect(new Set(numbers).size).toBe(3);
      for (const number of numbers) {
        expect(number).toMatch(/^CIM-\d{4}-\d{6,}$/);
      }
      expect(activated[0]!.body).toMatchObject({
        status: 'active',
        activatedBy: { userId: users.frontDesk },
      });
      expectProblem(await act(adults[0]!.id, 'activate'), 409, 'invalid_status_change');
    });

    it('holds, resumes, discharges, readmits and archives, keeping the number', async () => {
      const adult = await create({ lastName: 'Lifecycle', dateOfBirth: '1985-06-07' });
      const active = (await act(adult.id, 'activate')).body as Patient;
      const steps: Array<[string, string]> = [
        ['hold', 'on_hold'],
        ['resume', 'active'],
        ['discharge', 'discharged'],
        ['readmit', 'active'],
        ['discharge', 'discharged'],
        ['archive', 'archived'],
      ];
      for (const [action, status] of steps) {
        const response = await act(adult.id, action);
        expect(response.status).toBe(200);
        expect(response.body).toMatchObject({ status, patientNumber: active.patientNumber });
      }
      for (const action of ['activate', 'hold', 'resume', 'discharge', 'readmit', 'archive']) {
        expectProblem(await act(adult.id, action), 409, 'invalid_status_change');
      }
      expectProblem(
        await api.patch(
          `/admin/patients/${adult.id}`,
          frontDesk,
          { lastName: 'Changed' },
          { 'If-Match': '"8"' },
        ),
        409,
        'invalid_status_change',
      );
      expect(await auditActions(adult.id)).toEqual([
        'patient.create',
        'patient.activate',
        'patient.hold',
        'patient.resume',
        'patient.discharge',
        'patient.readmit',
        'patient.discharge',
        'patient.archive',
      ]);
      expectProblem(await act('00000000-0000-4000-8000-000000000000', 'hold'), 404, 'not_found');
    });

    it('refuses a discharge while therapist assignments are active', async () => {
      expectProblem(await act(patients.childOne, 'discharge'), 409, 'active_assignments');
    });

    it('refuses to archive a patient whose guardian link waits for a decision', async () => {
      expectProblem(await act(patients.childTwo, 'archive'), 409, 'conflict');
    });

    it('readmits a minor only while a verified guardian remains', async () => {
      // Child Four: active, no assignment, one verified guardian (Parent Three).
      expect((await act(patients.childFour, 'discharge')).status).toBe(200);
      const revoked = await api.post(
        `/admin/guardian-links/${guardianLinks.childFourParentThree}/revoke`,
        frontDesk,
        {
          reason: 'Synthetic test of readmission.',
        },
      );
      expect(revoked.status).toBe(200);
      expectProblem(await act(patients.childFour, 'readmit'), 409, 'verified_guardian_required');
    });
  });

  describe('linking a guardian', () => {
    it('adds a pending link to an existing parent account by exact email', async () => {
      const adult = await create({ lastName: 'Linked', dateOfBirth: '1992-02-02' });
      const path = `/admin/patients/${adult.id}/guardian-links`;
      const response = await api.post(path, frontDesk, {
        parentEmail: 'PARENT.THREE@example.com',
        relationship: 'other_family',
      });
      expect(response.status).toBe(201);
      expect(response.body).toMatchObject({
        status: 'pending',
        requestedByParent: false,
        relationship: 'other_family',
        patient: { id: adult.id, isMinor: false },
        parent: { userId: users.parentThree, email: 'parent.three@example.com' },
        verification: null,
      });
      expectProblem(
        await api.post(path, frontDesk, {
          parentEmail: 'parent.three@example.com',
          relationship: 'caregiver',
        }),
        409,
        'already_exists',
      );
      for (const parentEmail of ['sample.nobody@example.com', 'speech.therapist@example.com']) {
        const refused = await api.post(path, frontDesk, { parentEmail, relationship: 'caregiver' });
        expectProblem(refused, 422, 'invalid_reference');
        expect(JSON.stringify(refused.body)).not.toContain(parentEmail);
      }
      expectProblem(
        await api.post(path, frontDesk, { parentEmail: 'not-an-email', relationship: 'caregiver' }),
        422,
        'validation_failed',
      );
      expectProblem(
        await api.post('/admin/patients/00000000-0000-4000-8000-000000000000/guardian-links', frontDesk, {
          parentEmail: 'parent.one@example.com',
          relationship: 'mother',
        }),
        404,
        'not_found',
      );
      expect(await auditActions(adult.id)).toEqual(['patient.create', 'guardian_link.create']);
    });

    it('links nobody to an archived patient', async () => {
      const adult = await create({ lastName: 'Archived', dateOfBirth: '1991-01-01' });
      expect((await act(adult.id, 'archive')).status).toBe(200);
      expectProblem(
        await api.post(`/admin/patients/${adult.id}/guardian-links`, frontDesk, {
          parentEmail: 'parent.one@example.com',
          relationship: 'mother',
        }),
        409,
        'invalid_status_change',
      );
    });
  });
});
