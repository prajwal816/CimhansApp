import { Inject, Injectable, Logger } from '@nestjs/common';
import { sql } from 'kysely';
import { type AccountType, type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { IDENTITY_PROVIDER, type IdentityProvider } from '../../core/auth/identity';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { type SqlExecutor } from '../../core/database/database';
import { execute, first, qb } from '../../core/database/query';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { type UserStatus } from '../permissions/roles.dto';
import { type AccountStatusDto } from './account-status.dto';

export type AccountStatusAction = 'suspend' | 'reactivate' | 'deactivate';

export const AccountStatusErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  ownAccount: () =>
    new AppError(403, 'approval_required', 'Your own account must be changed by another authorised person.'),
  deactivated: () => new AppError(409, 'account_deactivated', 'This account is deactivated.'),
  invalidChange: () =>
    new AppError(
      409,
      'invalid_status_change',
      'This change is not allowed in the record\u2019s current state.',
    ),
  parentAccount: () =>
    new AppError(
      422,
      'account_type_mismatch',
      'Parent accounts are suspended and deactivated under Parents, by the clinic administration.',
    ),
  lastClinicalDirector: () =>
    new AppError(409, 'conflict', 'The clinic\u2019s only active clinical director cannot be deactivated.'),
} as const;

export interface AccountTarget {
  readonly id: string;
  readonly authSubject: string;
  readonly accountType: AccountType;
  readonly status: UserStatus;
}

/**
 * Account status changes (PRD §7.7) for the clinic's administration: suspension blocks every
 * request from the next one on and can be undone; deactivation is final, refuses earlier sign-ins
 * and ends the identity provider's sessions. Nobody changes their own account. Who may change
 * which account is decided by the endpoints (parents.manage, employees.manage,
 * users.manage_security).
 */
@Injectable()
export class AccountStatusService {
  private readonly logger = new Logger(AccountStatusService.name);

  constructor(
    @Inject(IDENTITY_PROVIDER) private readonly identities: IdentityProvider,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  /** The account, locked for the rest of the transaction. */
  async lock(tx: SqlExecutor, userId: string): Promise<AccountTarget | undefined> {
    const row = await first(
      tx,
      qb
        .selectFrom('users')
        .select(['id', 'auth_subject', 'account_type', 'status'])
        .where('id', '=', userId)
        .forUpdate(),
    );
    return row
      ? {
          id: row.id,
          authSubject: row.auth_subject,
          accountType: row.account_type as AccountType,
          status: row.status as UserStatus,
        }
      : undefined;
  }

  /** Changes the status inside the caller's transaction and records it; returns the new status. */
  async change(
    tx: SqlExecutor,
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    target: AccountTarget,
    action: AccountStatusAction,
    reason?: string,
  ): Promise<UserStatus> {
    if (target.id === actor.id) {
      throw AccountStatusErrors.ownAccount();
    }
    if (target.status === 'deactivated') {
      throw AccountStatusErrors.deactivated();
    }
    let status: UserStatus;
    switch (action) {
      case 'suspend':
        if (target.status !== 'active') {
          throw AccountStatusErrors.invalidChange();
        }
        status = 'suspended';
        await execute(tx, qb.updateTable('users').set({ status }).where('id', '=', target.id));
        break;
      case 'reactivate':
        if (target.status !== 'suspended') {
          throw AccountStatusErrors.invalidChange();
        }
        status = 'active';
        await execute(tx, qb.updateTable('users').set({ status }).where('id', '=', target.id));
        break;
      case 'deactivate':
        status = 'deactivated';
        await execute(
          tx,
          qb
            .updateTable('users')
            .set({
              status,
              deactivated_at: sql`now()`,
              deactivation_reason: reason ?? null,
              tokens_valid_after: sql`date_trunc('second', now())`,
            })
            .where('id', '=', target.id),
        );
        break;
    }
    await this.audit.record(tx, origin, {
      action: `account.${action}`,
      outcome: 'success',
      entityType: 'user',
      entityId: target.id,
      details: { accountType: target.accountType, from: target.status },
    });
    return status;
  }

  /**
   * After the deactivation committed: ends the provider's sessions. The database already refuses
   * the account, so a failed provider call is logged, not reported.
   */
  async endProviderSessions(target: AccountTarget): Promise<void> {
    try {
      await this.identities.revokeSessions(target.authSubject);
    } catch (error) {
      this.logger.warn(
        `Revoking the provider sessions of user ${target.id} failed (${error instanceof Error ? error.name : 'error'}); ` +
          'the account is refused anyway',
      );
    }
  }

  /**
   * Deactivates a staff account (users.manage_security). Parent accounts go through Parents; the
   * clinic's last active clinical director stays, so clinical access can still be approved.
   */
  async deactivateStaff(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    userId: string,
    reason: string,
  ): Promise<AccountStatusDto> {
    const { target, status } = await this.unitOfWork.run(actor.id, async (tx) => {
      const target = await this.lock(tx, userId);
      if (!target) {
        throw AccountStatusErrors.notFound();
      }
      if (target.accountType === 'parent') {
        throw AccountStatusErrors.parentAccount();
      }
      if (target.id !== actor.id && target.status !== 'deactivated') {
        const { rows } = await tx.query<{ is_director: boolean; others: number }>(
          `select is_active_clinical_director($1) as is_director,
                  (select count(*)::int from users u
                    where u.id <> $1 and u.account_type = 'therapist' and is_active_clinical_director(u.id)) as others`,
          [target.id],
        );
        if (rows[0]?.is_director === true && rows[0].others === 0) {
          throw AccountStatusErrors.lastClinicalDirector();
        }
      }
      return { target, status: await this.change(tx, actor, origin, target, 'deactivate', reason) };
    });
    await this.endProviderSessions(target);
    return { userId: target.id, status };
  }
}
