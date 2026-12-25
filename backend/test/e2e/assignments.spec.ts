import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { assignments, employees, patients, therapists, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

const occupationalProfile = '00000000-0003-4000-8000-000000000007';

interface Assignment {
  id: string;
  status: string;
  role: string;
  startsOn: string;
  endsOn: string | null;
  endReason: string | null;
  patient: { id: string };
  therapist: { therapistProfileId: string; name: string };
  service: { code: string } | null;
  assignedBy: string;
  endedBy: string | null;
}

describe('Therapist allocation (ADM-05)', () => {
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

  const assign = (body: Record<string, unknown>) => api.post('/admin/assignments', admin, body);
  const hasAccess = async (userId: string, patientId: string) =>
    (
      await t.db.query<{ allowed: boolean }>('select has_active_assignment($1, $2) as allowed', [
        userId,
        patientId,
      ])
    ).rows[0]!.allowed;
  const careTeam = async (subject: string, patientId: string) =>
    (
      (await api.get(`/parent/children/${patientId}/care-team`, api.token(subject))).body as {
        items: Array<{ name: string }>;
      }
    ).items.map((member) => member.name);

  it.each([
    ['get', '/admin/assignments'],
    ['get', '/admin/therapists'],
    ['post', '/admin/assignments'],
    ['post', `/admin/assignments/${assignments.childOneSpeech}/end`],
    ['post', `/admin/assignments/${assignments.childOneSpeech}/transfer`],
  ] as const)('%s %s needs assignments.manage', async (method, path) => {
    expectProblem(await api[method](path), 401, 'authentication_required');
    for (const subject of [
      subjects.frontDesk,
      subjects.superAdmin,
      subjects.clinicalDirector,
      subjects.speechTherapist,
      subjects.parentOne,
    ]) {
      expectProblem(await api[method](path, api.token(subject)), 403, 'forbidden');
    }
  });

  it('finds the therapists who can be assigned, by service', async () => {
    const all = (await api.get('/admin/therapists', admin)).body as {
      items: Array<{
        therapistProfileId: string;
        services: Array<{ code: string }>;
        activeAssignments: number;
      }>;
    };
    // The occupational therapist has no account yet, so no assignment can be made.
    expect(all.items.map((item) => item.therapistProfileId)).toEqual([
      therapists.clinicalDirector,
      therapists.speech,
      therapists.trainee,
    ]);
    expect(all.items[1]).toMatchObject({
      services: [{ code: 'speech_language_therapy' }],
      activeAssignments: 1,
    });
    const speech = (await api.get('/admin/therapists?serviceCode=speech_language_therapy', admin)).body as {
      items: Array<{ therapistProfileId: string }>;
    };
    expect(speech.items.map((item) => item.therapistProfileId)).toEqual([therapists.speech]);
    const byName = (await api.get('/admin/therapists?q=trainee', admin)).body as {
      items: Array<{ therapistProfileId: string }>;
    };
    expect(byName.items.map((item) => item.therapistProfileId)).toEqual([therapists.trainee]);
  });

  it('lists current assignments and their history, newest first', async () => {
    const all = (await api.get('/admin/assignments', admin)).body as { items: Assignment[] };
    expect(all.items.map((item) => item.id).sort()).toEqual(
      [assignments.childOneSpeech, assignments.childThreeTrainee].sort(),
    );
    const one = (await api.get(`/admin/assignments?patientId=${patients.childOne}`, admin)).body as {
      items: Assignment[];
    };
    expect(one.items).toEqual([
      expect.objectContaining({
        id: assignments.childOneSpeech,
        status: 'active',
        role: 'primary',
        patient: expect.objectContaining({ id: patients.childOne }) as unknown,
        therapist: expect.objectContaining({ therapistProfileId: therapists.speech }) as unknown,
        service: expect.objectContaining({ code: 'speech_language_therapy' }) as unknown,
        endsOn: null,
        endedBy: null,
      }),
    ]);
    expect(
      ((await api.get('/admin/assignments?status=ended', admin)).body as { items: unknown[] }).items,
    ).toEqual([]);
    expectProblem(await api.get('/admin/assignments?status=paused', admin), 422, 'validation_failed');
  });

  describe('assigning', () => {
    let speechForChildFour: string;

    it('assigns a therapist; the care team and My Patients follow', async () => {
      expect(await careTeam(subjects.parentThree, patients.childFour)).toEqual([]);
      const response = await assign({
        patientId: patients.childFour,
        therapistProfileId: therapists.speech,
        serviceCode: 'speech_language_therapy',
      });
      expect(response.status).toBe(201);
      const created = response.body as Assignment;
      speechForChildFour = created.id;
      expect(created).toMatchObject({
        status: 'active',
        role: 'primary',
        endsOn: null,
        assignedBy: 'Sample Clinic Admin',
        therapist: { name: 'Sample Speech Therapist' },
      });
      expect(await hasAccess(users.speechTherapist, patients.childFour)).toBe(true);
      expect(await careTeam(subjects.parentThree, patients.childFour)).toEqual(['Sample Speech Therapist']);
      const audit = await t.db.query<{ action: string; details: unknown; actor_user_id: string }>(
        `select action, details, actor_user_id from audit_logs where entity_id = $1`,
        [created.id],
      );
      expect(audit.rows).toEqual([
        {
          action: 'assignment.create',
          details: { serviceCode: 'speech_language_therapy', role: 'primary' },
          actor_user_id: users.clinicAdmin,
        },
      ]);
      expectProblem(
        await assign({
          patientId: patients.childFour,
          therapistProfileId: therapists.speech,
          serviceCode: 'speech_language_therapy',
        }),
        409,
        'already_exists',
      );
    });

    it('assigns several therapists for different services', async () => {
      const response = await assign({
        patientId: patients.childFour,
        therapistProfileId: therapists.clinicalDirector,
        serviceCode: 'psychological_assessment',
        role: 'assessor',
      });
      expect(response.status).toBe(201);
      expect(await careTeam(subjects.parentThree, patients.childFour)).toEqual([
        'Sample Speech Therapist',
        'Sample Clinical Director',
      ]);
    });

    it.each([
      [
        {
          patientId: patients.childTwo,
          therapistProfileId: therapists.speech,
          serviceCode: 'speech_language_therapy',
        },
        409,
        'invalid_status_change',
      ],
      [
        {
          patientId: '00000000-0000-4000-8000-000000000000',
          therapistProfileId: therapists.speech,
          serviceCode: 'speech_language_therapy',
        },
        422,
        'invalid_reference',
      ],
      [
        {
          patientId: patients.childFour,
          therapistProfileId: '00000000-0000-4000-8000-000000000000',
          serviceCode: 'speech_language_therapy',
        },
        422,
        'invalid_reference',
      ],
      [
        { patientId: patients.childFour, therapistProfileId: therapists.speech, serviceCode: 'internships' },
        422,
        'invalid_reference',
      ],
      [
        {
          patientId: patients.childFour,
          therapistProfileId: therapists.speech,
          serviceCode: 'no_such_service',
        },
        422,
        'invalid_reference',
      ],
      [
        {
          patientId: patients.childFour,
          therapistProfileId: therapists.trainee,
          serviceCode: 'speech_language_therapy',
        },
        422,
        'rule_violated',
      ],
      [
        {
          patientId: patients.childFour,
          therapistProfileId: occupationalProfile,
          serviceCode: 'occupational_therapy',
        },
        409,
        'conflict',
      ],
      [
        {
          patientId: patients.childFour,
          therapistProfileId: therapists.speech,
          serviceCode: 'speech_language_therapy',
          startsOn: '2000-01-01',
        },
        422,
        'validation_failed',
      ],
      [{ patientId: patients.childFour, therapistProfileId: therapists.speech }, 422, 'validation_failed'],
      [
        {
          patientId: patients.childFour,
          therapistProfileId: therapists.speech,
          serviceCode: 'speech_language_therapy',
          role: 'lead',
        },
        422,
        'validation_failed',
      ],
    ])('refuses an assignment that breaks a rule (%#)', async (body, status, code) => {
      expectProblem(await assign(body), status, code);
    });

    it('refuses a therapist whose clinical access is not approved', async () => {
      await t.db.query('update therapist_profiles set clinical_access_revoked_at = now() where id = $1', [
        therapists.trainee,
      ]);
      expectProblem(
        await assign({
          patientId: patients.childFour,
          therapistProfileId: therapists.trainee,
          serviceCode: 'behaviour_therapy',
        }),
        409,
        'clinical_access_not_approved',
      );
      await t.db.query('update therapist_profiles set clinical_access_revoked_at = null where id = $1', [
        therapists.trainee,
      ]);
    });

    it('accepts one of two identical assignments made at once', async () => {
      const body = {
        patientId: patients.childThree,
        therapistProfileId: therapists.speech,
        serviceCode: 'speech_language_therapy',
      };
      const results = await Promise.all([assign(body), assign(body)]);
      expect(results.map((result) => result.status).sort()).toEqual([201, 409]);
    });

    it('ends an assignment with a reason; access ends with it', async () => {
      const path = `/admin/assignments/${speechForChildFour}/end`;
      expectProblem(await api.post(path, admin, {}), 422, 'validation_failed');
      const response = await api.post(path, admin, { reason: 'Synthetic: goals met.' });
      expect(response.status).toBe(200);
      expect(response.body).toMatchObject({
        status: 'ended',
        endsOn: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/) as unknown,
        endReason: 'Synthetic: goals met.',
        endedBy: 'Sample Clinic Admin',
      });
      expect(await hasAccess(users.speechTherapist, patients.childFour)).toBe(false);
      expectProblem(
        await api.get(`/therapist/patients/${patients.childFour}`, api.token(subjects.speechTherapist)),
        404,
        'not_found',
      );
      expect(await careTeam(subjects.parentThree, patients.childFour)).toEqual(['Sample Clinical Director']);
      expectProblem(
        await api.post(path, admin, { reason: 'Synthetic: again.' }),
        409,
        'invalid_status_change',
      );
      expectProblem(
        await api.post('/admin/assignments/00000000-0000-4000-8000-000000000000/end', admin, {
          reason: 'Synthetic.',
        }),
        404,
        'not_found',
      );
    });

    it('starts a future assignment on its date and ends it no earlier than that', async () => {
      const response = await assign({
        patientId: patients.childFour,
        therapistProfileId: therapists.speech,
        serviceCode: 'speech_language_therapy',
        startsOn: '2999-01-01',
      });
      expect(response.status).toBe(201);
      expect(await hasAccess(users.speechTherapist, patients.childFour)).toBe(false);
      const ended = await api.post(`/admin/assignments/${(response.body as Assignment).id}/end`, admin, {
        reason: 'Synthetic: plans changed.',
      });
      expect(ended.body).toMatchObject({ status: 'ended', startsOn: '2999-01-01', endsOn: '2999-01-01' });
    });
  });

  describe('transferring', () => {
    beforeAll(async () => {
      // The trainee also offers speech and language therapy from now on.
      const response = await api.put(`/admin/employees/${employees.traineeTherapist}/services`, admin, {
        serviceCodes: ['behaviour_therapy', 'speech_language_therapy'],
      });
      expect(response.status).toBe(200);
    });

    it('ends the assignment and starts it with another therapist, keeping the history', async () => {
      const path = `/admin/assignments/${assignments.childOneSpeech}/transfer`;
      expectProblem(
        await api.post(path, admin, {
          therapistProfileId: therapists.speech,
          reason: 'Synthetic: same person.',
        }),
        422,
        'rule_violated',
      );
      const response = await api.post(path, admin, {
        therapistProfileId: therapists.trainee,
        reason: 'Synthetic: caseload change.',
      });
      expect(response.status).toBe(200);
      const { ended, created } = response.body as { ended: Assignment; created: Assignment };
      expect(ended).toMatchObject({
        id: assignments.childOneSpeech,
        status: 'ended',
        endReason: 'Synthetic: caseload change.',
      });
      expect(created).toMatchObject({
        status: 'active',
        role: 'primary',
        therapist: { therapistProfileId: therapists.trainee },
        service: { code: 'speech_language_therapy' },
      });
      expect(await hasAccess(users.speechTherapist, patients.childOne)).toBe(false);
      expect(await hasAccess(users.traineeTherapist, patients.childOne)).toBe(true);
      expect(await careTeam(subjects.parentOne, patients.childOne)).toEqual(['Sample Trainee Therapist']);
      const history = (await api.get(`/admin/assignments?patientId=${patients.childOne}`, admin)).body as {
        items: Assignment[];
      };
      expect(history.items.map((item) => [item.id, item.status])).toEqual([
        [created.id, 'active'],
        [assignments.childOneSpeech, 'ended'],
      ]);
      const audit = await t.db.query<{ details: unknown }>(
        `select details from audit_logs where action = 'assignment.transfer' and entity_id = $1`,
        [assignments.childOneSpeech],
      );
      expect(audit.rows).toEqual([{ details: { to: created.id } }]);
      expectProblem(
        await api.post(path, admin, {
          therapistProfileId: therapists.speech,
          reason: 'Synthetic: back again.',
        }),
        409,
        'invalid_status_change',
      );
    });

    it('accepts one of two transfers of the same assignment made at once', async () => {
      const current = (
        (await api.get(`/admin/assignments?patientId=${patients.childOne}&status=active`, admin)).body as {
          items: Assignment[];
        }
      ).items[0]!;
      const body = { therapistProfileId: therapists.speech, reason: 'Synthetic: returning.' };
      const results = await Promise.all([
        api.post(`/admin/assignments/${current.id}/transfer`, admin, body),
        api.post(`/admin/assignments/${current.id}/transfer`, admin, body),
      ]);
      expect(results.map((result) => result.status).sort()).toEqual([200, 409]);
      const active = (await api.get(`/admin/assignments?patientId=${patients.childOne}&status=active`, admin))
        .body as { items: Assignment[] };
      expect(active.items.map((item) => item.therapist.therapistProfileId)).toEqual([therapists.speech]);
    });
  });
});
