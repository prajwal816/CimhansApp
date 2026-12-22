import { parseArgs } from 'node:util';
import { sql } from 'kysely';
import { type IdentityProvider, type ProviderAccount } from '../../core/auth/identity';
import { AuditService, SYSTEM_ORIGIN } from '../../core/audit/audit.service';
import { type Database, type SqlExecutor } from '../../core/database/database';
import { execute, first, qb } from '../../core/database/query';
import { runUnitOfWork } from '../../core/database/unit-of-work';

/** Directory categories of employee_profiles (migration 0003). */
export const DIRECTORY_CATEGORIES = [
  'clinical_psychologist',
  'speech_language_pathologist',
  'occupational_therapist',
  'behavioral_therapist',
  'special_educator',
  'rehabilitation_psychologist',
  'child_counsellor',
  'training_professional',
  'founding_leadership',
  'administration',
  'other',
] as const;

export interface BootstrapPerson {
  /** The person's sign-in at the identity provider (Firebase uid), created beforehand. */
  readonly subject: string;
  readonly fullName: string;
}

export interface BootstrapInput {
  readonly superAdmin: BootstrapPerson;
  readonly clinicalDirector: BootstrapPerson & {
    readonly designation: string;
    readonly directoryCategory: string;
  };
  /** clinic_branches.code; may be left out while the clinic has one branch. */
  readonly branchCode?: string;
}

export interface BootstrapResult {
  readonly superAdminUserId: string;
  readonly clinicalDirectorUserId: string;
}

/** A refusal, explained to the operator. Messages name no personal data. */
export class BootstrapError extends Error {
  override readonly name = 'BootstrapError';
}

export const BOOTSTRAP_USAGE = [
  'Usage: npm run bootstrap -- --super-admin-uid <uid> --super-admin-name "<full name>"',
  '         --director-uid <uid> --director-name "<full name>"',
  '         --director-designation "<job title>" --director-category <category> [--branch <code>]',
  `Categories: ${DIRECTORY_CATEGORIES.join(', ')}`,
].join('\n');

/** Reads the command line of npm run bootstrap. */
export function parseBootstrapArgs(argv: readonly string[]): BootstrapInput {
  let values: Record<string, string | undefined>;
  try {
    ({ values } = parseArgs({
      args: [...argv],
      strict: true,
      allowPositionals: false,
      options: {
        'super-admin-uid': { type: 'string' },
        'super-admin-name': { type: 'string' },
        'director-uid': { type: 'string' },
        'director-name': { type: 'string' },
        'director-designation': { type: 'string' },
        'director-category': { type: 'string' },
        branch: { type: 'string' },
      },
    }));
  } catch {
    throw new BootstrapError(BOOTSTRAP_USAGE);
  }
  const required = (name: string) => {
    const value = values[name]?.trim();
    if (!value) {
      throw new BootstrapError(`--${name} is missing.\n${BOOTSTRAP_USAGE}`);
    }
    return value;
  };
  return {
    superAdmin: { subject: required('super-admin-uid'), fullName: required('super-admin-name') },
    clinicalDirector: {
      subject: required('director-uid'),
      fullName: required('director-name'),
      designation: required('director-designation'),
      directoryCategory: required('director-category'),
    },
    ...(values.branch ? { branchCode: values.branch.trim() } : {}),
  };
}

function checkInput(input: BootstrapInput): void {
  const { superAdmin, clinicalDirector: director } = input;
  for (const [what, name] of [
    ['super admin', superAdmin.fullName],
    ['clinical director', director.fullName],
  ] as const) {
    if (name.trim().length < 1 || name.trim().length > 120) {
      throw new BootstrapError(`The ${what}'s name must have 1 to 120 characters.`);
    }
  }
  if (director.designation.trim().length < 2 || director.designation.trim().length > 120) {
    throw new BootstrapError("The clinical director's designation must have 2 to 120 characters.");
  }
  if (!(DIRECTORY_CATEGORIES as readonly string[]).includes(director.directoryCategory)) {
    throw new BootstrapError(`Unknown directory category.\n${BOOTSTRAP_USAGE}`);
  }
  if (superAdmin.subject === director.subject) {
    throw new BootstrapError(
      'The super admin and the clinical director need two different sign-ins: an account never changes type.',
    );
  }
}

/** The person's sign-in must exist, be enabled and have a verified email address. */
async function signInOf(identities: IdentityProvider, person: BootstrapPerson, what: string) {
  const account: ProviderAccount | null = await identities.findAccount(person.subject);
  if (!account) {
    throw new BootstrapError(`The ${what}'s sign-in was not found at the identity provider. Check the uid.`);
  }
  if (account.disabled) {
    throw new BootstrapError(`The ${what}'s sign-in is disabled at the identity provider.`);
  }
  if (account.email === null || !account.emailVerified) {
    throw new BootstrapError(`The ${what} must verify their email address before the bootstrap.`);
  }
  return { ...account, email: account.email };
}

async function branchId(tx: SqlExecutor, code: string | undefined): Promise<string> {
  const { rows } = await tx.query<{ id: string }>(
    'select id from clinic_branches where ($1::text is null or code = $1) order by code',
    [code ?? null],
  );
  if (rows.length !== 1) {
    throw new BootstrapError(
      code === undefined
        ? 'Name the branch with --branch <code>: there is not exactly one clinic branch.'
        : 'No clinic branch has this code.',
    );
  }
  return rows[0]!.id;
}

async function insertUser(
  tx: SqlExecutor,
  account: { subject: string; email: string },
  accountType: 'admin' | 'therapist',
  fullName: string,
): Promise<string> {
  const row = await first(
    tx,
    qb
      .insertInto('users')
      .values({
        auth_subject: account.subject,
        account_type: accountType,
        email: account.email,
        email_verified_at: sql<Date>`now()`,
        full_name: fullName.trim(),
        status: 'active',
      })
      .returning('id'),
  );
  return row!.id;
}

async function grantSystemRole(tx: SqlExecutor, userId: string, roleKey: string): Promise<void> {
  // granted_by null: the one-time bootstrap is a system grant (0002, enforce_user_role_rules);
  // nobody could grant the director role before a director exists.
  await tx.query(
    'insert into user_roles (user_id, role_id, granted_by) select $1, id, null from roles where key = $2',
    [userId, roleKey],
  );
}

/**
 * Creates the first super admin and the first clinical director (AUTH-05), once: refused when
 * the clinic has any admin account or clinical director. Everyone else is invited by them. The
 * director's clinical access is approved by the bootstrap (approval method 'bootstrap'), since no
 * director exists to approve it. Both still enrol a second factor and accept the documents at
 * their first sign-in. Audited as a system action.
 */
export async function bootstrapFirstAccounts(
  db: Database,
  identities: IdentityProvider,
  input: BootstrapInput,
): Promise<BootstrapResult> {
  checkInput(input);
  const adminSignIn = await signInOf(identities, input.superAdmin, 'super admin');
  const directorSignIn = await signInOf(identities, input.clinicalDirector, 'clinical director');
  if (adminSignIn.email.toLowerCase() === directorSignIn.email.toLowerCase()) {
    throw new BootstrapError('The super admin and the clinical director need different email addresses.');
  }
  const audit = new AuditService(db);

  return runUnitOfWork(db, null, async (tx) => {
    // One bootstrap at a time, even if two operators start it together.
    await tx.query("select pg_advisory_xact_lock(hashtext('cimhans-care.bootstrap'))");
    const { rows: existing } = await tx.query(
      `select 1 from users where account_type = 'admin'
       union all
       select 1 from user_roles ur join roles r on r.id = ur.role_id where r.key = 'clinical_director'
       limit 1`,
    );
    if (existing.length > 0) {
      throw new BootstrapError(
        'Refused: the clinic already has an admin account or a clinical director. The bootstrap runs once; ' +
          'further staff are invited from the admin app.',
      );
    }
    const { rows: taken } = await tx.query(
      'select 1 from users where auth_subject = any($1::text[]) or lower(email) = any($2::text[])',
      [
        [adminSignIn.subject, directorSignIn.subject],
        [adminSignIn.email.toLowerCase(), directorSignIn.email.toLowerCase()],
      ],
    );
    if (taken.length > 0) {
      throw new BootstrapError('Refused: one of these sign-ins or email addresses already has an account.');
    }
    const branch = await branchId(tx, input.branchCode);

    const superAdminUserId = await insertUser(tx, adminSignIn, 'admin', input.superAdmin.fullName);
    await grantSystemRole(tx, superAdminUserId, 'super_admin');

    const director = input.clinicalDirector;
    const clinicalDirectorUserId = await insertUser(tx, directorSignIn, 'therapist', director.fullName);
    await grantSystemRole(tx, clinicalDirectorUserId, 'therapist');
    const employee = await first(
      tx,
      qb
        .insertInto('employee_profiles')
        .values({
          user_id: clinicalDirectorUserId,
          branch_id: branch,
          full_name: director.fullName.trim(),
          designation: director.designation.trim(),
          directory_category: director.directoryCategory,
          is_clinical: true,
        })
        .returning('id'),
    );
    await execute(
      tx,
      qb.insertInto('therapist_profiles').values({
        employee_profile_id: employee!.id,
        clinical_access_approval_method: 'bootstrap',
        clinical_access_approved_at: sql<Date>`now()`,
      }),
    );
    await grantSystemRole(tx, clinicalDirectorUserId, 'clinical_director');

    for (const [userId, accountType, role] of [
      [superAdminUserId, 'admin', 'super_admin'],
      [clinicalDirectorUserId, 'therapist', 'clinical_director'],
    ] as const) {
      await audit.record(tx, SYSTEM_ORIGIN, {
        action: 'user.bootstrap',
        outcome: 'success',
        entityType: 'user',
        entityId: userId,
        details: { accountType, role },
      });
    }
    return { superAdminUserId, clinicalDirectorUserId };
  });
}
