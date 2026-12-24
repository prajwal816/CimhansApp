import { type SqlExecutor } from '../../core/database/database';
import { type Language } from '../consents/consents.dto';
import { DISPLAY_NAME } from '../dashboards/sql';
import { LISTED } from '../employees/directory.service';
import { type UserStatus } from '../permissions/roles.dto';
import {
  type AdminPatientDto,
  type AdminPatientSummaryDto,
  type AssignmentRole,
  type ChildCareTeamMemberDto,
  type GuardianLinkDto,
  type GuardianLinkStatus,
  type GuardianPermissionsDto,
  type GuardianRelationship,
  type LinkedPatientDto,
  type ParentAccountDto,
  type ParentSummaryDto,
  type PatientStatus,
  type VerificationMethod,
} from './families.dto';

export { DISPLAY_NAME };

/** Under 18 today, clinic time: the rule the database applies to activation (CH006). */
export const IS_MINOR = `p.date_of_birth > clinic_today() - interval '18 years'`;

/** A link that gives access today: verified and within its validity (is_verified_guardian). */
export const CURRENT_LINK = `gr.verification_status = 'verified'
  and gr.valid_from <= clinic_today() and (gr.valid_until is null or gr.valid_until >= clinic_today())`;

export interface PermissionColumns {
  can_book: boolean;
  can_view_clinical_reports: boolean;
  can_message: boolean;
  can_manage_billing: boolean;
}

export const permissionsOf = (row: PermissionColumns): GuardianPermissionsDto => ({
  canBook: row.can_book,
  canViewClinicalReports: row.can_view_clinical_reports,
  canMessage: row.can_message,
  canManageBilling: row.can_manage_billing,
});

// ─── Patients ────────────────────────────────────────────────────────────

export const PATIENT_SUMMARY_COLUMNS = `
  p.id, p.patient_number, ${DISPLAY_NAME} as display_name, p.first_name, p.last_name, p.preferred_name,
  p.date_of_birth, ${IS_MINOR} as is_minor, p.status, b.code as branch_code, p.created_at,
  (select count(*)::int from guardian_relationships g
    where g.patient_id = p.id and g.verification_status = 'verified') as verified_guardians,
  (select count(*)::int from guardian_relationships g
    where g.patient_id = p.id and g.verification_status = 'pending') as pending_guardians,
  (select count(*)::int from therapist_assignments ta
    where ta.patient_id = p.id and ta.status = 'active') as active_assignments,
  lower(concat_ws(' ', p.first_name, p.last_name)) as sort_key`;

export const PATIENT_FROM = `from patient_profiles p join clinic_branches b on b.id = p.branch_id`;

export interface PatientSummaryRow {
  id: string;
  patient_number: string | null;
  display_name: string;
  first_name: string;
  last_name: string | null;
  preferred_name: string | null;
  date_of_birth: string;
  is_minor: boolean;
  status: PatientStatus;
  branch_code: string;
  created_at: Date;
  verified_guardians: number;
  pending_guardians: number;
  active_assignments: number;
  sort_key: string;
}

export const toPatientSummary = (row: PatientSummaryRow): AdminPatientSummaryDto => ({
  id: row.id,
  patientNumber: row.patient_number,
  displayName: row.display_name,
  firstName: row.first_name,
  lastName: row.last_name,
  preferredName: row.preferred_name,
  dateOfBirth: row.date_of_birth,
  isMinor: row.is_minor,
  status: row.status,
  branchCode: row.branch_code,
  guardians: { verified: row.verified_guardians, pending: row.pending_guardians },
  activeAssignments: row.active_assignments,
  createdAt: row.created_at,
});

interface PatientDetailRow extends PatientSummaryRow {
  version: number;
  preferred_language: Language;
  branch_name: string;
  registered_by_user_id: string;
  registered_by_name: string;
  activated_at: Date | null;
  activated_by: string | null;
  activated_by_name: string | null;
}

interface PatientLinkRow extends PermissionColumns {
  id: string;
  status: GuardianLinkStatus;
  relationship: GuardianRelationship;
  is_primary: boolean;
  created_at: Date;
  parent_user_id: string;
  parent_name: string;
  parent_email: string;
  parent_phone: string | null;
  parent_status: UserStatus;
}

interface AssignmentRow {
  id: string;
  therapist_name: string;
  service_code: string | null;
  service_name: string | null;
  role: AssignmentRole;
  starts_on: string;
}

/** The administrative record: demographics, statuses, guardians and current assignments only. */
export async function patientDetail(executor: SqlExecutor, id: string): Promise<AdminPatientDto | undefined> {
  const { rows } = await executor.query<PatientDetailRow>(
    `select ${PATIENT_SUMMARY_COLUMNS}, p.version, p.preferred_language, b.name as branch_name,
            p.registered_by_user_id, ru.full_name as registered_by_name,
            p.activated_at, p.activated_by, au.full_name as activated_by_name
       ${PATIENT_FROM}
       join users ru on ru.id = p.registered_by_user_id
       left join users au on au.id = p.activated_by
      where p.id = $1`,
    [id],
  );
  const row = rows[0];
  if (!row) {
    return undefined;
  }
  const links = await executor.query<PatientLinkRow>(
    `select gr.id, gr.verification_status as status, gr.relationship, gr.is_primary, gr.created_at,
            gr.can_book, gr.can_view_clinical_reports, gr.can_message, gr.can_manage_billing,
            u.id as parent_user_id, u.full_name as parent_name, u.email as parent_email,
            u.phone_e164 as parent_phone, u.status as parent_status
       from guardian_relationships gr
       join parent_profiles pp on pp.id = gr.parent_profile_id
       join users u on u.id = pp.user_id
      where gr.patient_id = $1
      order by gr.created_at, gr.id`,
    [id],
  );
  const assignments = await executor.query<AssignmentRow>(
    `select ta.id, ep.full_name as therapist_name, s.code as service_code, s.name as service_name,
            ta.assignment_role as role, ta.starts_on
       from therapist_assignments ta
       join therapist_profiles tp on tp.id = ta.therapist_profile_id
       join employee_profiles ep on ep.id = tp.employee_profile_id
       left join services s on s.id = ta.service_id
      where ta.patient_id = $1 and ta.status = 'active'
      order by ta.starts_on, ta.id`,
    [id],
  );
  return {
    ...toPatientSummary(row),
    version: row.version,
    preferredLanguage: row.preferred_language,
    branchName: row.branch_name,
    registeredBy: { userId: row.registered_by_user_id, name: row.registered_by_name },
    activatedAt: row.activated_at,
    activatedBy:
      row.activated_by && row.activated_by_name
        ? { userId: row.activated_by, name: row.activated_by_name }
        : null,
    guardianLinks: links.rows.map((link) => ({
      id: link.id,
      status: link.status,
      relationship: link.relationship,
      isPrimary: link.is_primary,
      permissions: permissionsOf(link),
      parent: {
        userId: link.parent_user_id,
        fullName: link.parent_name,
        email: link.parent_email,
        phoneE164: link.parent_phone,
        accountStatus: link.parent_status,
      },
      createdAt: link.created_at,
    })),
    assignments: assignments.rows.map((assignment) => ({
      id: assignment.id,
      therapistName: assignment.therapist_name,
      service:
        assignment.service_code && assignment.service_name
          ? { code: assignment.service_code, name: assignment.service_name }
          : null,
      role: assignment.role,
      startsOn: assignment.starts_on,
    })),
  };
}

// ─── Guardian links ──────────────────────────────────────────────────────

export const GUARDIAN_LINK_COLUMNS = `
  gr.id, gr.version, gr.verification_status as status, gr.relationship, gr.relationship_note, gr.is_primary,
  gr.can_book, gr.can_view_clinical_reports, gr.can_message, gr.can_manage_billing,
  gr.valid_from, gr.valid_until, gr.created_at,
  gr.verification_method, gr.verification_note, gr.verified_at, vu.full_name as verified_by_name,
  gr.rejected_reason, gr.revoked_at, xu.full_name as revoked_by_name, gr.revoked_reason,
  p.id as patient_id, ${DISPLAY_NAME} as patient_name, p.date_of_birth, ${IS_MINOR} as is_minor,
  p.patient_number, p.status as patient_status, p.registered_by_user_id = u.id as requested_by_parent,
  u.id as parent_user_id, u.full_name as parent_name, u.email as parent_email, u.phone_e164 as parent_phone,
  u.status as parent_status,
  to_char(gr.created_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') as cursor_at`;

export const GUARDIAN_LINK_FROM = `
  from guardian_relationships gr
  join patient_profiles p on p.id = gr.patient_id
  join parent_profiles pp on pp.id = gr.parent_profile_id
  join users u on u.id = pp.user_id
  left join users vu on vu.id = gr.verified_by
  left join users xu on xu.id = gr.revoked_by`;

export interface GuardianLinkRow extends PermissionColumns {
  id: string;
  version: number;
  status: GuardianLinkStatus;
  relationship: GuardianRelationship;
  relationship_note: string | null;
  is_primary: boolean;
  valid_from: string;
  valid_until: string | null;
  created_at: Date;
  verification_method: VerificationMethod | null;
  verification_note: string | null;
  verified_at: Date | null;
  verified_by_name: string | null;
  rejected_reason: string | null;
  revoked_at: Date | null;
  revoked_by_name: string | null;
  revoked_reason: string | null;
  patient_id: string;
  patient_name: string;
  date_of_birth: string;
  is_minor: boolean;
  patient_number: string | null;
  patient_status: PatientStatus;
  requested_by_parent: boolean;
  parent_user_id: string;
  parent_name: string;
  parent_email: string;
  parent_phone: string | null;
  parent_status: UserStatus;
  cursor_at: string;
}

export const toGuardianLink = (row: GuardianLinkRow): GuardianLinkDto => ({
  id: row.id,
  version: row.version,
  status: row.status,
  relationship: row.relationship,
  relationshipNote: row.relationship_note,
  isPrimary: row.is_primary,
  permissions: permissionsOf(row),
  validFrom: row.valid_from,
  validUntil: row.valid_until,
  requestedByParent: row.requested_by_parent,
  createdAt: row.created_at,
  patient: {
    id: row.patient_id,
    displayName: row.patient_name,
    dateOfBirth: row.date_of_birth,
    isMinor: row.is_minor,
    patientNumber: row.patient_number,
    status: row.patient_status,
  },
  parent: {
    userId: row.parent_user_id,
    fullName: row.parent_name,
    email: row.parent_email,
    phoneE164: row.parent_phone,
    accountStatus: row.parent_status,
  },
  verification:
    row.verification_method && row.verified_at
      ? {
          method: row.verification_method,
          note: row.verification_note,
          verifiedAt: row.verified_at,
          verifiedBy: row.verified_by_name,
        }
      : null,
  rejectedReason: row.rejected_reason,
  revocation: row.revoked_at
    ? { revokedAt: row.revoked_at, revokedBy: row.revoked_by_name, reason: row.revoked_reason }
    : null,
});

export async function guardianLink(executor: SqlExecutor, id: string): Promise<GuardianLinkDto | undefined> {
  const { rows } = await executor.query<GuardianLinkRow>(
    `select ${GUARDIAN_LINK_COLUMNS} ${GUARDIAN_LINK_FROM} where gr.id = $1`,
    [id],
  );
  return rows[0] ? toGuardianLink(rows[0]) : undefined;
}

// ─── Parents ─────────────────────────────────────────────────────────────

export const PARENT_SUMMARY_COLUMNS = `
  u.id as user_id, u.full_name, u.email, u.phone_e164, u.status, u.created_at,
  (select count(*)::int from guardian_relationships g
    where g.parent_profile_id = pp.id and g.verification_status = 'verified') as verified_links,
  (select count(*)::int from guardian_relationships g
    where g.parent_profile_id = pp.id and g.verification_status = 'pending') as pending_links,
  lower(u.full_name) as sort_key`;

export const PARENT_FROM = `from users u join parent_profiles pp on pp.user_id = u.id`;

export interface ParentSummaryRow {
  user_id: string;
  full_name: string;
  email: string;
  phone_e164: string | null;
  status: UserStatus;
  created_at: Date;
  verified_links: number;
  pending_links: number;
  sort_key: string;
}

export const toParentSummary = (row: ParentSummaryRow): ParentSummaryDto => ({
  userId: row.user_id,
  fullName: row.full_name,
  email: row.email,
  phoneE164: row.phone_e164,
  status: row.status,
  links: { verified: row.verified_links, pending: row.pending_links },
  createdAt: row.created_at,
});

interface ParentDetailRow extends ParentSummaryRow {
  preferred_language: Language;
  email_verified: boolean;
  deactivated_at: Date | null;
}

interface ParentLinkRow extends PermissionColumns {
  id: string;
  status: GuardianLinkStatus;
  relationship: GuardianRelationship;
  is_primary: boolean;
  patient_id: string;
  patient_name: string;
  date_of_birth: string;
  is_minor: boolean;
  patient_number: string | null;
  patient_status: PatientStatus;
}

export async function parentAccount(
  executor: SqlExecutor,
  userId: string,
): Promise<ParentAccountDto | undefined> {
  const { rows } = await executor.query<ParentDetailRow>(
    `select ${PARENT_SUMMARY_COLUMNS}, u.preferred_language, u.email_verified_at is not null as email_verified,
            u.deactivated_at
       ${PARENT_FROM}
      where u.id = $1 and u.account_type = 'parent'`,
    [userId],
  );
  const row = rows[0];
  if (!row) {
    return undefined;
  }
  const links = await executor.query<ParentLinkRow>(
    `select gr.id, gr.verification_status as status, gr.relationship, gr.is_primary,
            gr.can_book, gr.can_view_clinical_reports, gr.can_message, gr.can_manage_billing,
            p.id as patient_id, ${DISPLAY_NAME} as patient_name, p.date_of_birth, ${IS_MINOR} as is_minor,
            p.patient_number, p.status as patient_status
       from guardian_relationships gr
       join parent_profiles pp on pp.id = gr.parent_profile_id
       join patient_profiles p on p.id = gr.patient_id
      where pp.user_id = $1
      order by gr.created_at, gr.id`,
    [userId],
  );
  return {
    ...toParentSummary(row),
    preferredLanguage: row.preferred_language,
    emailVerified: row.email_verified,
    deactivatedAt: row.deactivated_at,
    guardianLinks: links.rows.map((link) => ({
      id: link.id,
      status: link.status,
      relationship: link.relationship,
      isPrimary: link.is_primary,
      permissions: permissionsOf(link),
      patient: linkedPatient(link),
    })),
  };
}

const linkedPatient = (row: ParentLinkRow): LinkedPatientDto => ({
  id: row.patient_id,
  displayName: row.patient_name,
  dateOfBirth: row.date_of_birth,
  isMinor: row.is_minor,
  patientNumber: row.patient_number,
  status: row.patient_status,
});

// ─── Families' care team ─────────────────────────────────────────────────

interface CareTeamRow {
  name: string;
  designation: string;
  role: AssignmentRole;
  service_code: string | null;
  service_name: string | null;
  directory_id: string | null;
}

/**
 * Current assignments of therapists still employed, as families see them: name, designation,
 * role and service, and the directory profile when it is published. No contact details.
 */
export async function careTeam(executor: SqlExecutor, patientId: string): Promise<ChildCareTeamMemberDto[]> {
  const { rows } = await executor.query<CareTeamRow>(
    `select ep.full_name as name, ep.designation, ta.assignment_role as role,
            s.code as service_code, s.name as service_name,
            case when ${LISTED} then ep.id end as directory_id
       from therapist_assignments ta
       join therapist_profiles tp on tp.id = ta.therapist_profile_id
       join employee_profiles ep on ep.id = tp.employee_profile_id
       left join services s on s.id = ta.service_id
      where ta.patient_id = $1
        and ta.status = 'active'
        and ta.starts_on <= clinic_today()
        and (ta.ends_on is null or ta.ends_on >= clinic_today())
        and ep.employment_status <> 'inactive'
      order by case ta.assignment_role when 'primary' then 0 when 'secondary' then 1 else 2 end,
               ep.full_name, ta.id`,
    [patientId],
  );
  return rows.map((row) => ({
    name: row.name,
    designation: row.designation,
    role: row.role,
    service: row.service_code && row.service_name ? { code: row.service_code, name: row.service_name } : null,
    directoryId: row.directory_id,
  }));
}
