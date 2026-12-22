import { type ProviderAccount } from '../../src/core/auth/identity';
import {
  BootstrapError,
  bootstrapFirstAccounts,
  type BootstrapInput,
  parseBootstrapArgs,
} from '../../src/modules/accounts/bootstrap';
import { Api, expectProblem } from '../helpers/api';
import { FakeIdentityProvider } from '../helpers/fake-identity-provider';
import { createTestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

const ADMIN_UID = 'sample-first-admin';
const DIRECTOR_UID = 'sample-first-director';

const input = (overrides: Partial<BootstrapInput> = {}): BootstrapInput => ({
  superAdmin: { subject: ADMIN_UID, fullName: 'Sample First Admin' },
  clinicalDirector: {
    subject: DIRECTOR_UID,
    fullName: 'Sample First Director',
    designation: 'Clinical Director',
    directoryCategory: 'clinical_psychologist',
  },
  ...overrides,
});

const signIn = (subject: string, overrides: Partial<ProviderAccount> = {}): ProviderAccount => ({
  subject,
  email: `${subject.replaceAll('-', '.')}@example.com`,
  emailVerified: true,
  disabled: false,
  ...overrides,
});

describe('Bootstrap of the first super admin and clinical director (npm run bootstrap)', () => {
  let t: TestDatabase;
  const identities = new FakeIdentityProvider();

  const counts = async () =>
    (
      await t.db.query(
        `select (select count(*) from users) as users, (select count(*) from user_roles) as grants,
                (select count(*) from employee_profiles) as employees, (select count(*) from audit_logs) as audit`,
      )
    ).rows[0];
  const expectRefusal = async (bootstrapInput: BootstrapInput, message: RegExp) => {
    const before = await counts();
    await expect(bootstrapFirstAccounts(t.db, identities, bootstrapInput)).rejects.toThrow(message);
    await expect(bootstrapFirstAccounts(t.db, identities, bootstrapInput)).rejects.toBeInstanceOf(
      BootstrapError,
    );
    expect(await counts()).toEqual(before);
  };

  beforeAll(async () => {
    // Reference data only: a new clinic without any account.
    t = await createTestDatabase({ seeds: ['reference'] });
  });
  beforeEach(() => {
    identities.accounts.clear();
    identities.accounts.set(ADMIN_UID, signIn(ADMIN_UID));
    identities.accounts.set(DIRECTOR_UID, signIn(DIRECTOR_UID));
  });
  afterAll(() => t?.close());

  it('reads its command line, and explains what is missing or unknown', () => {
    expect(
      parseBootstrapArgs([
        '--super-admin-uid',
        ADMIN_UID,
        '--super-admin-name',
        'Sample First Admin',
        '--director-uid',
        DIRECTOR_UID,
        '--director-name',
        'Sample First Director',
        '--director-designation',
        'Clinical Director',
        '--director-category',
        'clinical_psychologist',
      ]),
    ).toEqual(input());
    expect(() => parseBootstrapArgs(['--super-admin-uid', ADMIN_UID])).toThrow(
      /--super-admin-name is missing/,
    );
    expect(() => parseBootstrapArgs(['--help'])).toThrow(/^Usage: npm run bootstrap/);
    expect(() => parseBootstrapArgs(['positional'])).toThrow(BootstrapError);
  });

  it('refuses sign-ins that are unknown, disabled or without a verified email address', async () => {
    identities.accounts.delete(DIRECTOR_UID);
    await expectRefusal(input(), /clinical director's sign-in was not found/);
    identities.accounts.set(DIRECTOR_UID, signIn(DIRECTOR_UID, { disabled: true }));
    await expectRefusal(input(), /disabled/);
    identities.accounts.set(DIRECTOR_UID, signIn(DIRECTOR_UID, { emailVerified: false }));
    await expectRefusal(input(), /must verify their email address/);
    identities.accounts.set(DIRECTOR_UID, signIn(DIRECTOR_UID, { email: null, emailVerified: false }));
    await expectRefusal(input(), /must verify their email address/);
  });

  it('refuses one person for both accounts, and invalid details', async () => {
    const director = input().clinicalDirector;
    await expectRefusal(
      input({ clinicalDirector: { ...director, subject: ADMIN_UID } }),
      /two different sign-ins/,
    );
    identities.accounts.set(DIRECTOR_UID, signIn(DIRECTOR_UID, { email: 'Sample.First.Admin@example.com' }));
    await expectRefusal(input(), /different email addresses/);
    identities.accounts.set(DIRECTOR_UID, signIn(DIRECTOR_UID));
    await expectRefusal(
      input({ clinicalDirector: { ...director, directoryCategory: 'wizard' } }),
      /category/,
    );
    await expectRefusal(input({ clinicalDirector: { ...director, designation: 'X' } }), /designation/);
    await expectRefusal(input({ superAdmin: { subject: ADMIN_UID, fullName: ' ' } }), /name/);
    await expectRefusal(input({ branchCode: 'no-such-branch' }), /No clinic branch/);
  });

  it('creates both accounts once, with the director’s clinical access approved by the bootstrap', async () => {
    const result = await bootstrapFirstAccounts(t.db, identities, input());

    const { rows: accounts } = await t.db.query(
      `select u.id, u.account_type, u.status, u.email, u.email_verified_at is not null as verified,
              array(select r.key from user_roles ur join roles r on r.id = ur.role_id
                     where ur.user_id = u.id order by r.key) as roles,
              (select bool_and(ur.granted_by is null) from user_roles ur where ur.user_id = u.id) as system_grants
         from users u order by u.account_type`,
    );
    expect(accounts).toEqual([
      {
        id: result.superAdminUserId,
        account_type: 'admin',
        status: 'active',
        email: 'sample.first.admin@example.com',
        verified: true,
        roles: ['super_admin'],
        system_grants: true,
      },
      {
        id: result.clinicalDirectorUserId,
        account_type: 'therapist',
        status: 'active',
        email: 'sample.first.director@example.com',
        verified: true,
        roles: ['clinical_director', 'therapist'],
        system_grants: true,
      },
    ]);
    const { rows: director } = await t.db.query(
      `select e.designation, e.directory_category, e.is_clinical, t.clinical_access_approval_method,
              is_active_clinical_director($1) as active_director
         from employee_profiles e join therapist_profiles t on t.employee_profile_id = e.id
        where e.user_id = $1`,
      [result.clinicalDirectorUserId],
    );
    expect(director).toEqual([
      {
        designation: 'Clinical Director',
        directory_category: 'clinical_psychologist',
        is_clinical: true,
        clinical_access_approval_method: 'bootstrap',
        active_director: true,
      },
    ]);
    const { rows: audit } = await t.db.query(
      'select action, actor_user_id, entity_id, details from audit_logs order by id',
    );
    expect(audit).toEqual([
      {
        action: 'user.bootstrap',
        actor_user_id: null,
        entity_id: result.superAdminUserId,
        details: { accountType: 'admin', role: 'super_admin' },
      },
      {
        action: 'user.bootstrap',
        actor_user_id: null,
        entity_id: result.clinicalDirectorUserId,
        details: { accountType: 'therapist', role: 'clinical_director' },
      },
    ]);

    // Once only.
    identities.accounts.set('sample-second-admin', signIn('sample-second-admin'));
    identities.accounts.set('sample-second-director', signIn('sample-second-director'));
    await expectRefusal(
      input({
        superAdmin: { subject: 'sample-second-admin', fullName: 'Sample Second Admin' },
        clinicalDirector: { ...input().clinicalDirector, subject: 'sample-second-director' },
      }),
      /already has an admin account or a clinical director/,
    );
  });

  it('gives accounts that sign in like any other staff account, a second factor first', async () => {
    const api = await createTestApp(t.db);
    try {
      const client = new Api(api);
      const director = await client.get('/me', client.token(DIRECTOR_UID));
      expect(director.body).toMatchObject({
        accountType: 'therapist',
        roles: ['clinical_director', 'therapist'],
        permissions: expect.arrayContaining(['roles.grant_clinical']) as unknown,
        mfaRequired: true,
        mfaSatisfied: true,
      });

      const withoutSecondFactor = client.token(ADMIN_UID, { secondFactor: null });
      expect((await client.get('/me', withoutSecondFactor)).body).toMatchObject({
        accountType: 'admin',
        roles: ['super_admin'],
        mfaSatisfied: false,
      });
      expectProblem(await client.get('/admin/invitations', withoutSecondFactor), 403, 'mfa_required');
      // With one, the super admin invites everyone else (no documents are published in this clinic yet).
      const invitations = await client.get('/admin/invitations', client.token(ADMIN_UID));
      expect(invitations.status).toBe(200);
      expect(invitations.body).toEqual({ items: [], nextCursor: null });
    } finally {
      await api.close();
    }
  });

  it('refuses a sign-in or email address that already has an account, such as a parent’s', async () => {
    const other = await createTestDatabase({ seeds: ['reference'] });
    try {
      const parent = await other.db.query<{ id: string }>(
        `insert into users (auth_subject, account_type, email, email_verified_at, full_name, status)
         values ('sample-registered-parent', 'parent', 'SAMPLE.FIRST.DIRECTOR@example.com', now(),
                 'Sample Registered Parent', 'active') returning id`,
      );
      await expect(bootstrapFirstAccounts(other.db, identities, input())).rejects.toThrow(
        /one of these sign-ins or email addresses already has an account/,
      );
      await other.db.query("update users set email = 'sample.registered.parent@example.com' where id = $1", [
        parent.rows[0]!.id,
      ]);
      await other.db.query(
        `insert into users (auth_subject, account_type, email, email_verified_at, full_name, status)
         values ($1, 'parent', 'sample.second.parent@example.com', now(), 'Sample Second Parent', 'active')`,
        [ADMIN_UID],
      );
      await expect(bootstrapFirstAccounts(other.db, identities, input())).rejects.toThrow(
        /one of these sign-ins or email addresses already has an account/,
      );
      const { rows } = await other.db.query(
        "select count(*)::int as staff from users where account_type <> 'parent'",
      );
      expect(rows).toEqual([{ staff: 0 }]);
    } finally {
      await other.close();
    }
  });

  it('is refused on a clinic that already has accounts', async () => {
    const seeded = await createTestDatabase({ seeds: ['reference', 'dev'] });
    try {
      await expect(bootstrapFirstAccounts(seeded.db, identities, input())).rejects.toThrow(
        /already has an admin account/,
      );
    } finally {
      await seeded.close();
    }
  });
});
