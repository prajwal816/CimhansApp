import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { DATABASE, type Database } from '../../core/database/database';
import { likeTerm, parameters } from '../../core/database/sql-parameters';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { decodeKeyCursor, DEFAULT_PAGE_SIZE, keyPageOf } from '../../core/http/pagination';
import {
  type AccountStatusAction,
  AccountStatusErrors,
  AccountStatusService,
} from '../users/account-status.service';
import { type ParentAccountDto, type ParentListQueryDto, type ParentPageDto } from './families.dto';
import {
  PARENT_FROM,
  PARENT_SUMMARY_COLUMNS,
  parentAccount,
  type ParentSummaryRow,
  toParentSummary,
} from './family-queries';

/**
 * Parent accounts for the clinic administration (ADM-03, parents.manage): details for contacting
 * and verifying the family, their guardian links, and the account status. Suspension is
 * reversible; deactivation is final and ends the identity provider's sessions.
 */
@Injectable()
export class ParentsService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly accounts: AccountStatusService,
  ) {}

  async list(query: ParentListQueryDto): Promise<ParentPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeKeyCursor(query.cursor);
    const { values, p } = parameters();
    const where = [`u.account_type = 'parent'`];
    if (query.q) {
      const term = p(likeTerm(query.q));
      where.push(`(u.full_name ilike '%' || ${term} || '%' or u.email ilike '%' || ${term} || '%')`);
    }
    if (query.status) {
      where.push(`u.status = ${p(query.status)}`);
    }
    if (cursor) {
      where.push(`(lower(u.full_name), u.id) > (${p(cursor.key)}, ${p(cursor.id)}::uuid)`);
    }
    const { rows } = await this.db.query<ParentSummaryRow & { id: string }>(
      `select ${PARENT_SUMMARY_COLUMNS}, u.id ${PARENT_FROM}
        where ${where.join(' and ')}
        order by lower(u.full_name), u.id
        limit ${p(limit + 1)}`,
      values,
    );
    const page = keyPageOf(rows, limit);
    return { items: page.rows.map(toParentSummary), nextCursor: page.nextCursor };
  }

  async get(userId: string): Promise<ParentAccountDto> {
    const parent = await parentAccount(this.db, userId);
    if (!parent) {
      throw AccountStatusErrors.notFound();
    }
    return parent;
  }

  async changeStatus(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    userId: string,
    action: AccountStatusAction,
    reason?: string,
  ): Promise<ParentAccountDto> {
    const target = await this.unitOfWork.run(actor.id, async (tx) => {
      const target = await this.accounts.lock(tx, userId);
      if (!target || target.accountType !== 'parent') {
        throw AccountStatusErrors.notFound();
      }
      await this.accounts.change(tx, actor, origin, target, action, reason);
      return target;
    });
    if (action === 'deactivate') {
      await this.accounts.endProviderSessions(target);
    }
    return this.get(userId);
  }
}
