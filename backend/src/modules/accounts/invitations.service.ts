import { createHash, randomBytes } from 'node:crypto';
import { Injectable } from '@nestjs/common';
import { type InferResult, sql } from 'kysely';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type VerifiedIdentity } from '../../core/auth/identity';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { type SqlExecutor } from '../../core/database/database';
import { all, execute, first, qb } from '../../core/database/query';
import { integerSetting } from '../../core/database/settings';
import { setActor, UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import {
  afterCursor,
  cursorInstant,
  DEFAULT_PAGE_SIZE,
  decodeCursor,
  pageOf,
} from '../../core/http/pagination';
import { ConsentsService } from '../consents/consents.service';
import { type MeDto } from '../users/users.dto';
import { UsersService } from '../users/users.service';
import { AccountErrors, requireEmailUnused, verifiedEmailOf } from './account-errors';
import { type AcceptInvitationDto } from './accounts.dto';
import {
  type CreatedInvitationDto,
  type CreateInvitationDto,
  type InvitationDto,
  type InvitationListQueryDto,
  type InvitationPageDto,
  type InvitationStatus,
  type StaffAccountType,
} from './invitations.dto';

export const InvitationErrors = {
  unknownEmployee: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'employeeProfileId', message: 'employeeProfileId does not name an employee profile' },
    ]),
  unknownRole: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'roleKey', message: 'roleKey does not name a role' },
    ]),
  roleNotInvitable: () =>
    new AppError(
      422,
      'role_not_invitable',
      'Invitations are for therapist and administration roles. Clinical supervisor and director roles are ' +
        'granted by the clinical director after the invitation is accepted.',
    ),
  notClinical: () =>
    new AppError(422, 'account_type_mismatch', 'Therapist accounts are only for clinical employees.'),
  employeeHasAccount: () =>
    new AppError(409, 'employee_has_account', 'This employee already has an account.'),
  employeeInactive: () => new AppError(409, 'employee_inactive', 'This employee is not active.'),
  invitationOpen: () =>
    new AppError(
      409,
      'invitation_open',
      'This employee already has an open invitation. Revoke it before sending a new one.',
    ),
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  notOpen: () =>
    new AppError(409, 'invalid_status_change', 'This invitation was already accepted or revoked.'),
} as const;

/** sha256 of the token: the only form in which the database keeps it. */
const tokenHash = (token: string) => createHash('sha256').update(token, 'utf8').digest();

const STATUS = sql<InvitationStatus>`case
  when i.accepted_at is not null then 'accepted'
  when i.revoked_at is not null then 'revoked'
  when i.expires_at <= now() then 'expired'
  else 'open' end`;

function invitations() {
  return qb
    .selectFrom('invitations as i')
    .innerJoin('roles as r', 'r.id', 'i.role_id')
    .innerJoin('employee_profiles as e', 'e.id', 'i.employee_profile_id')
    .select([
      'i.id',
      'i.email',
      'i.account_type',
      'r.key as role_key',
      'i.employee_profile_id',
      'e.full_name as employee_name',
      'i.expires_at',
      'i.invited_by',
      'i.created_at',
      'i.accepted_at',
      'i.revoked_at',
      STATUS.as('status'),
      cursorInstant('i.created_at').as('cursor_at'),
    ]);
}

type InvitationRow = InferResult<ReturnType<typeof invitations>>[number];

const toDto = (row: InvitationRow): InvitationDto => ({
  id: row.id,
  email: row.email,
  accountType: row.account_type as StaffAccountType,
  roleKey: row.role_key,
  employeeProfileId: row.employee_profile_id,
  employeeName: row.employee_name,
  status: row.status,
  expiresAt: row.expires_at,
  invitedBy: row.invited_by,
  createdAt: row.created_at,
  acceptedAt: row.accepted_at,
  revokedAt: row.revoked_at,
});

/**
 * Staff invitations (AUTH-03): an admin invites an employee to a therapist or admin account with
 * an initial role. The token is random, single use and expires after the clinic's
 * invitations.expiry_hours; only its hash is stored. Staff cannot register any other way.
 */
@Injectable()
export class InvitationsService {
  constructor(
    private readonly unitOfWork: UnitOfWork,
    private readonly users: UsersService,
    private readonly consents: ConsentsService,
    private readonly audit: AuditService,
  ) {}

  async create(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    body: CreateInvitationDto,
  ): Promise<CreatedInvitationDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const employee = await first(
        tx,
        qb
          .selectFrom('employee_profiles')
          .select(['id', 'user_id', 'is_clinical', 'employment_status'])
          .where('id', '=', body.employeeProfileId)
          .forUpdate(),
      );
      if (!employee) {
        throw InvitationErrors.unknownEmployee();
      }
      const role = await first(
        tx,
        qb
          .selectFrom('roles')
          .select(['id', 'key', 'account_type', 'grant_requires_clinical_director'])
          .where('key', '=', body.roleKey),
      );
      if (!role) {
        throw InvitationErrors.unknownRole();
      }
      if (role.account_type === 'parent' || role.grant_requires_clinical_director) {
        throw InvitationErrors.roleNotInvitable();
      }
      if (role.account_type === 'therapist' && !employee.is_clinical) {
        throw InvitationErrors.notClinical();
      }
      if (employee.user_id !== null) {
        throw InvitationErrors.employeeHasAccount();
      }
      if (employee.employment_status === 'inactive') {
        throw InvitationErrors.employeeInactive();
      }
      await requireEmailUnused(tx, body.email);

      // An expired invitation can no longer be used, but would still count as the employee's one
      // open invitation (invitations_one_open_per_employee): close it first.
      const expired = await all(
        tx,
        qb
          .updateTable('invitations')
          .set({ revoked_at: sql<Date>`now()` })
          .where('employee_profile_id', '=', employee.id)
          .where('accepted_at', 'is', null)
          .where('revoked_at', 'is', null)
          .where('expires_at', '<=', sql<Date>`now()`)
          .returning('id'),
      );
      for (const { id } of expired) {
        await this.audit.record(tx, origin, {
          action: 'invitation.revoke',
          outcome: 'success',
          entityType: 'invitation',
          entityId: id,
          details: { reason: 'expired' },
        });
      }
      const open = await first(
        tx,
        qb
          .selectFrom('invitations')
          .select('id')
          .where('employee_profile_id', '=', employee.id)
          .where('accepted_at', 'is', null)
          .where('revoked_at', 'is', null),
      );
      if (open) {
        throw InvitationErrors.invitationOpen();
      }

      const hours = await integerSetting(tx, 'invitations.expiry_hours');
      const token = randomBytes(32).toString('base64url');
      const created = await first(
        tx,
        qb
          .insertInto('invitations')
          .values({
            email: body.email,
            account_type: role.account_type,
            role_id: role.id,
            employee_profile_id: employee.id,
            token_hash: tokenHash(token),
            expires_at: sql<Date>`now() + make_interval(hours => ${hours})`,
            invited_by: actor.id,
          })
          .returning('id'),
      );
      if (!created) {
        throw new Error('the invitations insert returned no row');
      }
      await this.audit.record(tx, origin, {
        action: 'invitation.create',
        outcome: 'success',
        entityType: 'invitation',
        entityId: created.id,
        details: { accountType: role.account_type, role: role.key, employeeProfileId: employee.id },
      });
      return { invitation: await this.byId(tx, created.id), token };
    });
  }

  async list(executor: SqlExecutor, query: InvitationListQueryDto): Promise<InvitationPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    let select = invitations()
      .where(afterCursor('i.created_at', 'i.id', decodeCursor(query.cursor)))
      .orderBy('i.created_at', 'desc')
      .orderBy('i.id', 'desc')
      .limit(limit + 1);
    if (query.status) {
      select = select.where(STATUS, '=', query.status);
    }
    const page = pageOf(await all(executor, select), limit);
    return { items: page.rows.map(toDto), nextCursor: page.nextCursor };
  }

  async revoke(actor: AuthenticatedUser, origin: AuditOrigin, invitationId: string): Promise<InvitationDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const revoked = await execute(
        tx,
        qb
          .updateTable('invitations')
          .set({ revoked_at: sql<Date>`now()` })
          .where('id', '=', invitationId)
          .where('accepted_at', 'is', null)
          .where('revoked_at', 'is', null),
      );
      if (revoked === 0) {
        const exists = await first(
          tx,
          qb.selectFrom('invitations').select('id').where('id', '=', invitationId),
        );
        throw exists ? InvitationErrors.notOpen() : InvitationErrors.notFound();
      }
      await this.audit.record(tx, origin, {
        action: 'invitation.revoke',
        outcome: 'success',
        entityType: 'invitation',
        entityId: invitationId,
      });
      return this.byId(tx, invitationId);
    });
  }

  /**
   * Creates the staff account of an invitation: the signed-in email must be verified and match
   * the invitation, which must be open. The account gets the invitation's account type, the
   * employee's name and the invited role, granted by the admin who invited.
   */
  async accept(identity: VerifiedIdentity, origin: AuditOrigin, body: AcceptInvitationDto): Promise<MeDto> {
    const email = verifiedEmailOf(identity);
    const language = body.preferredLanguage ?? 'en';
    return this.unitOfWork.run(null, async (tx) => {
      const invitation = await first(
        tx,
        qb
          .selectFrom('invitations as i')
          .innerJoin('employee_profiles as e', 'e.id', 'i.employee_profile_id')
          .innerJoin('roles as r', 'r.id', 'i.role_id')
          .select([
            'i.id',
            'i.email',
            'i.account_type',
            'i.role_id',
            'r.key as role_key',
            'i.invited_by',
            'i.employee_profile_id',
            'e.user_id as employee_user_id',
            'e.full_name as employee_name',
          ])
          .where('i.token_hash', '=', tokenHash(body.token))
          .where('i.accepted_at', 'is', null)
          .where('i.revoked_at', 'is', null)
          .where('i.expires_at', '>', sql<Date>`now()`)
          .forUpdate(['i', 'e']),
      );
      if (!invitation || invitation.employee_user_id !== null) {
        throw AccountErrors.invitationInvalid();
      }
      if (invitation.email.toLowerCase() !== email.toLowerCase()) {
        throw AccountErrors.invitationEmailMismatch();
      }
      await this.consents.requireAcceptanceOfCurrent(tx, language, body.acceptedConsentDocumentIds);
      await requireEmailUnused(tx, email);

      const accountType = invitation.account_type as StaffAccountType;
      const userId = await this.users.create(tx, {
        subject: identity.subject,
        accountType,
        email,
        fullName: invitation.employee_name,
        preferredLanguage: language,
      });
      await setActor(tx, userId);
      const actor: AuditOrigin = { ...origin, actorUserId: userId, actorAccountType: accountType };

      await execute(
        tx,
        qb
          .updateTable('invitations')
          .set({ accepted_at: sql<Date>`now()`, accepted_user_id: userId })
          .where('id', '=', invitation.id),
      );
      const linked = await execute(
        tx,
        qb
          .updateTable('employee_profiles')
          .set({ user_id: userId })
          .where('id', '=', invitation.employee_profile_id)
          .where('user_id', 'is', null),
      );
      if (linked !== 1) {
        throw AccountErrors.invitationInvalid();
      }
      await execute(
        tx,
        qb
          .insertInto('user_roles')
          .values({ user_id: userId, role_id: invitation.role_id, granted_by: invitation.invited_by }),
      );
      await this.consents.accept(tx, actor, userId, language, body.acceptedConsentDocumentIds);
      await this.audit.record(tx, actor, {
        action: 'invitation.accept',
        outcome: 'success',
        entityType: 'invitation',
        entityId: invitation.id,
        details: {
          accountType,
          role: invitation.role_key,
          employeeProfileId: invitation.employee_profile_id,
        },
      });
      await this.audit.record(tx, actor, {
        action: 'user.register',
        outcome: 'success',
        entityType: 'user',
        entityId: userId,
        details: { accountType },
      });
      return this.users.me(tx, userId, identity.secondFactor !== null);
    });
  }

  private async byId(executor: SqlExecutor, id: string): Promise<InvitationDto> {
    const row = await first(executor, invitations().where('i.id', '=', id));
    if (!row) {
      throw InvitationErrors.notFound();
    }
    return toDto(row);
  }
}
