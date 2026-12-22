import { sql } from 'kysely';
import { type SqlExecutor } from '../database/database';
import { first, qb } from '../database/query';

/**
 * A user with roles, permissions and whether consents are pending, read in one query. The
 * access guard runs it on every request; nothing is cached, so status, revocation and role
 * changes apply on the next request.
 */
export function loadAccount(
  executor: SqlExecutor,
  key: { readonly subject: string } | { readonly id: string },
) {
  const query = qb.selectFrom('users as u').select([
    'u.id',
    'u.account_type',
    'u.status',
    'u.tokens_valid_after',
    'u.full_name',
    'u.email',
    'u.email_verified_at',
    'u.phone_e164',
    'u.phone_verified_at',
    'u.preferred_language',
    sql<string[]>`array(
        select distinct r.key from user_roles ur join roles r on r.id = ur.role_id
        where ur.user_id = u.id order by r.key)`.as('roles'),
    sql<string[]>`array(
        select distinct p.key from user_roles ur
        join role_permissions rp on rp.role_id = ur.role_id
        join permissions p on p.id = rp.permission_id
        where ur.user_id = u.id order by p.key)`.as('permissions'),
    sql<boolean>`exists (select 1 from pending_consent_documents(u.id))`.as('has_pending_consents'),
  ]);
  return first(
    executor,
    'subject' in key
      ? query.where('u.auth_provider', '=', 'firebase').where('u.auth_subject', '=', key.subject)
      : query.where('u.id', '=', key.id),
  );
}

export type AccountRow = NonNullable<Awaited<ReturnType<typeof loadAccount>>>;
