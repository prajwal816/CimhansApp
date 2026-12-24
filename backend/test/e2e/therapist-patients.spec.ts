import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { assignments, guardianLinks, patients, therapists, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Page {
  clinicalAccess: string;
  items: Array<{
    patientId: string;
    displayName: string;
    services: Array<{ code: string }>;
    roles: string[];
  }>;
  nextCursor: string | null;
}

/** Every key of the overview: no clinical records, which come with M06 (THR-03). */
const OVERVIEW_FIELDS = [
  'branchName',
  'careTeam',
  'dateOfBirth',
  'displayName',
  'firstName',
  'guardians',
  'lastName',
  'myServices',
  'patientId',
  'patientNumber',
  'preferredLanguage',
  'preferredName',
  'status',
];

describe('My Patients (THR-02, THR-03)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let speech: string;
  let trainee: string;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    speech = api.token(subjects.speechTherapist);
    trainee = api.token(subjects.traineeTherapist);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  const page = async (token: string, query = '') =>
    (await api.get(`/therapist/patients${query}`, token)).body as Page;

  it.each(['/therapist/patients', `/therapist/patients/${patients.childOne}`])(
    '%s is for therapists only',
    async (path) => {
      expectProblem(await api.get(path), 401, 'authentication_required');
      for (const subject of [
        subjects.frontDesk,
        subjects.clinicAdmin,
        subjects.superAdmin,
        subjects.parentOne,
      ]) {
        expectProblem(await api.get(path, api.token(subject)), 403, 'forbidden');
      }
    },
  );

  it('lists only patients with a current assignment', async () => {
    expect(await page(speech)).toEqual({
      clinicalAccess: 'approved',
      items: [
        {
          patientId: patients.childOne,
          displayName: 'Sample Child One',
          dateOfBirth: expect.any(String) as unknown,
          patientNumber: expect.stringMatching(/^CIM-/) as unknown,
          status: 'active',
          services: [{ code: 'speech_language_therapy', name: 'Speech and Language Therapy' }],
          roles: ['primary'],
          assignedSince: expect.any(String) as unknown,
        },
      ],
      nextCursor: null,
    });
    expect((await page(trainee)).items.map((item) => item.patientId)).toEqual([patients.childThree]);
    // The clinical director supervises the trainee but sees nobody without an assignment.
    expect((await page(api.token(subjects.clinicalDirector))).items).toEqual([]);
  });

  it('searches, filters by service and pages', async () => {
    await t.db.query(
      `insert into therapist_assignments (patient_id, therapist_profile_id, service_id, starts_on, assigned_by)
       select $1, $2, id, clinic_today(), $3 from services where code = 'speech_language_therapy'`,
      [patients.childThree, therapists.speech, users.clinicAdmin],
    );
    expect((await page(speech)).items.map((item) => item.patientId)).toEqual([
      patients.childOne,
      patients.childThree,
    ]);
    expect((await page(speech, '?q=child%20thr')).items.map((item) => item.patientId)).toEqual([
      patients.childThree,
    ]);
    expect((await page(speech, '?serviceCode=behaviour_therapy')).items).toEqual([]);
    expect((await page(speech, '?serviceCode=speech_language_therapy')).items).toHaveLength(2);
    const first = await page(speech, '?limit=1');
    expect(first.items.map((item) => item.patientId)).toEqual([patients.childOne]);
    const second = await page(speech, `?limit=1&cursor=${first.nextCursor}`);
    expect(second.items.map((item) => item.patientId)).toEqual([patients.childThree]);
    expect(second.nextCursor).toBeNull();
    expectProblem(await api.get('/therapist/patients?cursor=bogus', speech), 400, 'bad_request');
  });

  it('shows the overview: profile, care team and guardians, nothing clinical', async () => {
    const response = await api.get(`/therapist/patients/${patients.childOne}`, speech);
    expect(response.status).toBe(200);
    const body = response.body as Record<string, unknown>;
    expect(Object.keys(body).sort()).toEqual(OVERVIEW_FIELDS);
    expect(body).toMatchObject({
      patientId: patients.childOne,
      status: 'active',
      myServices: [{ code: 'speech_language_therapy', name: 'Speech and Language Therapy' }],
      careTeam: [{ therapistName: 'Sample Speech Therapist', role: 'primary', isMe: true }],
      guardians: [
        {
          name: 'Sample Parent One',
          relationship: 'mother',
          isPrimary: true,
          canMessage: true,
          email: 'parent.one@example.com',
          phoneE164: null,
        },
      ],
    });
  });

  it('shows guardian contact details only where the link allows messaging', async () => {
    await t.db.query('update guardian_relationships set can_message = false where id = $1', [
      guardianLinks.childOneParentOne,
    ]);
    const body = (await api.get(`/therapist/patients/${patients.childOne}`, speech)).body as {
      guardians: unknown[];
    };
    expect(body.guardians).toEqual([
      {
        name: 'Sample Parent One',
        relationship: 'mother',
        isPrimary: true,
        canMessage: false,
        email: null,
        phoneE164: null,
      },
    ]);
  });

  it('answers 404 without the relationship, and audits it', async () => {
    for (const patientId of [patients.childFour, patients.childTwo, '00000000-0000-4000-8000-000000000000']) {
      expectProblem(await api.get(`/therapist/patients/${patientId}`, trainee), 404, 'not_found');
    }
    expectProblem(
      await api.get(`/therapist/patients/${patients.childThree}`, api.token(subjects.clinicalDirector)),
      404,
      'not_found',
    );
    const denied = await t.db.query<{ count: number }>(
      `select count(*)::int as count from audit_logs
        where action = 'patient.read' and outcome = 'denied' and actor_user_id = $1`,
      [users.traineeTherapist],
    );
    expect(denied.rows[0]!.count).toBe(3);
  });

  it('loses the patient as soon as the assignment ends', async () => {
    expect((await api.get(`/therapist/patients/${patients.childThree}`, trainee)).status).toBe(200);
    await t.db.query(
      `update therapist_assignments set status = 'ended', ends_on = clinic_today(), ended_by = $2,
              end_reason = 'Synthetic: ended.'
        where id = $1`,
      [assignments.childThreeTrainee, users.clinicAdmin],
    );
    expectProblem(await api.get(`/therapist/patients/${patients.childThree}`, trainee), 404, 'not_found');
    expect((await page(trainee)).items).toEqual([]);
  });

  it('explains an empty list while clinical access is not approved', async () => {
    await t.db.query('update therapist_profiles set clinical_access_revoked_at = now() where id = $1', [
      therapists.trainee,
    ]);
    expect(await page(trainee)).toEqual({ clinicalAccess: 'revoked', items: [], nextCursor: null });
  });
});
