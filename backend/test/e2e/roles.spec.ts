import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { therapists, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

/** Accounts created for this file. */
const extra = {
  deactivatedAdmin: '00000000-0001-4000-8000-0000000000b1',
  unapprovedTherapist: '00000000-0001-4000-8000-0000000000b2',
  unapprovedEmployee: '00000000-0002-4000-8000-0000000000b2',
} as const;

interface Role {
  key: string;
  accountType: string;
  permissions: string[];
  holderCount: number;
  holders: Array<{ userId: string; fullName: string; status: string; grantedBy: string | null }>;
}

describe('Roles (/admin/roles, /admin/users/{id}/roles, /therapist/staff/{id}/clinical-roles)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;

  const rolesPath = (userId: string, roleKey?: string) =>
    `/admin/users/${userId}/roles${roleKey ? `/${roleKey}` : ''}`;
  const clinicalPath = (userId: string, roleKey?: string) =>
    `/therapist/staff/${userId}/clinical-roles${roleKey ? `/${roleKey}` : ''}`;
  const outcome = (response: { status: number; body: unknown }) =>
    `${response.status} ${(response.body as { code?: string }).code ?? ''}`.trim();

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    await t.db.query(
      `insert into users (id, auth_subject, account_type, email, email_verified_at, full_name, status) values
         ($1, 'sample-deactivated-admin', 'admin', 'sample.deactivated.admin@example.com', now(), 'Sample Deactivated Admin', 'active'),
         ($2, 'sample-unapproved-therapist', 'therapist', 'sample.unapproved@example.com', now(), 'Sample Unapproved Therapist', 'active')`,
      [extra.deactivatedAdmin, extra.unapprovedTherapist],
    );
    await t.db.query(
      "update users set status = 'deactivated', deactivated_at = now(), deactivation_reason = 'Sample' where id = $1",
      [extra.deactivatedAdmin],
    );
    await t.db.query(
      `insert into employee_profiles (id, user_id, branch_id, full_name, designation, directory_category, is_clinical)
       select $1, $2, id, 'Sample Unapproved Therapist', 'Special Educator', 'special_educator', true
         from clinic_branches where code = 'nizampet'`,
      [extra.unapprovedEmployee, extra.unapprovedTherapist],
    );
    await t.db.query('insert into therapist_profiles (employee_profile_id) values ($1)', [
      extra.unapprovedEmployee,
    ]);
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('lists every role with its permissions, and the staff who hold it', async () => {
    const response = await api.get('/admin/roles', api.token(subjects.clinicAdmin));
    expect(response.status).toBe(200);
    const roles = (response.body as { items: Role[] }).items;
    expect(roles.map((role) => role.key)).toEqual([
      'billing_officer',
      'clinic_admin',
      'front_desk',
      'super_admin',
      'parent',
      'clinical_director',
      'clinical_supervisor',
      'therapist',
    ]);
    const byKey = new Map(roles.map((role) => [role.key, role]));
    // Parents are counted, never listed.
    expect(byKey.get('parent')).toMatchObject({ accountType: 'parent', holderCount: 2, holders: [] });
    expect(byKey.get('super_admin')?.holders).toEqual([
      {
        userId: users.superAdmin,
        fullName: 'Sample Super Admin',
        status: 'active',
        grantedAt: expect.any(String) as unknown,
        grantedBy: null,
      },
    ]);
    expect(byKey.get('therapist')?.holders.map((holder) => holder.userId)).toEqual([
      users.clinicalDirector,
      users.speechTherapist,
      users.traineeTherapist,
    ]);
    // No admin or parent role holds a clinical permission.
    const { rows } = await t.db.query<{ key: string }>(
      "select key from permissions where allowed_account_types = '{therapist}'",
    );
    const clinical = new Set(rows.map((row) => row.key));
    for (const role of roles.filter((r) => r.accountType !== 'therapist')) {
      expect(
        role.permissions.filter((key) => clinical.has(key)),
        role.key,
      ).toEqual([]);
    }
  });

  it('grants and revokes the roles an admin may grant, applied on the next request', async () => {
    const superAdmin = api.token(subjects.superAdmin);
    const granted = await api.post(rolesPath(users.frontDesk), superAdmin, { roleKey: 'billing_officer' });
    expect(granted.status).toBe(201);
    expect(granted.body).toEqual({ userId: users.frontDesk, roles: ['billing_officer', 'front_desk'] });
    expectProblem(
      await api.post(rolesPath(users.frontDesk), superAdmin, { roleKey: 'billing_officer' }),
      409,
      'already_exists',
    );
    const me = await api.get('/me', api.token(subjects.frontDesk));
    expect((me.body as { permissions: string[] }).permissions).toContain('billing.manage');

    const revoked = await api.delete(rolesPath(users.frontDesk, 'billing_officer'), superAdmin);
    expect(revoked.status).toBe(200);
    expect(revoked.body).toEqual({ userId: users.frontDesk, roles: ['front_desk'] });
    expectProblem(
      await api.delete(rolesPath(users.frontDesk, 'billing_officer'), superAdmin),
      404,
      'not_found',
    );

    // The base therapist role is an ordinary role; clinical access still needs the director.
    const therapist = await api.post(rolesPath(extra.unapprovedTherapist), superAdmin, {
      roleKey: 'therapist',
    });
    expect(therapist.body).toEqual({ userId: extra.unapprovedTherapist, roles: ['therapist'] });

    const { rows } = await t.db.query(
      `select action, actor_user_id, entity_id, details from audit_logs
        where action in ('role.grant', 'role.revoke') order by id`,
    );
    expect(rows).toEqual([
      {
        action: 'role.grant',
        actor_user_id: users.superAdmin,
        entity_id: users.frontDesk,
        details: { role: 'billing_officer' },
      },
      {
        action: 'role.revoke',
        actor_user_id: users.superAdmin,
        entity_id: users.frontDesk,
        details: { role: 'billing_officer' },
      },
      {
        action: 'role.grant',
        actor_user_id: users.superAdmin,
        entity_id: extra.unapprovedTherapist,
        details: { role: 'therapist' },
      },
    ]);
  });

  it('refuses roles outside its scope, one’s own roles and roles of another account type', async () => {
    const superAdmin = api.token(subjects.superAdmin);
    const cases: Array<[Promise<{ status: number; body: unknown }>, string]> = [
      [
        api.post(rolesPath(users.speechTherapist), superAdmin, { roleKey: 'clinical_supervisor' }),
        '422 role_not_grantable',
      ],
      [
        api.post(rolesPath(users.speechTherapist), superAdmin, { roleKey: 'clinical_director' }),
        '422 role_not_grantable',
      ],
      [api.post(rolesPath(users.parentTwo), superAdmin, { roleKey: 'parent' }), '422 role_not_grantable'],
      [api.delete(rolesPath(users.parentOne, 'parent'), superAdmin), '422 role_not_grantable'],
      [
        api.delete(rolesPath(users.clinicalDirector, 'clinical_director'), superAdmin),
        '422 role_not_grantable',
      ],
      [
        api.post(rolesPath(users.superAdmin), superAdmin, { roleKey: 'billing_officer' }),
        '403 approval_required',
      ],
      [api.delete(rolesPath(users.superAdmin, 'super_admin'), superAdmin), '403 approval_required'],
      [
        api.post(rolesPath(users.speechTherapist), superAdmin, { roleKey: 'front_desk' }),
        '422 account_type_mismatch',
      ],
      [
        api.post(rolesPath(users.parentOne), superAdmin, { roleKey: 'front_desk' }),
        '422 account_type_mismatch',
      ],
      [
        api.post(rolesPath(users.clinicAdmin), superAdmin, { roleKey: 'therapist' }),
        '422 account_type_mismatch',
      ],
      [
        api.post(rolesPath(extra.deactivatedAdmin), superAdmin, { roleKey: 'front_desk' }),
        '409 account_deactivated',
      ],
      [
        api.post(rolesPath(users.frontDesk), superAdmin, { roleKey: 'no_such_role' }),
        '422 invalid_reference',
      ],
      [api.delete(rolesPath(users.frontDesk, 'no_such_role'), superAdmin), '404 not_found'],
      [api.delete(rolesPath(users.frontDesk, 'Not-A-Key!'), superAdmin), '404 not_found'],
      [
        api.post(rolesPath('00000000-0000-4000-8000-000000000000'), superAdmin, { roleKey: 'front_desk' }),
        '404 not_found',
      ],
      [api.post(rolesPath('not-a-uuid'), superAdmin, { roleKey: 'front_desk' }), '400 bad_request'],
      [api.post(rolesPath(users.frontDesk), superAdmin, { roleKey: 'Front Desk' }), '422 validation_failed'],
      [
        api.post(rolesPath(users.frontDesk), superAdmin, { roleKey: 'front_desk', grantedBy: null }),
        '422 validation_failed',
      ],
    ];
    for (const [call, expected] of cases) {
      expect(outcome(await call)).toBe(expected);
    }
    const { rows } = await t.db.query(
      "select count(*) as count from audit_logs where action in ('role.grant', 'role.revoke')",
    );
    expect(rows).toEqual([{ count: 3 }]);
  });

  it('lets only an active clinical director grant clinical roles, to approved therapists', async () => {
    const director = api.token(subjects.clinicalDirector);
    const granted = await api.post(clinicalPath(users.speechTherapist), director, {
      roleKey: 'clinical_supervisor',
    });
    expect(granted.status).toBe(201);
    expect(granted.body).toEqual({
      userId: users.speechTherapist,
      roles: ['clinical_supervisor', 'therapist'],
    });
    expectProblem(
      await api.post(clinicalPath(users.speechTherapist), director, { roleKey: 'clinical_supervisor' }),
      409,
      'already_exists',
    );
    const me = await api.get('/me', api.token(subjects.speechTherapist));
    expect((me.body as { permissions: string[] }).permissions).toContain('supervision.review');
    const revoked = await api.delete(clinicalPath(users.speechTherapist, 'clinical_supervisor'), director);
    expect(revoked.body).toEqual({ userId: users.speechTherapist, roles: ['therapist'] });
    expectProblem(
      await api.delete(clinicalPath(users.speechTherapist, 'clinical_supervisor'), director),
      404,
      'not_found',
    );

    const cases: Array<[Promise<{ status: number; body: unknown }>, string]> = [
      [
        api.post(clinicalPath(users.speechTherapist), director, { roleKey: 'therapist' }),
        '422 role_not_grantable',
      ],
      [
        api.post(clinicalPath(users.frontDesk), director, { roleKey: 'front_desk' }),
        '422 role_not_grantable',
      ],
      [
        api.post(clinicalPath(users.clinicAdmin), director, { roleKey: 'clinical_supervisor' }),
        '422 account_type_mismatch',
      ],
      [
        api.post(clinicalPath(users.parentOne), director, { roleKey: 'clinical_supervisor' }),
        '422 account_type_mismatch',
      ],
      [
        api.post(clinicalPath(extra.unapprovedTherapist), director, { roleKey: 'clinical_supervisor' }),
        '409 clinical_access_not_approved',
      ],
      [
        api.delete(clinicalPath(users.clinicalDirector, 'clinical_director'), director),
        '403 approval_required',
      ],
      [
        api.post(clinicalPath('00000000-0000-4000-8000-000000000000'), director, {
          roleKey: 'clinical_supervisor',
        }),
        '404 not_found',
      ],
    ];
    for (const [call, expected] of cases) {
      expect(outcome(await call)).toBe(expected);
    }
  });

  it('refuses a director whose own clinical access was revoked, for grants and revocations', async () => {
    const director = api.token(subjects.clinicalDirector);
    const granted = await api.post(clinicalPath(users.traineeTherapist), director, {
      roleKey: 'clinical_supervisor',
    });
    expect(granted.status).toBe(201);
    await t.db.query('update therapist_profiles set clinical_access_revoked_at = now() where id = $1', [
      therapists.clinicalDirector,
    ]);
    try {
      expectProblem(
        await api.post(clinicalPath(users.speechTherapist), director, { roleKey: 'clinical_supervisor' }),
        403,
        'approval_required',
      );
      // Revoking has no database rule behind it: the API's own check must refuse it.
      expectProblem(
        await api.delete(clinicalPath(users.traineeTherapist, 'clinical_supervisor'), director),
        403,
        'approval_required',
      );
    } finally {
      await t.db.query('update therapist_profiles set clinical_access_revoked_at = null where id = $1', [
        therapists.clinicalDirector,
      ]);
    }
    expect(
      (await api.delete(clinicalPath(users.traineeTherapist, 'clinical_supervisor'), director)).body,
    ).toEqual({
      userId: users.traineeTherapist,
      roles: ['therapist'],
    });
  });
});
