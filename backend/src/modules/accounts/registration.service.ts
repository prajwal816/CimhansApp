import { Injectable } from '@nestjs/common';
import { type VerifiedIdentity } from '../../core/auth/identity';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { execute, first, qb } from '../../core/database/query';
import { setActor, UnitOfWork } from '../../core/database/unit-of-work';
import { ConsentsService } from '../consents/consents.service';
import { type MeDto } from '../users/users.dto';
import { UsersService } from '../users/users.service';
import { requireEmailUnused, verifiedEmailOf } from './account-errors';
import { type RegisterParentDto } from './accounts.dto';

/**
 * Parent self-registration (AUTH-01). The person first creates their sign-in with the identity
 * provider and verifies their email address; this then creates the account, the parent profile,
 * the parent role and the consent records in one transaction. Staff never register: they are
 * invited (InvitationsService).
 */
@Injectable()
export class RegistrationService {
  constructor(
    private readonly unitOfWork: UnitOfWork,
    private readonly users: UsersService,
    private readonly consents: ConsentsService,
    private readonly audit: AuditService,
  ) {}

  async registerParent(
    identity: VerifiedIdentity,
    origin: AuditOrigin,
    body: RegisterParentDto,
  ): Promise<MeDto> {
    const email = verifiedEmailOf(identity);
    const language = body.preferredLanguage ?? 'en';
    return this.unitOfWork.run(null, async (tx) => {
      await this.consents.requireAcceptanceOfCurrent(tx, language, body.acceptedConsentDocumentIds);
      await requireEmailUnused(tx, email);
      const userId = await this.users.create(tx, {
        subject: identity.subject,
        accountType: 'parent',
        email,
        fullName: body.fullName,
        phoneE164: body.phoneE164,
        preferredLanguage: language,
      });
      await setActor(tx, userId);
      const actor: AuditOrigin = { ...origin, actorUserId: userId, actorAccountType: 'parent' };

      await execute(tx, qb.insertInto('parent_profiles').values({ user_id: userId }));
      const role = await first(tx, qb.selectFrom('roles').select('id').where('key', '=', 'parent'));
      if (!role) {
        throw new Error('the parent role is missing (migration 0009)');
      }
      // granted_by null: self-registration is a system grant (see 0002, enforce_user_role_rules).
      await execute(
        tx,
        qb.insertInto('user_roles').values({ user_id: userId, role_id: role.id, granted_by: null }),
      );
      await this.consents.accept(tx, actor, userId, language, body.acceptedConsentDocumentIds);
      await this.audit.record(tx, actor, {
        action: 'user.register',
        outcome: 'success',
        entityType: 'user',
        entityId: userId,
        details: { accountType: 'parent' },
      });
      return this.users.me(tx, userId, identity.secondFactor !== null);
    });
  }
}
