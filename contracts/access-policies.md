# Access policies by route

Generated from the controllers by `npm run docs:routes` (in `backend/`); `test/e2e/routes.spec.ts`
fails when this file is out of date. Do not edit it by hand. Paths are below `/api/v1`.

- **Policy**: who may call the route (`docs/05-permissions.md`). Relationship checks (which
  patient) follow in the services and answer `404`.
- **Before MFA**: staff accounts may call it before they have a second factor.
- **Consents pending**: reachable while required consent documents are not accepted.
- **Step-up**: needs a sign-in within the last 5 minutes (`401 reauthentication_required`).
- **Rate limit**: every route is limited per client address and per user (`429 rate_limited`
  with `Retry-After`); strict routes have a much lower limit per client address.

| Method | Path | Policy | Before MFA | Consents pending | Step-up | Rate limit |
|---|---|---|---|---|---|---|
| GET | `/admin/assignments` | `assignments.manage` |  |  |  |  |
| POST | `/admin/assignments` | `assignments.manage` |  |  |  |  |
| POST | `/admin/assignments/:id/end` | `assignments.manage` |  |  |  |  |
| POST | `/admin/assignments/:id/transfer` | `assignments.manage` |  |  |  |  |
| GET | `/admin/audit-logs` | `audit.view` |  |  |  |  |
| GET | `/admin/audit-logs/export` | `audit.view` |  |  | yes |  |
| PATCH | `/admin/branches/:id` | `settings.manage` |  |  |  |  |
| PUT | `/admin/branches/:id/hours` | `settings.manage` |  |  |  |  |
| GET | `/admin/clinic-settings` | `settings.manage` |  |  |  |  |
| PATCH | `/admin/clinic-settings` | `settings.manage` |  |  |  |  |
| GET | `/admin/dashboard` | Authenticated |  |  |  |  |
| GET | `/admin/employees` | `employees.manage` |  |  |  |  |
| POST | `/admin/employees` | `employees.manage` |  |  |  |  |
| GET | `/admin/employees/:id` | `employees.manage` |  |  |  |  |
| PATCH | `/admin/employees/:id` | `employees.manage` |  |  |  |  |
| POST | `/admin/employees/:id/account/reactivate` | `employees.manage` |  |  | yes |  |
| POST | `/admin/employees/:id/account/suspend` | `employees.manage` |  |  | yes |  |
| POST | `/admin/employees/:id/credentials` | `employees.manage` |  |  |  |  |
| PATCH | `/admin/employees/:id/credentials/:credentialId` | `employees.manage` |  |  |  |  |
| POST | `/admin/employees/:id/credentials/:credentialId/reject` | `employees.manage` |  |  |  |  |
| POST | `/admin/employees/:id/credentials/:credentialId/verify` | `employees.manage` |  |  |  |  |
| POST | `/admin/employees/:id/directory/publish` | `employees.manage` |  |  |  |  |
| POST | `/admin/employees/:id/directory/unpublish` | `employees.manage` |  |  |  |  |
| POST | `/admin/employees/:id/employment` | `employees.manage` |  |  |  |  |
| PUT | `/admin/employees/:id/services` | `employees.manage` |  |  |  |  |
| GET | `/admin/guardian-links` | `guardians.verify` |  |  |  |  |
| GET | `/admin/guardian-links/:id` | `guardians.verify` |  |  |  |  |
| PATCH | `/admin/guardian-links/:id` | `guardians.verify` |  |  |  |  |
| POST | `/admin/guardian-links/:id/reject` | `guardians.verify` |  |  |  |  |
| POST | `/admin/guardian-links/:id/revoke` | `guardians.verify` |  |  |  |  |
| POST | `/admin/guardian-links/:id/verify` | `guardians.verify` |  |  |  |  |
| GET | `/admin/holidays` | `settings.manage` |  |  |  |  |
| POST | `/admin/holidays` | `settings.manage` |  |  |  |  |
| DELETE | `/admin/holidays/:id` | `settings.manage` |  |  |  |  |
| GET | `/admin/invitations` | `invitations.manage` |  |  |  |  |
| POST | `/admin/invitations` | `invitations.manage` |  |  | yes |  |
| POST | `/admin/invitations/:invitationId/revoke` | `invitations.manage` |  |  | yes |  |
| GET | `/admin/parents` | `parents.manage` |  |  |  |  |
| GET | `/admin/parents/:userId` | `parents.manage` |  |  |  |  |
| POST | `/admin/parents/:userId/deactivate` | `parents.manage` |  |  | yes |  |
| POST | `/admin/parents/:userId/reactivate` | `parents.manage` |  |  |  |  |
| POST | `/admin/parents/:userId/suspend` | `parents.manage` |  |  |  |  |
| GET | `/admin/patients` | `patients.view_admin` |  |  |  |  |
| POST | `/admin/patients` | `patients.manage` |  |  |  |  |
| GET | `/admin/patients/:id` | `patients.view_admin` |  |  |  |  |
| PATCH | `/admin/patients/:id` | `patients.manage` |  |  |  |  |
| POST | `/admin/patients/:id/activate` | `patients.manage` |  |  |  |  |
| POST | `/admin/patients/:id/archive` | `patients.manage` |  |  |  |  |
| POST | `/admin/patients/:id/discharge` | `patients.manage` |  |  |  |  |
| POST | `/admin/patients/:id/guardian-links` | `guardians.verify` |  |  |  |  |
| POST | `/admin/patients/:id/hold` | `patients.manage` |  |  |  |  |
| POST | `/admin/patients/:id/readmit` | `patients.manage` |  |  |  |  |
| POST | `/admin/patients/:id/resume` | `patients.manage` |  |  |  |  |
| GET | `/admin/profile-changes` | `employees.manage` |  |  |  |  |
| POST | `/admin/profile-changes/:id/approve` | `employees.manage` |  |  |  |  |
| POST | `/admin/profile-changes/:id/reject` | `employees.manage` |  |  |  |  |
| GET | `/admin/roles` | `roles.view` |  |  |  |  |
| GET | `/admin/services` | `services.manage` |  |  |  |  |
| POST | `/admin/services` | `services.manage` |  |  |  |  |
| GET | `/admin/services/:id` | `services.manage` |  |  |  |  |
| PATCH | `/admin/services/:id` | `services.manage` |  |  |  |  |
| GET | `/admin/therapists` | `assignments.manage` |  |  |  |  |
| POST | `/admin/users/:userId/deactivate` | `users.manage_security` |  |  | yes |  |
| POST | `/admin/users/:userId/roles` | `roles.manage` |  |  | yes |  |
| DELETE | `/admin/users/:userId/roles/:roleKey` | `roles.manage` |  |  | yes |  |
| GET | `/announcements` | Authenticated |  |  |  |  |
| POST | `/auth/accept-invitation` | Identity token only |  |  |  | strict |
| POST | `/auth/register-parent` | Identity token only |  |  |  | strict |
| GET | `/clinic` | Public |  |  |  |  |
| GET | `/consent-documents/current` | Public |  |  |  |  |
| GET | `/directory/employees` | `directory.view` |  |  |  |  |
| GET | `/directory/employees/:id` | `directory.view` |  |  |  |  |
| GET | `/directory/filters` | `directory.view` |  |  |  |  |
| GET | `/health/live` | Public |  |  |  |  |
| GET | `/health/ready` | Public |  |  |  |  |
| GET | `/me` | Authenticated | yes | yes |  |  |
| PATCH | `/me` | `profile.manage_own` |  | yes |  |  |
| POST | `/me/consents` | `profile.manage_own` |  | yes |  |  |
| GET | `/me/privacy-requests` | `privacy.submit_own` |  | yes |  |  |
| POST | `/me/privacy-requests` | `privacy.submit_own` |  | yes |  |  |
| POST | `/me/sign-out-everywhere` | Authenticated | yes | yes |  |  |
| GET | `/parent/children` | `children.view_own` |  |  |  |  |
| POST | `/parent/children` | `children.register` |  |  |  |  |
| GET | `/parent/children/:patientId` | `children.view_own` |  |  |  |  |
| GET | `/parent/children/:patientId/care-team` | `children.view_own` |  |  |  |  |
| GET | `/parent/dashboard` | `children.view_own` |  |  |  |  |
| GET | `/therapist/clinical-access` | `clinical_access.approve` |  |  |  |  |
| POST | `/therapist/clinical-access/:therapistProfileId/approve` | `clinical_access.approve` |  |  | yes |  |
| POST | `/therapist/clinical-access/:therapistProfileId/revoke` | `clinical_access.approve` |  |  | yes |  |
| GET | `/therapist/dashboard` | `patients.view_assigned` |  |  |  |  |
| GET | `/therapist/patients` | `patients.view_assigned` |  |  |  |  |
| GET | `/therapist/patients/:patientId` | `patients.view_assigned` |  |  |  |  |
| GET | `/therapist/profile` | `profile.manage_own` |  |  |  |  |
| PATCH | `/therapist/profile` | `profile.manage_own` |  |  |  |  |
| DELETE | `/therapist/profile/pending-change` | `profile.manage_own` |  |  |  |  |
| POST | `/therapist/staff/:userId/clinical-roles` | `roles.grant_clinical` |  |  | yes |  |
| DELETE | `/therapist/staff/:userId/clinical-roles/:roleKey` | `roles.grant_clinical` |  |  | yes |  |
