import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import {
  appointments,
  consentDocuments,
  guardianLinks,
  patients,
  tasks,
  therapists,
  users,
} from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

const UNKNOWN_PATIENT = '00000000-0005-4000-8000-0000000000ff';

/** A clinic date (YYYY-MM-DD) moved by a number of days. */
const addDays = (date: string, days: number) => {
  const day = new Date(`${date}T00:00:00Z`);
  day.setUTCDate(day.getUTCDate() + days);
  return day.toISOString().slice(0, 10);
};

/** ISO weekday of a clinic date: 1 = Monday … 7 = Sunday. */
const weekday = (date: string) => ((new Date(`${date}T00:00:00Z`).getUTCDay() + 6) % 7) + 1;

interface Clock {
  today: string;
  monday: string;
  sunday: string;
}

/** Expected activity counts: occurrences on the given dates, those in this week, by group. */
function countsFor(
  clock: Clock,
  occurrences: ReadonlyArray<{ date: string; group: 'toDo' | 'awaitingFeedback' | 'done' }>,
) {
  const counts = { weekStart: clock.monday, weekEnd: clock.sunday, toDo: 0, awaitingFeedback: 0, done: 0 };
  for (const occurrence of occurrences) {
    if (occurrence.date >= clock.monday && occurrence.date <= clock.sunday) {
      counts[occurrence.group] += 1;
    }
  }
  return counts;
}

/** Every key and number in a response body, for the shape rules of D3. */
function walk(value: unknown, keys: string[], numbers: number[]): void {
  if (Array.isArray(value)) {
    value.forEach((item) => walk(item, keys, numbers));
  } else if (value !== null && typeof value === 'object') {
    for (const [key, item] of Object.entries(value)) {
      keys.push(key);
      walk(item, keys, numbers);
    }
  } else if (typeof value === 'number') {
    numbers.push(value);
  }
}

describe('Dashboards (/parent/dashboard, /therapist/dashboard, /admin/dashboard)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let clock: Clock;
  const bodies: unknown[] = [];

  const get = async (path: string, subject: string) => {
    const response = await api.get(path, api.token(subject));
    expect(response.status).toBe(200);
    bodies.push(response.body);
    return response.body as Record<string, unknown>;
  };

  const instant = async (sql: string, params: unknown[]) =>
    ((await t.db.query<{ at: Date }>(sql, params)).rows[0]?.at ?? new Date(0)).toISOString();
  const startsAt = (id: string) => instant('select starts_at as at from appointments where id = $1', [id]);
  const endsAt = (id: string) => instant('select ends_at as at from appointments where id = $1', [id]);
  const occurrence = async (taskId: string, sequence: number) =>
    (
      await t.db.query<{ id: string }>(
        'select id from task_occurrences where task_id = $1 and sequence = $2',
        [taskId, sequence],
      )
    ).rows[0]?.id;
  const submittedAt = async (taskId: string, sequence: number) =>
    instant(
      `select s.created_at as at from task_submissions s join task_occurrences o on o.id = s.occurrence_id
        where o.task_id = $1 and o.sequence = $2`,
      [taskId, sequence],
    );
  const patientNumber = async (patientId: string) =>
    (
      await t.db.query<{ n: string }>('select patient_number as n from patient_profiles where id = $1', [
        patientId,
      ])
    ).rows[0]?.n;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    const { rows } = await t.db.query<{ today: string }>('select clinic_today() as today');
    const today = rows[0]!.today;
    const monday = addDays(today, 1 - weekday(today));
    clock = { today, monday, sunday: addDays(monday, 6) };
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  describe('parent home', () => {
    it('shows Parent One’s child: this week’s counts, the next appointment, today, feedback, care team', async () => {
      const body = await get('/parent/dashboard', subjects.parentOne);
      // Picture naming (seed 0001): from two days ago, day 1 reviewed, day 2 past due, the rest assigned.
      const days = [-2, -1, 0, 1, 2, 3, 4].map((offset) => addDays(clock.today, offset));
      expect(body).toEqual({
        children: [{ patientId: patients.childOne, displayName: 'Sample Child One', linkStatus: 'verified' }],
        selected: {
          patientId: patients.childOne,
          displayName: 'Sample Child One',
          activities: countsFor(clock, [
            { date: days[0]!, group: 'done' },
            ...days.slice(1).map((date) => ({ date, group: 'toDo' as const })),
          ]),
          nextAppointment: {
            id: appointments.nextWeek,
            startsAt: await startsAt(appointments.nextWeek),
            endsAt: await endsAt(appointments.nextWeek),
            status: 'confirmed',
            mode: 'in_person',
            serviceName: 'Speech and Language Therapy',
            therapistName: 'Sample Speech Therapist',
          },
          dueToday: [
            {
              occurrenceId: await occurrence(tasks.pictureNaming, 3),
              title: 'Sample picture naming practice',
              dueAt: expect.any(String) as unknown,
              status: 'assigned',
            },
          ],
          recentFeedback: [
            {
              id: expect.any(String) as unknown,
              kind: 'acknowledgement',
              body: 'Synthetic feedback: thank you for practising.',
              createdAt: expect.any(String) as unknown,
              activityTitle: 'Sample picture naming practice',
              authorName: 'Sample Speech Therapist',
            },
          ],
          careTeam: [
            {
              name: 'Sample Speech Therapist',
              designation: 'Speech-Language Pathologist',
              serviceName: 'Speech and Language Therapy',
            },
          ],
        },
      });
      // Nothing of the other family's children or of other therapists' work.
      const text = JSON.stringify(body);
      for (const other of ['Child Three', 'Child Four', 'calm-down', 'Trainee', patients.childThree]) {
        expect(text).not.toContain(other);
      }
    });

    it('lets Parent Three switch between two children without mixing their information', async () => {
      const first = await get('/parent/dashboard', subjects.parentThree);
      expect(first.children).toEqual([
        { patientId: patients.childThree, displayName: 'Sample Child Three', linkStatus: 'verified' },
        { patientId: patients.childFour, displayName: 'Sample Child Four', linkStatus: 'verified' },
      ]);
      // The first verified child unless another is asked for. Calm-down routine (seed 0003): from
      // yesterday, day 1 submitted and waiting for feedback, the rest assigned.
      const days = [-1, 0, 1, 2, 3, 4, 5].map((offset) => addDays(clock.today, offset));
      const { rows } = await t.db.query<{ upcoming: boolean }>(
        'select ends_at > now() as upcoming from appointments where id = $1',
        [appointments.childThreeToday],
      );
      expect(first.selected).toEqual({
        patientId: patients.childThree,
        displayName: 'Sample Child Three',
        activities: countsFor(clock, [
          { date: days[0]!, group: 'awaitingFeedback' },
          ...days.slice(1).map((date) => ({ date, group: 'toDo' as const })),
        ]),
        // Today's session until it ends; the cancelled one never counts.
        nextAppointment: rows[0]?.upcoming
          ? {
              id: appointments.childThreeToday,
              startsAt: await startsAt(appointments.childThreeToday),
              endsAt: await endsAt(appointments.childThreeToday),
              status: 'confirmed',
              mode: 'in_person',
              serviceName: 'Behaviour Therapy and Emotional Regulation',
              therapistName: 'Sample Trainee Therapist',
            }
          : null,
        dueToday: [
          {
            occurrenceId: await occurrence(tasks.calmDown, 2),
            title: 'Sample calm-down routine',
            dueAt: expect.any(String) as unknown,
            status: 'assigned',
          },
        ],
        recentFeedback: [],
        careTeam: [
          {
            name: 'Sample Trainee Therapist',
            designation: 'Trainee Behaviour Therapist',
            serviceName: 'Behaviour Therapy and Emotional Regulation',
          },
        ],
      });

      const second = await get(`/parent/dashboard?patientId=${patients.childFour}`, subjects.parentThree);
      expect(second.children).toEqual(first.children);
      expect(second.selected).toEqual({
        patientId: patients.childFour,
        displayName: 'Sample Child Four',
        activities: { weekStart: clock.monday, weekEnd: clock.sunday, toDo: 0, awaitingFeedback: 0, done: 0 },
        nextAppointment: null,
        dueToday: [],
        recentFeedback: [],
        careTeam: [],
      });
      expect(JSON.stringify(second.selected)).not.toContain('calm-down');
    });

    it('answers another family’s child like one that does not exist, and audits it', async () => {
      const parentOne = api.token(subjects.parentOne);
      for (const patientId of [patients.childThree, patients.childTwo, UNKNOWN_PATIENT]) {
        expectProblem(await api.get(`/parent/dashboard?patientId=${patientId}`, parentOne), 404, 'not_found');
      }
      const { rows } = await t.db.query(
        `select action, outcome, entity_type, entity_id, patient_id from audit_logs
          where actor_user_id = $1 and outcome = 'denied' order by id`,
        [users.parentOne],
      );
      expect(rows).toEqual(
        [patients.childThree, patients.childTwo, UNKNOWN_PATIENT].map((patientId) => ({
          action: 'parent_dashboard.view',
          outcome: 'denied',
          entity_type: 'patient',
          entity_id: patientId,
          patient_id: patientId,
        })),
      );
    });

    it('lists a child waiting for verification but shows nothing about them', async () => {
      // Parent Two accepts the documents first (seed 0002 leaves them pending on purpose).
      expectProblem(
        await api.get('/parent/dashboard', api.token(subjects.parentTwo)),
        403,
        'consent_required',
      );
      await t.db.query(
        `insert into consent_records (user_id, consent_document_id, decision, method)
         values ($1, $2, 'granted', 'in_app'), ($1, $3, 'granted', 'in_app')`,
        [users.parentTwo, consentDocuments.privacyNotice, consentDocuments.terms],
      );
      const body = await get('/parent/dashboard', subjects.parentTwo);
      expect(body).toEqual({
        children: [{ patientId: patients.childTwo, displayName: 'Sample Child Two', linkStatus: 'pending' }],
        selected: null,
      });
      expectProblem(
        await api.get(`/parent/dashboard?patientId=${patients.childTwo}`, api.token(subjects.parentTwo)),
        404,
        'not_found',
      );
    });

    it('is for parents only, and checks what it is given', async () => {
      expectProblem(await api.get('/parent/dashboard'), 401, 'authentication_required');
      for (const subject of [subjects.speechTherapist, subjects.clinicAdmin, subjects.superAdmin]) {
        expectProblem(await api.get('/parent/dashboard', api.token(subject)), 403, 'forbidden');
      }
      const parentOne = api.token(subjects.parentOne);
      for (const query of ['patientId=sample', 'child=1']) {
        expectProblem(await api.get(`/parent/dashboard?${query}`, parentOne), 422, 'validation_failed');
      }
    });
  });

  describe('therapist "Today"', () => {
    it('shows the speech therapist only Child One', async () => {
      const body = await get('/therapist/dashboard', subjects.speechTherapist);
      expect(body).toEqual({
        clinicalAccess: 'approved',
        assignedPatientCount: 1,
        assignedPatients: [
          {
            patientId: patients.childOne,
            displayName: 'Sample Child One',
            patientNumber: await patientNumber(patients.childOne),
            services: ['Speech and Language Therapy'],
          },
        ],
        today: [],
        // Next Monday's session is always within the next seven days; the request is later.
        upcoming: [
          {
            id: appointments.nextWeek,
            startsAt: await startsAt(appointments.nextWeek),
            endsAt: await endsAt(appointments.nextWeek),
            status: 'confirmed',
            mode: 'in_person',
            serviceName: 'Speech and Language Therapy',
            patientId: patients.childOne,
            patientName: 'Sample Child One',
          },
        ],
        activeTaskCount: 1,
        awaitingReviewCount: 0,
        awaitingReview: [],
        recentSubmissions: [
          {
            occurrenceId: await occurrence(tasks.pictureNaming, 1),
            title: 'Sample picture naming practice',
            patientId: patients.childOne,
            patientName: 'Sample Child One',
            submittedAt: await submittedAt(tasks.pictureNaming, 1),
            status: 'reviewed',
          },
        ],
      });
      expect(JSON.stringify(body)).not.toContain('Child Three');
    });

    it('shows the trainee therapist only Child Three, with the submission waiting for review', async () => {
      const body = await get('/therapist/dashboard', subjects.traineeTherapist);
      const session = (id: string, status: string) => async () => ({
        id,
        startsAt: await startsAt(id),
        endsAt: await endsAt(id),
        status,
        mode: 'in_person',
        serviceName: 'Behaviour Therapy and Emotional Regulation',
        patientId: patients.childThree,
        patientName: 'Sample Child Three',
      });
      // The cancelled session is on Wednesday at 11:00: listed only when that is today.
      const today =
        weekday(clock.today) === 3
          ? [
              await session(appointments.childThreeCancelled, 'cancelled')(),
              await session(appointments.childThreeToday, 'confirmed')(),
            ]
          : [await session(appointments.childThreeToday, 'confirmed')()];
      const waiting = {
        occurrenceId: await occurrence(tasks.calmDown, 1),
        title: 'Sample calm-down routine',
        patientId: patients.childThree,
        patientName: 'Sample Child Three',
        submittedAt: await submittedAt(tasks.calmDown, 1),
        status: 'submitted',
      };
      expect(body).toEqual({
        clinicalAccess: 'approved',
        assignedPatientCount: 1,
        assignedPatients: [
          {
            patientId: patients.childThree,
            displayName: 'Sample Child Three',
            patientNumber: await patientNumber(patients.childThree),
            services: ['Behaviour Therapy and Emotional Regulation'],
          },
        ],
        today,
        upcoming: [],
        activeTaskCount: 1,
        awaitingReviewCount: 1,
        awaitingReview: [waiting],
        recentSubmissions: [waiting],
      });
      expect(JSON.stringify(body)).not.toContain('Child One');
    });

    it('shows a therapist without assignments an empty day', async () => {
      expect(await get('/therapist/dashboard', subjects.clinicalDirector)).toEqual({
        clinicalAccess: 'approved',
        assignedPatientCount: 0,
        assignedPatients: [],
        today: [],
        upcoming: [],
        activeTaskCount: 0,
        awaitingReviewCount: 0,
        awaitingReview: [],
        recentSubmissions: [],
      });
    });

    it('is for therapists only', async () => {
      expectProblem(await api.get('/therapist/dashboard'), 401, 'authentication_required');
      for (const subject of [subjects.parentOne, subjects.clinicAdmin, subjects.frontDesk]) {
        expectProblem(await api.get('/therapist/dashboard', api.token(subject)), 403, 'forbidden');
      }
      expectProblem(
        await api.get('/therapist/dashboard', api.token(subjects.speechTherapist, { secondFactor: null })),
        403,
        'mfa_required',
      );
    });
  });

  describe('admin overview', () => {
    const week = () =>
      [0, 1, 2, 3, 4, 5, 6].map((offset) => {
        const date = addDays(clock.monday, offset);
        return { date, confirmed: date === clock.today ? 1 : 0, cancelled: offset === 2 ? 1 : 0 };
      });

    it('shows the clinic admin every section its permissions allow, as counts', async () => {
      const body = await get('/admin/dashboard', subjects.clinicAdmin);
      expect(body).toEqual({
        // Children One, Three and Four are active; Child Two is prospective.
        patients: { registered: 4, active: 3, prospective: 1 },
        // Six active: the M04 seed adds an occupational therapist (access not approved) and a coordinator.
        employees: { active: 6, onLeave: 0, therapistsWithClinicalAccess: 3 },
        appointments: {
          today: { scheduled: 1, completed: 0, noShow: 0, cancelled: weekday(clock.today) === 3 ? 1 : 0 },
          thisWeek: 1,
          pendingRequests: 1,
          week: week(),
        },
        therapyActivity: { activeTasks: 2, awaitingReview: 1, overdue: 1 },
        // No privacy requests: that is the super admin's work. Clinical escalations never count.
        queues: [
          { kind: 'booking_requests', count: 1 },
          { kind: 'guardian_verifications', count: 1 },
          { kind: 'escalations', count: 1 },
          { kind: 'invitations', count: 0 },
        ],
      });
      // No names (every synthetic person is "Sample …") and no clinical content.
      expect(JSON.stringify(body)).not.toMatch(/Sample|Synthetic/);
    });

    it('shows the super admin and the front desk the parts of their work only', async () => {
      expect(await get('/admin/dashboard', subjects.superAdmin)).toEqual({
        patients: null,
        employees: null,
        appointments: null,
        therapyActivity: null,
        queues: [
          { kind: 'escalations', count: 1 },
          { kind: 'privacy_requests', count: 1 },
          { kind: 'invitations', count: 0 },
        ],
      });
      expect(await get('/admin/dashboard', subjects.frontDesk)).toMatchObject({
        patients: { registered: 4, active: 3, prospective: 1 },
        employees: null,
        appointments: expect.objectContaining({ pendingRequests: 1 }) as unknown,
        therapyActivity: null,
        queues: [
          { kind: 'booking_requests', count: 1 },
          { kind: 'guardian_verifications', count: 1 },
        ],
      });
    });

    it('is for admin accounts only', async () => {
      expectProblem(await api.get('/admin/dashboard'), 401, 'authentication_required');
      for (const subject of [subjects.parentOne, subjects.speechTherapist, subjects.clinicalDirector]) {
        expectProblem(await api.get('/admin/dashboard', api.token(subject)), 403, 'forbidden');
      }
      expectProblem(
        await api.get('/admin/dashboard', api.token(subjects.clinicAdmin, { secondFactor: null })),
        403,
        'mfa_required',
      );
    });
  });

  it('never answers with a percentage, score, rank or comparison (D3)', () => {
    expect(bodies.length).toBeGreaterThanOrEqual(10);
    const keys: string[] = [];
    const numbers: number[] = [];
    bodies.forEach((body) => walk(body, keys, numbers));
    expect(
      keys.filter((key) =>
        /percent|ratio|rate|score|rank|streak|progress|average|compar|best|worst/i.test(key),
      ),
    ).toEqual([]);
    expect(numbers.length).toBeGreaterThan(20);
    for (const value of numbers) {
      // Counts and calendar values only: whole and never negative.
      expect(Number.isInteger(value) && value >= 0).toBe(true);
    }
    expect(JSON.stringify(bodies)).not.toContain('%');
  });

  describe('changes', () => {
    it('moves the next appointment on when one is cancelled, and drops lapsed requests', async () => {
      await t.db.query(
        `update appointments set status = 'cancelled', cancelled_at = now(), cancelled_by = $2,
                cancellation_reason_code = 'clinic_request' where id = $1`,
        [appointments.nextWeek, users.frontDesk],
      );
      const pending = (await get('/parent/dashboard', subjects.parentOne)).selected as {
        nextAppointment: { id: string; status: string };
      };
      expect(pending.nextAppointment).toMatchObject({ id: appointments.childOneRequest, status: 'pending' });

      await t.db.query(
        `update appointments set hold_expires_at = now() - interval '1 minute' where id = $1`,
        [appointments.childOneRequest],
      );
      const none = (await get('/parent/dashboard', subjects.parentOne)).selected as {
        nextAppointment: unknown;
      };
      expect(none.nextAppointment).toBeNull();
      const admin = (await get('/admin/dashboard', subjects.clinicAdmin)) as {
        appointments: { pendingRequests: number };
        queues: Array<{ kind: string; count: number }>;
      };
      expect(admin.appointments.pendingRequests).toBe(0);
      expect(admin.queues).toContainEqual({ kind: 'booking_requests', count: 0 });
    });

    it('drops a child whose link was revoked, rejected or has ended', async () => {
      await t.db.query(
        `update guardian_relationships
            set verification_status = 'revoked', revoked_by = $2, revoked_at = now(), revoked_reason = 'Synthetic reason.'
          where id = $1`,
        [guardianLinks.childFourParentThree, users.frontDesk],
      );
      await t.db.query(
        `update guardian_relationships set valid_from = clinic_today() - 10, valid_until = clinic_today() - 1
          where id = $1`,
        [guardianLinks.childThreeParentThree],
      );
      await t.db.query(
        `update guardian_relationships set verification_status = 'rejected', rejected_reason = 'Synthetic reason.'
          where id = $1`,
        [guardianLinks.childTwoParentTwo],
      );
      for (const subject of [subjects.parentThree, subjects.parentTwo]) {
        expect(await get('/parent/dashboard', subject)).toEqual({ children: [], selected: null });
      }
      for (const patientId of [patients.childThree, patients.childFour]) {
        expectProblem(
          await api.get(`/parent/dashboard?patientId=${patientId}`, api.token(subjects.parentThree)),
          404,
          'not_found',
        );
      }
    });

    it('shows a therapist nothing about patients once their clinical access is revoked', async () => {
      await t.db.query('update therapist_profiles set clinical_access_revoked_at = now() where id = $1', [
        therapists.trainee,
      ]);
      expect(await get('/therapist/dashboard', subjects.traineeTherapist)).toEqual({
        clinicalAccess: 'revoked',
        assignedPatientCount: 0,
        assignedPatients: [],
        today: [],
        upcoming: [],
        activeTaskCount: 0,
        awaitingReviewCount: 0,
        awaitingReview: [],
        recentSubmissions: [],
      });
    });
  });
});
