import { AppError } from '../errors/problem-details';

/** Errors of the access pipeline (04-api-spec.md §2 and §6). Titles are shown to people. */
export const AuthErrors = {
  authenticationRequired: () => new AppError(401, 'authentication_required', 'Please sign in to continue.'),
  accountInactive: () =>
    new AppError(401, 'account_inactive', 'This account is not active. Please contact the clinic.'),
  reauthenticationRequired: () =>
    new AppError(401, 'reauthentication_required', 'For your security, please sign in again to continue.'),
  registrationRequired: () =>
    new AppError(403, 'registration_required', 'Please finish creating your account first.'),
  alreadyRegistered: () =>
    new AppError(409, 'already_registered', 'An account already exists for this sign-in.'),
  mfaRequired: () => new AppError(403, 'mfa_required', 'Please set up two-step verification to continue.'),
  consentRequired: () =>
    new AppError(403, 'consent_required', 'Please review and accept the updated documents to continue.'),
  forbidden: () => new AppError(403, 'forbidden', 'You do not have permission to do this.'),
} as const;
