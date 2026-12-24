import { Api } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { employees, guardianLinks, patients, users } from '../helpers/fixtures';
import { listRoutes, type RouteInfo } from '../helpers/routes';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

/** Response fields that would carry clinical content (plans, notes, tasks, reports, messages). */
const CLINICAL_KEYS = new Set([
  'internalObservations',
  'parentSummary',
  'observations',
  'instructions',
  'diagnosis',
  'diagnoses',
  'clinicalNotes',
  'clinicalNote',
  'noteBody',
  'therapyPlan',
  'therapyPlans',
  'goals',
  'tasks',
  'submissions',
  'feedback',
  'progressReports',
  'reports',
  'messages',
  'messageBody',
  'assessment',
  'riskScore',
]);

// Every clinical text the dev seed holds: none of it may appear in a response to an admin account.
const CLINICAL_TEXT = `
  select v from (
    select unnest(array[title, parent_summary, internal_observations]) as v from therapy_plans
    union all select unnest(array[description, parent_description]) from therapy_plan_goals
    union all select unnest(array[title, instructions]) from therapy_tasks
    union all select observations from task_submissions
    union all select body from task_feedback
    union all select body from clinical_notes
    union all select unnest(array[title, body]) from progress_reports
    union all select body from messages
  ) texts
  where v is not null and length(v) >= 8`;

const ADMIN_SUBJECTS = [subjects.superAdmin, subjects.clinicAdmin, subjects.frontDesk];

/** Therapist and parent routes: refused to other account types whatever permissions they hold. */
const ownAccountTypeOnly = (route: RouteInfo) => /^\/(therapist|parent)\//.test(route.path);

/** Every string and every key of a JSON value. */
function walk(value: unknown, strings: string[], keys: string[]): void {
  if (typeof value === 'string') {
    strings.push(value);
  } else if (Array.isArray(value)) {
    value.forEach((item) => walk(item, strings, keys));
  } else if (value !== null && typeof value === 'object') {
    for (const [key, item] of Object.entries(value)) {
      keys.push(key);
      walk(item, strings, keys);
    }
  }
}

describe('Admin isolation (E8): admin accounts never receive clinical content', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let routes: RouteInfo[];
  let clinicalText: string[];
  let adminPermissions: Set<string>;
  let ids: Record<string, string>;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    routes = listRoutes(testApp.app).filter((route) => route.method === 'GET');
    clinicalText = (await t.db.query<{ v: string }>(CLINICAL_TEXT)).rows.map((row) => row.v);
    adminPermissions = new Set(
      (
        await t.db.query<{ key: string }>(
          `select distinct p.key from role_permissions rp
             join roles r on r.id = rp.role_id
             join permissions p on p.id = rp.permission_id
            where r.account_type = 'admin'`,
        )
      ).rows.map((row) => row.key),
    );
    const service = await t.db.query<{ id: string }>(
      "select id from services where code = 'speech_language_therapy'",
    );
    const listed = await api.get('/directory/employees', api.token(subjects.clinicAdmin));
    ids = {
      '/admin/employees/:id': employees.speechTherapist,
      '/admin/guardian-links/:id': guardianLinks.childOneParentOne,
      '/admin/parents/:userId': users.parentOne,
      '/admin/patients/:id': patients.childOne,
      '/admin/services/:id': service.rows[0]!.id,
      '/directory/employees/:id': (listed.body as { items: Array<{ id: string }> }).items[0]!.id,
    };
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('has clinical content in the database to look for, and would notice it in a response', () => {
    expect(clinicalText.length).toBeGreaterThanOrEqual(8);
    const strings: string[] = [];
    const keys: string[] = [];
    walk({ items: [{ summary: `Seen: ${clinicalText[0]!}`, parentSummary: null }] }, strings, keys);
    expect(clinicalText.filter((text) => strings.some((value) => value.includes(text)))).toEqual([
      clinicalText[0],
    ]);
    expect(keys.filter((key) => CLINICAL_KEYS.has(key))).toEqual(['parentSummary']);
  });

  it('answers every GET route an admin account may call without clinical content', async () => {
    const reachable = (route: RouteInfo) => {
      const policy = route.policy;
      if (!policy || ownAccountTypeOnly(route)) {
        return false;
      }
      if (policy.kind === 'permissions') {
        return policy.permissions.every((key) => adminPermissions.has(key));
      }
      return policy.kind === 'public' || policy.kind === 'authenticated';
    };
    const scanned: string[] = [];
    for (const route of routes.filter(reachable)) {
      const parameter = route.path.match(/:[A-Za-z]+/);
      const path = parameter ? route.path.replace(parameter[0], ids[route.path] ?? '') : route.path;
      if (parameter && ids[route.path] === undefined) {
        throw new Error(`no id to call ${route.path} with: add one to the map above`);
      }
      let answered = false;
      for (const subject of ADMIN_SUBJECTS) {
        const res = await api.get(path, api.token(subject)).buffer(true);
        if (res.status === 403) {
          continue;
        }
        expect({ route: route.path, subject, status: res.status }).toEqual({
          route: route.path,
          subject,
          status: 200,
        });
        answered = true;
        const strings: string[] = [];
        const keys: string[] = [];
        if (res.type === 'application/json') {
          walk(res.body, strings, keys);
        } else {
          strings.push(res.text);
        }
        expect({ route: route.path, keys: keys.filter((key) => CLINICAL_KEYS.has(key)) }).toEqual({
          route: route.path,
          keys: [],
        });
        const leaked = clinicalText.filter((text) => strings.some((value) => value.includes(text)));
        expect({ route: route.path, subject, leaked }).toEqual({ route: route.path, subject, leaked: [] });
      }
      expect({ route: route.path, answered }).toEqual({ route: route.path, answered: true });
      scanned.push(route.path);
    }
    // The routes M04 adds for administrators are among those scanned.
    for (const path of [
      '/admin/patients/:id',
      '/admin/guardian-links/:id',
      '/admin/parents/:userId',
      '/admin/employees/:id',
      '/admin/assignments',
      '/admin/therapists',
      '/admin/services',
      '/admin/clinic-settings',
      '/admin/holidays',
      '/admin/audit-logs',
      '/admin/audit-logs/export',
    ]) {
      expect(scanned).toContain(path);
    }
  });

  it('refuses admin accounts every therapist and parent route', async () => {
    const clinical = routes.filter(
      (route) =>
        ownAccountTypeOnly(route) ||
        (route.policy?.kind === 'permissions' &&
          route.policy.permissions.some((key) => !adminPermissions.has(key))),
    );
    expect(clinical.map((route) => route.path)).toEqual(
      expect.arrayContaining([
        '/therapist/patients',
        '/therapist/patients/:patientId',
        '/therapist/profile',
        '/parent/children',
      ]),
    );
    for (const route of clinical) {
      const path = route.path.replace(/:[A-Za-z]+/, patients.childOne);
      for (const subject of ADMIN_SUBJECTS) {
        const res = await api.get(path, api.token(subject));
        expect({ route: route.path, subject, status: res.status }).toEqual({
          route: route.path,
          subject,
          status: 403,
        });
      }
    }
  });
});
