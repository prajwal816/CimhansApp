import { type VerifiedIdentity } from '../../core/auth/identity';
import { type SqlExecutor } from '../../core/database/database';
import { AppError } from '../../core/errors/problem-details';

/** Errors of account creation (04-api-spec.md §2). Titles are shown to people. */
export const AccountErrors = {
  emailNotVerified: () =>
    new AppError(403, 'email_not_verified', 'Please verify your email address first, then try again.'),
  emailInUse: () =>
    new AppError(
      409,
      'email_in_use',
      'An account with this email address already exists. Please contact the clinic.',
    ),
  invitationInvalid: () =>
    new AppError(
      404,
      'invitation_invalid',
      'This invitation is no longer valid. It may have expired or been used; please ask the clinic for a new one.',
    ),
  invitationEmailMismatch: () =>
    new AppError(
      403,
      'invitation_email_mismatch',
      'Please sign in with the email address the invitation was sent to.',
    ),
} as const;

/** The identity's email address, which the identity provider must have verified. */
export function verifiedEmailOf(identity: VerifiedIdentity): string {
  if (!identity.emailVerified || identity.email === null) {
    throw AccountErrors.emailNotVerified();
  }
  return identity.email;
}

/** Email addresses are unique across accounts, ignoring case (users_email_lower_key). */
export async function requireEmailUnused(executor: SqlExecutor, email: string): Promise<void> {
  const { rows } = await executor.query('select 1 from users where lower(email) = lower($1)', [email]);
  if (rows.length > 0) {
    throw AccountErrors.emailInUse();
  }
}
