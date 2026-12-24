import { ago, Api, expectProblem, MINUTE } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { employees, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

/** Dev seed 0004. */
const seeded = {
  occupationalTherapist: '00000000-0002-4000-8000-000000000007',
  coordinator: '00000000-0002-4000-8000-000000000008',
  pendingChange: '00000000-0015-4000-8000-000000000001',
} as const;

interface Employee {
  id: string;
  version: number;
  fullName: string;
  isClinical: boolean;
  employmentStatus: string;
  directoryPublished: boolean;
  clinicalAccess: string | null;
  account: { userId: string; status: string; roles: string[] } | null;
  credentials: Record<string, number>;
  credentialList: Array<{
    id: string;
    status: string;
    showInDirectory: boolean;
    credentialNumber: string | null;
  }>;
  services: Array<{ code: string }>;
  therapist: { therapistProfileId: string; specializations: string[]; clinicalAccess: string } | null;
  profileChange: { id: string; status: string } | null;
  pendingProfileChange: boolean;
  leftOn: string | null;
  bio: string | null;
}

/** Fields a directory entry may have: anything else would be a leak (COM-08, E4). */
const DIRECTORY_FIELDS = [
  'bio',
  'category',
  'consultationModes',
  'credentials',
  'designation',
  'displayName',
  'experienceYears',
  'id',
  'isClinical',
  'languages',
  'services',
  'specializations',
];

describe('Employees (/admin/employees, /admin/profile-changes, /therapist/profile, /directory)', () => {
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

  const auditActions = async (entityId: string) =>
    (
      await t.db.query<{ action: string }>('select action from audit_logs where entity_id = $1 order by id', [
        entityId,
      ])
    ).rows.map((row) => row.action);

  describe('access', () => {
    it.each([
      ['get', '/admin/employees'],
      ['post', '/admin/employees'],
      ['get', `/admin/employees/${employees.speechTherapist}`],
      ['patch', `/admin/employees/${employees.speechTherapist}`],
      ['get', '/admin/profile-changes'],
      ['post', `/admin/profile-changes/${seeded.pendingChange}/approve`],
    ] as const)('%s %s needs employees.manage', async (method, path) => {
      const send = (token?: string) =>
        method === 'get'
          ? api.get(path, token)
          : method === 'post'
            ? api.post(path, token, {})
            : api.patch(path, token, {});
      expectProblem(await send(), 401, 'authentication_required');
      for (const subject of [
        subjects.frontDesk,
        subjects.superAdmin,
        subjects.speechTherapist,
        subjects.parentOne,
      ]) {
        expectProblem(await send(api.token(subject)), 403, 'forbidden');
      }
    });

    it('lets every account type read the directory, nobody without a sign-in', async () => {
      expectProblem(await api.get('/directory/employees'), 401, 'authentication_required');
      for (const subject of [subjects.parentOne, subjects.speechTherapist, subjects.frontDesk]) {
        expect((await api.get('/directory/employees', api.token(subject))).status).toBe(200);
      }
    });

    it('keeps the professional profile to therapist accounts', async () => {
      expectProblem(await api.get('/therapist/profile', api.token(subjects.parentOne)), 403, 'forbidden');
      expectProblem(await api.get('/therapist/profile', admin), 403, 'forbidden');
      expectProblem(await api.patch('/therapist/profile', admin, { bio: 'x' }), 403, 'forbidden');
    });
  });

  describe('administration', () => {
    it('lists employees by name with filters and pages', async () => {
      const all = await api.get('/admin/employees', admin);
      expect(all.status).toBe(200);
      const names = (all.body as { items: Employee[] }).items.map((item) => item.fullName);
      // Database order of lower(full_name): code points (C collation), not the locale's order.
      expect(names).toEqual([...names].sort((a, b) => (a.toLowerCase() < b.toLowerCase() ? -1 : 1)));
      expect(names).toContain('Sample Occupational Therapist');

      const first = await api.get('/admin/employees?limit=2', admin);
      const second = await api.get(
        `/admin/employees?limit=2&cursor=${(first.body as { nextCursor: string }).nextCursor}`,
        admin,
      );
      const firstIds = (first.body as { items: Employee[] }).items.map((item) => item.id);
      const secondIds = (second.body as { items: Employee[] }).items.map((item) => item.id);
      expect(firstIds).toHaveLength(2);
      expect(secondIds.some((id) => firstIds.includes(id))).toBe(false);

      const clinical = await api.get('/admin/employees?isClinical=false', admin);
      expect((clinical.body as { items: Employee[] }).items.every((item) => !item.isClinical)).toBe(true);
      const search = await api.get('/admin/employees?q=occupational', admin);
      expect((search.body as { items: Employee[] }).items.map((item) => item.id)).toEqual([
        seeded.occupationalTherapist,
      ]);
      const byService = await api.get('/admin/employees?serviceCode=speech_language_therapy', admin);
      expect((byService.body as { items: Employee[] }).items.map((item) => item.id)).toEqual([
        employees.speechTherapist,
      ]);
      expectProblem(await api.get('/admin/employees?isClinical=maybe', admin), 422, 'validation_failed');
      expectProblem(await api.get('/admin/employees?cursor=bad', admin), 400, 'bad_request');
    });

    it('shows each status separately: account, invitation, credentials, directory, clinical access', async () => {
      const speech = (await api.get(`/admin/employees/${employees.speechTherapist}`, admin)).body as Employee;
      expect(speech).toMatchObject({
        account: { userId: users.speechTherapist, status: 'active', roles: ['therapist'] },
        directoryPublished: true,
        clinicalAccess: 'approved',
        credentials: { verified: 1, unverified: 0, rejected: 0, expired: 0 },
        pendingProfileChange: true,
        profileChange: { id: seeded.pendingChange, status: 'pending' },
      });
      const occupational = (await api.get(`/admin/employees/${seeded.occupationalTherapist}`, admin))
        .body as Employee;
      expect(occupational).toMatchObject({
        account: null,
        directoryPublished: false,
        clinicalAccess: 'pending',
      });
      expectProblem(
        await api.get('/admin/employees/00000000-0002-4000-8000-0000000000ff', admin),
        404,
        'not_found',
      );
    });

    it('creates an employee without granting clinical access or publishing anything', async () => {
      const created = await api.post('/admin/employees', admin, {
        fullName: 'Sample Created Educator',
        designation: 'Special Educator',
        category: 'special_educator',
        isClinical: true,
        employeeCode: 'TEST-101',
        workEmail: 'sample.created.educator@example.com',
        languages: ['en', 'te'],
      });
      expect(created.status).toBe(201);
      const employee = created.body as Employee;
      expect(created.headers.etag).toBe('"1"');
      expect(employee).toMatchObject({
        version: 1,
        isClinical: true,
        account: null,
        directoryPublished: false,
        clinicalAccess: 'pending',
        therapist: { specializations: [], clinicalAccess: 'pending' },
      });
      expect(await auditActions(employee.id)).toEqual(['employee.create']);

      expectProblem(
        await api.post('/admin/employees', admin, {
          fullName: 'Sample Duplicate Code',
          designation: 'Special Educator',
          category: 'special_educator',
          isClinical: false,
          employeeCode: 'TEST-101',
          languages: ['en'],
        }),
        409,
        'already_exists',
      );
      expectProblem(
        await api.post('/admin/employees', admin, {
          fullName: 'Sample Invalid',
          designation: 'Special Educator',
          category: 'astronaut',
          isClinical: false,
          languages: ['fr'],
          salary: 1,
        }),
        422,
        'validation_failed',
      );
    });

    it('updates with If-Match: 428 without, 412 when stale, a new version and ETag when current', async () => {
      const path = `/admin/employees/${seeded.coordinator}`;
      const before = (await api.get(path, admin)).body as Employee;
      expectProblem(
        await api.patch(path, admin, { designation: 'Centre Lead' }),
        428,
        'precondition_required',
      );
      expectProblem(
        await api.patch(
          path,
          admin,
          { designation: 'Centre Lead' },
          { 'If-Match': `"${before.version + 5}"` },
        ),
        412,
        'precondition_failed',
      );
      const updated = await api.patch(
        path,
        admin,
        { designation: 'Centre Lead', bio: null },
        {
          'If-Match': `"${before.version}"`,
        },
      );
      expect(updated.status).toBe(200);
      expect(updated.headers.etag).toBe(`"${before.version + 1}"`);
      expect(updated.body).toMatchObject({
        designation: 'Centre Lead',
        bio: null,
        version: before.version + 1,
      });
      expectProblem(
        await api.patch(path, admin, { fullName: null }, { 'If-Match': `"${before.version + 1}"` }),
        422,
        'validation_failed',
      );
      expectProblem(
        await api.patch(path, admin, {}, { 'If-Match': `"${before.version + 1}"` }),
        422,
        'validation_failed',
      );
      expectProblem(
        await api.patch(
          path,
          admin,
          { specializations: ['Planning'] },
          { 'If-Match': `"${before.version + 1}"` },
        ),
        422,
        'rule_violated',
      );

      const occupational = (await api.get(`/admin/employees/${seeded.occupationalTherapist}`, admin))
        .body as Employee;
      expectProblem(
        await api.patch(
          `/admin/employees/${seeded.occupationalTherapist}`,
          admin,
          { isClinical: false },
          {
            'If-Match': `"${occupational.version}"`,
          },
        ),
        422,
        'rule_violated',
      );

      // A change to therapist fields alone still moves the employee's version.
      const therapistOnly = await api.patch(
        `/admin/employees/${seeded.occupationalTherapist}`,
        admin,
        { specializations: ['Sensory integration', 'Handwriting support'] },
        { 'If-Match': `"${occupational.version}"` },
      );
      expect(therapistOnly.status).toBe(200);
      expect(therapistOnly.headers.etag).toBe(`"${occupational.version + 1}"`);
      expectProblem(
        await api.patch(
          `/admin/employees/${seeded.occupationalTherapist}`,
          admin,
          { consultationModes: ['online'] },
          { 'If-Match': `"${occupational.version}"` },
        ),
        412,
        'precondition_failed',
      );
    });

    it('associates active services; clinical ones only with clinical staff', async () => {
      const path = `/admin/employees/${seeded.occupationalTherapist}/services`;
      const set = await api.put(path, admin, {
        serviceCodes: ['occupational_therapy', 'early_intervention'],
      });
      expect(set.status).toBe(200);
      expect((set.body as Employee).services.map((service) => service.code).sort()).toEqual([
        'early_intervention',
        'occupational_therapy',
      ]);
      const reduced = await api.put(path, admin, { serviceCodes: ['occupational_therapy'] });
      expect((reduced.body as Employee).services.map((service) => service.code)).toEqual([
        'occupational_therapy',
      ]);
      expectProblem(
        await api.put(path, admin, { serviceCodes: ['no_such_service'] }),
        422,
        'invalid_reference',
      );
      expectProblem(
        await api.put(`/admin/employees/${seeded.coordinator}/services`, admin, {
          serviceCodes: ['memory_clinic'],
        }),
        422,
        'rule_violated',
      );
      const programme = await api.put(`/admin/employees/${seeded.coordinator}/services`, admin, {
        serviceCodes: ['school_workshops'],
      });
      expect(programme.status).toBe(200);
    });

    it('verifies credentials; any later edit makes them unverified and hidden again', async () => {
      const base = `/admin/employees/${seeded.occupationalTherapist}/credentials`;
      const added = await api.post(base, admin, {
        type: 'degree',
        title: 'Sample degree in occupational therapy',
        issuingBody: 'Sample University',
        credentialNumber: 'SAMPLE-OT-1',
      });
      expect(added.status).toBe(201);
      const credential = (added.body as Employee).credentialList[0]!;
      expect(credential).toMatchObject({ status: 'unverified', showInDirectory: false });

      const verified = await api.post(`${base}/${credential.id}/verify`, admin, { showInDirectory: true });
      expect((verified.body as Employee).credentialList[0]).toMatchObject({
        status: 'verified',
        showInDirectory: true,
      });
      expect((verified.body as Employee).credentials.verified).toBe(1);

      const edited = await api.patch(`${base}/${credential.id}`, admin, {
        title: 'Sample degree, corrected',
      });
      expect((edited.body as Employee).credentialList[0]).toMatchObject({
        status: 'unverified',
        showInDirectory: false,
      });

      const rejected = await api.post(`${base}/${credential.id}/reject`, admin);
      expect((rejected.body as Employee).credentialList[0]!.status).toBe('rejected');
      expectProblem(
        await api.post(`${base}/00000000-0000-4000-8000-0000000000ff/verify`, admin, {
          showInDirectory: false,
        }),
        404,
        'not_found',
      );
      expect(await auditActions(credential.id)).toEqual([
        'credential.create',
        'credential.verify',
        'credential.update',
        'credential.reject',
      ]);
    });

    it('publishes and unpublishes directory profiles', async () => {
      const path = `/admin/employees/${seeded.occupationalTherapist}/directory`;
      expectProblem(
        await api.get(`/directory/employees/${seeded.occupationalTherapist}`, admin),
        404,
        'not_found',
      );
      expectProblem(await api.post(`${path}/unpublish`, admin), 409, 'invalid_status_change');
      const published = await api.post(`${path}/publish`, admin);
      expect((published.body as Employee).directoryPublished).toBe(true);
      expect((await api.get(`/directory/employees/${seeded.occupationalTherapist}`, admin)).status).toBe(200);
      const unpublished = await api.post(`${path}/unpublish`, admin);
      expect((unpublished.body as Employee).directoryPublished).toBe(false);
      expectProblem(
        await api.get(`/directory/employees/${seeded.occupationalTherapist}`, admin),
        404,
        'not_found',
      );
    });

    it('takes inactive employees out of the directory and refuses to publish them', async () => {
      const created = (
        await api.post('/admin/employees', admin, {
          fullName: 'Sample Leaving Coordinator',
          designation: 'Coordinator',
          category: 'administration',
          isClinical: false,
          languages: ['en'],
        })
      ).body as Employee;
      await api.post(`/admin/employees/${created.id}/directory/publish`, admin);
      expect((await api.get(`/directory/employees/${created.id}`, admin)).status).toBe(200);
      const inactive = await api.post(`/admin/employees/${created.id}/employment`, admin, {
        status: 'inactive',
      });
      expect(inactive.body).toMatchObject({ employmentStatus: 'inactive', directoryPublished: true });
      expect((inactive.body as Employee).leftOn).toMatch(/^\d{4}-\d{2}-\d{2}$/);
      expectProblem(await api.get(`/directory/employees/${created.id}`, admin), 404, 'not_found');
      expectProblem(
        await api.post(`/admin/employees/${created.id}/directory/publish`, admin),
        409,
        'employee_inactive',
      );
      const back = await api.post(`/admin/employees/${created.id}/employment`, admin, { status: 'active' });
      expect(back.body).toMatchObject({ employmentStatus: 'active', leftOn: null });
    });
  });

  describe('accounts', () => {
    it('suspends and reactivates with step-up; a suspended account is refused and leaves the directory', async () => {
      const path = `/admin/employees/${employees.traineeTherapist}/account`;
      expectProblem(
        await api.post(`${path}/suspend`, api.token(subjects.clinicAdmin, { authTime: ago(10 * MINUTE) })),
        401,
        'reauthentication_required',
      );
      await t.db.query(
        `update employee_profiles set directory_visible = true, directory_approved_by = $2, directory_approved_at = now()
          where id = $1`,
        [employees.traineeTherapist, users.clinicAdmin],
      );
      expect((await api.get(`/directory/employees/${employees.traineeTherapist}`, admin)).status).toBe(200);

      const suspended = await api.post(`${path}/suspend`, admin);
      expect(suspended.status).toBe(200);
      expect((suspended.body as Employee).account?.status).toBe('suspended');
      expectProblem(await api.get('/me', api.token(subjects.traineeTherapist)), 401, 'account_inactive');
      expectProblem(
        await api.get(`/directory/employees/${employees.traineeTherapist}`, admin),
        404,
        'not_found',
      );
      expectProblem(await api.post(`${path}/suspend`, admin), 409, 'invalid_status_change');

      const reactivated = await api.post(`${path}/reactivate`, admin);
      expect((reactivated.body as Employee).account?.status).toBe('active');
      expect((await api.get('/me', api.token(subjects.traineeTherapist))).status).toBe(200);
      expectProblem(await api.post(`${path}/reactivate`, admin), 409, 'invalid_status_change');
      expect(await auditActions(users.traineeTherapist)).toEqual(['account.suspend', 'account.reactivate']);
    });

    it('leaves super administrators to security administration and nobody changes their own account', async () => {
      const superAdminEmployee = await t.db.query<{ id: string }>(
        `insert into employee_profiles (user_id, branch_id, full_name, designation, directory_category)
         select $1, id, 'Sample Super Admin', 'Security Administrator', 'administration'
           from clinic_branches where code = 'nizampet' returning id`,
        [users.superAdmin],
      );
      const clinicAdminEmployee = await t.db.query<{ id: string }>(
        `insert into employee_profiles (user_id, branch_id, full_name, designation, directory_category)
         select $1, id, 'Sample Clinic Admin', 'Clinic Administrator', 'administration'
           from clinic_branches where code = 'nizampet' returning id`,
        [users.clinicAdmin],
      );
      expectProblem(
        await api.post(`/admin/employees/${superAdminEmployee.rows[0]!.id}/account/suspend`, admin),
        403,
        'approval_required',
      );
      expectProblem(
        await api.post(`/admin/employees/${clinicAdminEmployee.rows[0]!.id}/account/suspend`, admin),
        403,
        'approval_required',
      );
      expectProblem(
        await api.post(`/admin/employees/${seeded.occupationalTherapist}/account/suspend`, admin),
        409,
        'conflict',
      );
    });

    it('deactivates staff accounts only with users.manage_security and step-up, never the last clinical director', async () => {
      const superAdmin = api.token(subjects.superAdmin);
      const reason = { reason: 'Sample: left the clinic.' };
      expectProblem(
        await api.post(`/admin/users/${users.frontDesk}/deactivate`, admin, reason),
        403,
        'forbidden',
      );
      expectProblem(
        await api.post(
          `/admin/users/${users.frontDesk}/deactivate`,
          api.token(subjects.superAdmin, { authTime: ago(10 * MINUTE) }),
          reason,
        ),
        401,
        'reauthentication_required',
      );
      expectProblem(
        await api.post(`/admin/users/${users.frontDesk}/deactivate`, superAdmin, {}),
        422,
        'validation_failed',
      );
      expectProblem(
        await api.post(`/admin/users/${users.parentOne}/deactivate`, superAdmin, reason),
        422,
        'account_type_mismatch',
      );
      expectProblem(
        await api.post(`/admin/users/${users.clinicalDirector}/deactivate`, superAdmin, reason),
        409,
        'conflict',
      );
      expectProblem(
        await api.post(`/admin/users/${users.superAdmin}/deactivate`, superAdmin, reason),
        403,
        'approval_required',
      );
      expectProblem(
        await api.post('/admin/users/00000000-0001-4000-8000-0000000000ff/deactivate', superAdmin, reason),
        404,
        'not_found',
      );

      const revokedBefore = testApp.identities.revokedSubjects.length;
      const deactivated = await api.post(`/admin/users/${users.frontDesk}/deactivate`, superAdmin, reason);
      expect(deactivated.status).toBe(200);
      expect(deactivated.body).toEqual({ userId: users.frontDesk, status: 'deactivated' });
      expect(testApp.identities.revokedSubjects.slice(revokedBefore)).toEqual([subjects.frontDesk]);
      expectProblem(await api.get('/me', api.token(subjects.frontDesk)), 401, 'account_inactive');
      expectProblem(
        await api.post(`/admin/users/${users.frontDesk}/deactivate`, superAdmin, reason),
        409,
        'account_deactivated',
      );
      const stored = await t.db.query<{ deactivation_reason: string; tokens_valid_after: Date | null }>(
        'select deactivation_reason, tokens_valid_after from users where id = $1',
        [users.frontDesk],
      );
      expect(stored.rows[0]).toMatchObject({ deactivation_reason: 'Sample: left the clinic.' });
      expect(stored.rows[0]!.tokens_valid_after).not.toBeNull();
    });
  });

  describe('professional profile changes', () => {
    it('stay invisible to families until an admin approves them', async () => {
      const therapist = api.token(subjects.speechTherapist);
      const own = await api.get('/therapist/profile', therapist);
      expect(own.status).toBe(200);
      expect(own.body).toMatchObject({
        employeeProfileId: employees.speechTherapist,
        directoryPublished: true,
        current: { bio: 'Synthetic profile for development.' },
        pendingChange: { id: seeded.pendingChange },
      });

      const proposal = await api.patch('/therapist/profile', therapist, {
        bio: 'Sample biography proposed in a test.',
        specializations: ['Speech and language', 'Stammering support'],
      });
      expect(proposal.status).toBe(200);
      const pending = (
        proposal.body as { pendingChange: { id: string; proposed: { bio: string; languages: string[] } } }
      ).pendingChange;
      expect(pending.id).not.toBe(seeded.pendingChange);
      expect(pending.proposed).toMatchObject({
        bio: 'Sample biography proposed in a test.',
        languages: ['en', 'te'],
      });
      const replaced = await t.db.query<{ status: string }>(
        'select status from employee_profile_changes where id = $1',
        [seeded.pendingChange],
      );
      expect(replaced.rows[0]!.status).toBe('withdrawn');

      const directoryBefore = await api.get(
        `/directory/employees/${employees.speechTherapist}`,
        api.token(subjects.parentOne),
      );
      expect((directoryBefore.body as { bio: string }).bio).toBe('Synthetic profile for development.');

      expectProblem(
        await api.post(`/admin/profile-changes/${pending.id}/reject`, admin, {}),
        422,
        'validation_failed',
      );
      const queue = await api.get('/admin/profile-changes', admin);
      expect((queue.body as { items: Array<{ id: string }> }).items.map((item) => item.id)).toEqual([
        pending.id,
      ]);
      const approved = await api.post(`/admin/profile-changes/${pending.id}/approve`, admin);
      expect(approved.body).toMatchObject({
        status: 'approved',
        proposed: { bio: 'Sample biography proposed in a test.' },
      });
      expectProblem(
        await api.post(`/admin/profile-changes/${pending.id}/approve`, admin),
        409,
        'invalid_status_change',
      );

      const directoryAfter = await api.get(
        `/directory/employees/${employees.speechTherapist}`,
        api.token(subjects.parentOne),
      );
      expect(directoryAfter.body).toMatchObject({
        bio: 'Sample biography proposed in a test.',
        specializations: ['Speech and language', 'Stammering support'],
      });
      const after = await api.get('/therapist/profile', therapist);
      expect(after.body).toMatchObject({ pendingChange: null, lastDecision: { status: 'approved' } });
    });

    it('can be rejected with a note the therapist sees, or withdrawn', async () => {
      const therapist = api.token(subjects.speechTherapist);
      const proposal = await api.patch('/therapist/profile', therapist, { experienceYears: 9 });
      const id = (proposal.body as { pendingChange: { id: string } }).pendingChange.id;
      const rejected = await api.post(`/admin/profile-changes/${id}/reject`, admin, {
        note: 'Sample: please add more detail.',
      });
      expect(rejected.body).toMatchObject({
        status: 'rejected',
        reviewNote: 'Sample: please add more detail.',
      });
      expect((await api.get('/therapist/profile', therapist)).body).toMatchObject({
        pendingChange: null,
        lastDecision: { status: 'rejected', reviewNote: 'Sample: please add more detail.' },
      });

      expectProblem(await api.delete('/therapist/profile/pending-change', therapist), 404, 'not_found');
      await api.patch('/therapist/profile', therapist, { languages: ['en'] });
      expect((await api.delete('/therapist/profile/pending-change', therapist)).status).toBe(204);
      expectProblem(
        await api.patch('/therapist/profile', therapist, { specializations: ['x'] }),
        422,
        'validation_failed',
      );
      expectProblem(
        await api.patch('/therapist/profile', therapist, { designation: 'Chief' }),
        422,
        'validation_failed',
      );
    });
  });

  describe('directory', () => {
    it('returns approved fields only, never contact details, codes or credential numbers', async () => {
      const response = await api.get('/directory/employees', api.token(subjects.parentOne));
      const items = (response.body as { items: Array<Record<string, unknown>> }).items;
      expect(items.length).toBeGreaterThan(0);
      for (const item of items) {
        expect(Object.keys(item).sort()).toEqual(DIRECTORY_FIELDS);
      }
      const text = JSON.stringify(response.body);
      for (const secret of ['@example.com', 'DEV-00', 'SAMPLE-0001', 'workEmail', 'employeeCode', 'userId']) {
        expect(text).not.toContain(secret);
      }
      const speech = items.find((item) => item.id === employees.speechTherapist)!;
      expect(speech.credentials).toEqual([
        {
          title: 'Sample degree in audiology and speech-language pathology',
          issuingBody: 'Sample University',
        },
      ]);
      // Unpublished in an earlier test.
      expect(items.map((item) => item.id)).not.toContain(seeded.occupationalTherapist);
    });

    it('filters by name, specialisation, service and language, and lists the filter values', async () => {
      const parent = api.token(subjects.parentOne);
      const ids = async (query: string) =>
        (
          (await api.get(`/directory/employees?${query}`, parent)).body as { items: Array<{ id: string }> }
        ).items.map((item) => item.id);
      expect(await ids('q=speech')).toEqual([employees.speechTherapist]);
      expect(await ids('specialization=psychological%20assessment')).toEqual([employees.clinicalDirector]);
      expect(await ids('serviceCode=psychological_assessment')).toEqual([employees.clinicalDirector]);
      expect(await ids('language=hi')).toContain(employees.clinicalDirector);
      expect(await ids('q=%25')).toEqual([]);

      const filters = await api.get('/directory/filters', parent);
      expect(filters.status).toBe(200);
      expect(filters.body).toMatchObject({
        languages: expect.arrayContaining(['en', 'te', 'hi']) as unknown,
      });
      expect((filters.body as { specializations: string[] }).specializations).toContain(
        'Psychological assessment',
      );
      expect(
        (filters.body as { services: Array<{ code: string }> }).services.map((service) => service.code),
      ).toContain('speech_language_therapy');
    });
  });
});
