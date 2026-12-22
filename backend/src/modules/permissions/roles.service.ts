import { Inject, Injectable } from '@nestjs/common';
import { sql } from 'kysely';
import { type AccountType, type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { PERMISSIONS, type PermissionKey } from '../../core/auth/permissions';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { all, execute, first, qb } from '../../core/database/query';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { ROLE_KEY } from '../accounts/invitations.dto';
import { type RoleDto, type UserRolesDto, type UserStatus } from './roles.dto';

/**
 * Who may change which roles (ADM-13, 05-permissions.md):
 *   admin     roles.manage: the roles an admin grants (therapist, front desk, clinic admin, billing
 *             officer, super admin), never the parent role, which only registration grants;
 *   clinical  roles.grant_clinical: clinical supervisor and clinical director, only by an active
 *             clinical director, only to therapists whose clinical access is approved.
 * Nobody changes their own roles, so the acting super admin or clinical director always keeps
 * theirs and the clinic cannot lose its last one through these endpoints.
 */
export type RoleScope = 'admin' | 'clinical';

export const RoleErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  unknownRole: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'roleKey', message: 'roleKey does not name a role' },
    ]),
  notInScope: (scope: RoleScope) =>
    new AppError(
      422,
      'role_not_grantable',
      scope === 'admin'
        ? 'This role is not granted here. Clinical supervisor and director roles are granted by the clinical director; the parent role comes with registration.'
        : 'Only the clinical supervisor and clinical director roles are granted here.',
    ),
  ownRoles: () =>
    new AppError(403, 'approval_required', 'Your own roles must be changed by another authorised person.'),
  notClinicalDirector: () =>
    new AppError(403, 'approval_required', 'Only an active clinical director can change clinical roles.'),
  accountTypeMismatch: () =>
    new AppError(422, 'account_type_mismatch', 'This role is for a different type of account.'),
  accountDeactivated: () => new AppError(409, 'account_deactivated', 'This account is deactivated.'),
  clinicalAccessNotApproved: () =>
    new AppError(
      409,
      'clinical_access_not_approved',
      'This therapist’s clinical access must be approved before they can hold this role.',
    ),
  alreadyHeld: () => new AppError(409, 'already_exists', 'The account already has this role.'),
} as const;

const KNOWN_PERMISSIONS: ReadonlySet<string> = new Set(PERMISSIONS);

interface RoleRow {
  id: string;
  key: string;
  account_type: string;
  grant_requires_clinical_director: boolean;
}

const inScope = (role: RoleRow, scope: RoleScope) =>
  scope === 'clinical'
    ? role.grant_requires_clinical_director
    : !role.grant_requires_clinical_director && role.key !== 'parent';

@Injectable()
export class RolesService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  /** Every role with its permissions and holders (holder names only for staff roles). */
  async list(): Promise<RoleDto[]> {
    const roles = await all(
      this.db,
      qb
        .selectFrom('roles as r')
        .select([
          'r.id',
          'r.key',
          'r.name',
          'r.description',
          'r.account_type',
          'r.grant_requires_clinical_director',
          sql<string[]>`array(
            select p.key from role_permissions rp join permissions p on p.id = rp.permission_id
            where rp.role_id = r.id order by p.key)`.as('permissions'),
          sql<number>`(select count(distinct ur.user_id) from user_roles ur where ur.role_id = r.id)`.as(
            'holder_count',
          ),
        ])
        .orderBy('r.account_type')
        .orderBy('r.key'),
    );
    const holders = await all(
      this.db,
      qb
        .selectFrom('user_roles as ur')
        .innerJoin('users as u', 'u.id', 'ur.user_id')
        .innerJoin('roles as r', 'r.id', 'ur.role_id')
        .select(['ur.role_id', 'u.id', 'u.full_name', 'u.status', 'ur.granted_at', 'ur.granted_by'])
        .where('r.key', '<>', 'parent')
        .orderBy('u.full_name')
        .orderBy('u.id'),
    );
    return roles.map((role) => ({
      key: role.key,
      name: role.name,
      description: role.description,
      accountType: role.account_type as AccountType,
      grantRequiresClinicalDirector: role.grant_requires_clinical_director,
      permissions: role.permissions.filter((key): key is PermissionKey => KNOWN_PERMISSIONS.has(key)),
      holderCount: role.holder_count,
      holders: holders
        .filter((holder) => holder.role_id === role.id)
        .map((holder) => ({
          userId: holder.id,
          fullName: holder.full_name,
          status: holder.status as UserStatus,
          grantedAt: holder.granted_at,
          grantedBy: holder.granted_by,
        })),
    }));
  }

  async grant(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    userId: string,
    roleKey: string,
    scope: RoleScope,
  ): Promise<UserRolesDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.requireActorFor(tx, actor, scope);
      const target = await this.target(tx, userId);
      const role = await this.role(tx, roleKey);
      if (!role) {
        throw RoleErrors.unknownRole();
      }
      if (!inScope(role, scope)) {
        throw RoleErrors.notInScope(scope);
      }
      if (target.id === actor.id) {
        throw RoleErrors.ownRoles();
      }
      if (role.account_type !== target.account_type) {
        throw RoleErrors.accountTypeMismatch();
      }
      if (target.status === 'deactivated') {
        throw RoleErrors.accountDeactivated();
      }
      if (scope === 'clinical' && !(await this.hasApprovedClinicalAccess(tx, target.id))) {
        throw RoleErrors.clinicalAccessNotApproved();
      }
      const held = await first(
        tx,
        qb
          .selectFrom('user_roles')
          .select('id')
          .where('user_id', '=', target.id)
          .where('role_id', '=', role.id),
      );
      if (held) {
        throw RoleErrors.alreadyHeld();
      }
      await execute(
        tx,
        qb.insertInto('user_roles').values({ user_id: target.id, role_id: role.id, granted_by: actor.id }),
      );
      await this.audit.record(tx, origin, {
        action: 'role.grant',
        outcome: 'success',
        entityType: 'user',
        entityId: target.id,
        details: { role: role.key },
      });
      return this.rolesOf(tx, target.id);
    });
  }

  async revoke(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    userId: string,
    roleKey: string,
    scope: RoleScope,
  ): Promise<UserRolesDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.requireActorFor(tx, actor, scope);
      const target = await this.target(tx, userId);
      const role = await this.role(tx, roleKey);
      if (!role) {
        throw RoleErrors.notFound();
      }
      if (!inScope(role, scope)) {
        throw RoleErrors.notInScope(scope);
      }
      if (target.id === actor.id) {
        throw RoleErrors.ownRoles();
      }
      const removed = await execute(
        tx,
        qb.deleteFrom('user_roles').where('user_id', '=', target.id).where('role_id', '=', role.id),
      );
      if (removed === 0) {
        throw RoleErrors.notFound();
      }
      await this.audit.record(tx, origin, {
        action: 'role.revoke',
        outcome: 'success',
        entityType: 'user',
        entityId: target.id,
        details: { role: role.key },
      });
      return this.rolesOf(tx, target.id);
    });
  }

  /** Clinical roles: the permission alone is not enough; the actor must be an active director. */
  private async requireActorFor(tx: SqlExecutor, actor: AuthenticatedUser, scope: RoleScope): Promise<void> {
    if (scope !== 'clinical') {
      return;
    }
    const { rows } = await tx.query<{ active: boolean }>('select is_active_clinical_director($1) as active', [
      actor.id,
    ]);
    if (rows[0]?.active !== true) {
      throw RoleErrors.notClinicalDirector();
    }
  }

  private async target(tx: SqlExecutor, userId: string) {
    const user = await first(
      tx,
      qb.selectFrom('users').select(['id', 'account_type', 'status']).where('id', '=', userId).forUpdate(),
    );
    if (!user) {
      throw RoleErrors.notFound();
    }
    return user;
  }

  private async role(tx: SqlExecutor, roleKey: string): Promise<RoleRow | undefined> {
    if (!ROLE_KEY.test(roleKey)) {
      return undefined;
    }
    return first(
      tx,
      qb
        .selectFrom('roles')
        .select(['id', 'key', 'account_type', 'grant_requires_clinical_director'])
        .where('key', '=', roleKey),
    );
  }

  private async hasApprovedClinicalAccess(tx: SqlExecutor, userId: string): Promise<boolean> {
    const row = await first(
      tx,
      qb
        .selectFrom('therapist_profiles as tp')
        .innerJoin('employee_profiles as ep', 'ep.id', 'tp.employee_profile_id')
        .select('tp.id')
        .where('ep.user_id', '=', userId)
        .where('tp.clinical_access_approved_at', 'is not', null)
        .where('tp.clinical_access_revoked_at', 'is', null),
    );
    return row !== undefined;
  }

  private async rolesOf(tx: SqlExecutor, userId: string): Promise<UserRolesDto> {
    const rows = await all(
      tx,
      qb
        .selectFrom('user_roles as ur')
        .innerJoin('roles as r', 'r.id', 'ur.role_id')
        .select('r.key')
        .distinct()
        .where('ur.user_id', '=', userId)
        .orderBy('r.key'),
    );
    return { userId, roles: rows.map((row) => row.key) };
  }
}
