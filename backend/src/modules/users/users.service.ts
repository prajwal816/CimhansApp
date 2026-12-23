import { Inject, Injectable, Logger } from '@nestjs/common';
import { sql } from 'kysely';
import { loadAccount } from '../../core/auth/account-query';
import { type AccountType, type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { IDENTITY_PROVIDER, type IdentityProvider, type VerifiedIdentity } from '../../core/auth/identity';
import { PERMISSIONS, type PermissionKey } from '../../core/auth/permissions';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { execute, first, qb } from '../../core/database/query';
import { integerSetting, invalidSetting } from '../../core/database/settings';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { type Language } from '../consents/consents.dto';
import { ConsentsService } from '../consents/consents.service';
import { type MeDto, type UpdateMeDto } from './users.dto';

const KNOWN_PERMISSIONS: ReadonlySet<string> = new Set(PERMISSIONS);

/** The idle lock of staff web sessions (AUTH-11), within the bounds the setting documents. */
async function staffIdleLockMinutes(executor: SqlExecutor): Promise<number> {
  const key = 'security.staff_idle_lock_minutes';
  const minutes = await integerSetting(executor, key);
  if (minutes < 5 || minutes > 240) {
    throw invalidSetting(key);
  }
  return minutes;
}

export interface NewAccount {
  readonly subject: string;
  readonly accountType: AccountType;
  readonly email: string;
  readonly fullName: string;
  readonly phoneE164?: string;
  readonly preferredLanguage: Language;
}

/** Accounts (users) and the signed-in user's own profile. */
@Injectable()
export class UsersService {
  private readonly logger = new Logger(UsersService.name);

  constructor(
    @Inject(DATABASE) private readonly db: Database,
    @Inject(IDENTITY_PROVIDER) private readonly identities: IdentityProvider,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
    private readonly consents: ConsentsService,
  ) {}

  /** The user's own profile, as GET /me answers it (also after registration and changes). */
  async me(executor: SqlExecutor, userId: string, secondFactor: boolean): Promise<MeDto> {
    const account = await loadAccount(executor, { id: userId });
    if (!account) {
      throw new Error(`user ${userId} disappeared during the request`);
    }
    const accountType = account.account_type as AccountType;
    return {
      id: account.id,
      accountType,
      fullName: account.full_name,
      email: account.email,
      emailVerified: account.email_verified_at !== null,
      phoneE164: account.phone_e164,
      phoneVerified: account.phone_verified_at !== null,
      preferredLanguage: account.preferred_language as Language,
      roles: account.roles,
      permissions: account.permissions.filter((key): key is PermissionKey => KNOWN_PERMISSIONS.has(key)),
      mfaRequired: accountType !== 'parent',
      mfaSatisfied: secondFactor,
      idleLockMinutes: accountType === 'parent' ? null : await staffIdleLockMinutes(executor),
      pendingConsents: await this.consents.pending(executor, userId),
    };
  }

  meOf(user: AuthenticatedUser): Promise<MeDto> {
    return this.me(this.db, user.id, user.secondFactor);
  }

  /**
   * Inserts the account of a person whose email the identity provider has verified
   * (registration, invitation acceptance). Returns the new user id.
   */
  async create(tx: SqlExecutor, account: NewAccount): Promise<string> {
    const row = await first(
      tx,
      qb
        .insertInto('users')
        .values({
          auth_subject: account.subject,
          account_type: account.accountType,
          email: account.email,
          email_verified_at: sql<Date>`now()`,
          full_name: account.fullName,
          phone_e164: account.phoneE164 ?? null,
          preferred_language: account.preferredLanguage,
          status: 'active',
        })
        .returning('id'),
    );
    if (!row) {
      throw new Error('the users insert returned no row');
    }
    return row.id;
  }

  async update(user: AuthenticatedUser, origin: AuditOrigin, changes: UpdateMeDto): Promise<MeDto> {
    const values = {
      ...(changes.fullName !== undefined ? { full_name: changes.fullName } : {}),
      ...(changes.preferredLanguage !== undefined ? { preferred_language: changes.preferredLanguage } : {}),
    };
    const fields = Object.keys(values);
    if (fields.length === 0) {
      throw new AppError(422, 'validation_failed', 'Nothing to change.');
    }
    return this.unitOfWork.run(user.id, async (tx) => {
      await execute(tx, qb.updateTable('users').set(values).where('id', '=', user.id));
      await this.audit.record(tx, origin, {
        action: 'user.update',
        outcome: 'success',
        entityType: 'user',
        entityId: user.id,
        details: { fields: fields.sort().join(',') },
      });
      return this.me(tx, user.id, user.secondFactor);
    });
  }

  async acceptConsents(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    documentIds: readonly string[],
  ): Promise<MeDto> {
    return this.unitOfWork.run(user.id, async (tx) => {
      const account = await loadAccount(tx, { id: user.id });
      await this.consents.accept(
        tx,
        origin,
        user.id,
        (account?.preferred_language ?? 'en') as Language,
        documentIds,
      );
      return this.me(tx, user.id, user.secondFactor);
    });
  }

  /**
   * Sign out of all devices (AUTH-07): tokens from earlier sign-ins are refused from the next
   * request on (whole seconds, like auth_time), and the provider's refresh tokens are revoked.
   * The database check alone already refuses refreshed tokens, because refreshing keeps
   * auth_time; a failed provider call is therefore logged, not reported to the user.
   */
  async signOutEverywhere(
    user: AuthenticatedUser,
    identity: VerifiedIdentity,
    origin: AuditOrigin,
  ): Promise<void> {
    await this.unitOfWork.run(user.id, async (tx) => {
      await tx.query("update users set tokens_valid_after = date_trunc('second', now()) where id = $1", [
        user.id,
      ]);
      await this.audit.record(tx, origin, {
        action: 'user.sign_out_everywhere',
        outcome: 'success',
        entityType: 'user',
        entityId: user.id,
      });
    });
    try {
      await this.identities.revokeSessions(identity.subject);
    } catch (error) {
      this.logger.warn(
        `Revoking the provider sessions of user ${user.id} failed (${error instanceof Error ? error.name : 'error'}); ` +
          'their earlier tokens are refused anyway',
      );
    }
  }
}
