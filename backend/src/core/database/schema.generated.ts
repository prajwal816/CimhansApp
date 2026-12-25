/**
 * Table types for the Kysely query builder, generated from database/migrations by
 * `npm run db:types`. Do not edit: test/database/schema-types.spec.ts fails when this file and
 * the migrations disagree.
 */
import { type ColumnType } from 'kysely';

/** A column the database fills in when an insert leaves it out (unwraps column types). */
export type Generated<T> =
  T extends ColumnType<infer S, infer I, infer U>
    ? ColumnType<S, I | undefined, U>
    : ColumnType<T, T | undefined, T>;

/** A column only the database writes (identity always, generated columns). */
export type GeneratedAlways<T> =
  T extends ColumnType<infer S, infer _I, infer _U>
    ? ColumnType<S, never, never>
    : ColumnType<T, never, never>;

/** timestamptz: read as a Date; written as a Date or ISO 8601 text. */
export type Timestamp = ColumnType<Date, Date | string, Date | string>;

/** jsonb: read as parsed JSON; written as JSON text (JSON.stringify). */
export type Json = ColumnType<unknown, string, string>;

/** bytea */
export type Bytes = Uint8Array;

export interface AnnouncementsTable {
  id: Generated<string>;
  branch_id: string | null;
  audience: string;
  title: string;
  body: string;
  status: Generated<string>;
  publish_at: Timestamp | null;
  expires_at: Timestamp | null;
  created_by: string;
  published_by: string | null;
  published_at: Timestamp | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface AppointmentHistoryTable {
  id: GeneratedAlways<number>;
  appointment_id: string;
  from_status: string | null;
  to_status: string;
  changed_by: string | null;
  reason: string | null;
  changed_at: Generated<Timestamp>;
}

export interface AppointmentSeriesTable {
  id: Generated<string>;
  patient_id: string;
  service_id: string;
  therapist_profile_id: string;
  recurrence_rule: string;
  mode: string;
  starts_on: string;
  ends_on: string;
  status: Generated<string>;
  created_by: string;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface AppointmentsTable {
  id: Generated<string>;
  branch_id: string;
  patient_id: string;
  service_id: string;
  therapist_profile_id: string;
  series_id: string | null;
  mode: string;
  starts_at: Timestamp;
  ends_at: Timestamp;
  status: Generated<string>;
  booked_via: string;
  requested_by_user_id: string;
  fee_quote_paise: number | null;
  parent_note: string | null;
  online_meeting_url: string | null;
  hold_expires_at: Timestamp | null;
  confirmed_at: Timestamp | null;
  confirmed_by: string | null;
  checked_in_at: Timestamp | null;
  started_at: Timestamp | null;
  completed_at: Timestamp | null;
  cancelled_at: Timestamp | null;
  cancelled_by: string | null;
  cancellation_reason_code: string | null;
  cancellation_note: string | null;
  rescheduled_to_id: string | null;
  version: Generated<number>;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface AttachmentsTable {
  id: Generated<string>;
  purpose: string;
  patient_id: string | null;
  uploaded_by: string;
  storage_key: string;
  content_type: string;
  byte_size: number;
  sha256: Bytes | null;
  display_name: string | null;
  status: Generated<string>;
  upload_completed_at: Timestamp | null;
  scanned_at: Timestamp | null;
  rejection_reason: string | null;
  deleted_at: Timestamp | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface AuditLogsTable {
  id: GeneratedAlways<number>;
  occurred_at: Generated<Timestamp>;
  actor_user_id: string | null;
  actor_account_type: string | null;
  action: string;
  outcome: string;
  entity_type: string | null;
  entity_id: string | null;
  patient_id: string | null;
  break_glass_session_id: string | null;
  request_id: string | null;
  ip_address: string | null;
  details: Generated<Json>;
}

export interface AvailabilityTable {
  id: Generated<string>;
  therapist_profile_id: string;
  branch_id: string;
  weekday: number;
  start_time: string;
  end_time: string;
  consultation_modes: Generated<string[]>;
  effective_from: string;
  effective_until: string | null;
  created_by: string | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface AvailabilityExceptionsTable {
  id: Generated<string>;
  therapist_profile_id: string;
  kind: string;
  starts_at: Timestamp;
  ends_at: Timestamp;
  consultation_modes: string[] | null;
  reason: string | null;
  status: Generated<string>;
  created_by: string;
  approved_by: string | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface BranchHoursTable {
  id: Generated<string>;
  branch_id: string;
  weekday: number;
  opens_at: string;
  closes_at: string;
}

export interface BreakGlassSessionsTable {
  id: Generated<string>;
  user_id: string;
  patient_id: string;
  reason: string;
  started_at: Generated<Timestamp>;
  expires_at: Timestamp;
  ended_at: Timestamp | null;
}

export interface ClinicBranchesTable {
  id: Generated<string>;
  code: string;
  name: string;
  address_line1: string | null;
  address_line2: string | null;
  city: string | null;
  state: string | null;
  postal_code: string | null;
  country_code: Generated<string>;
  timezone: Generated<string>;
  phone_e164: string | null;
  email: string | null;
  is_active: Generated<boolean>;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
  version: Generated<number>;
}

export interface ClinicHolidaysTable {
  id: Generated<string>;
  branch_id: string | null;
  holiday_date: string;
  name: string;
  created_by: string | null;
  created_at: Generated<Timestamp>;
}

export interface ClinicalNotesTable {
  id: Generated<string>;
  patient_id: string;
  author_user_id: string;
  appointment_id: string | null;
  note_type: string;
  visibility: Generated<string>;
  body: string;
  status: Generated<string>;
  signed_at: Timestamp | null;
  amends_note_id: string | null;
  version: Generated<number>;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface ConsentDocumentsTable {
  id: Generated<string>;
  kind: string;
  version: number;
  language: Generated<string>;
  title: string;
  body: string;
  is_placeholder: Generated<boolean>;
  status: Generated<string>;
  published_by: string | null;
  published_at: Timestamp | null;
  retired_at: Timestamp | null;
  created_at: Generated<Timestamp>;
}

export interface ConsentRecordsTable {
  id: Generated<string>;
  user_id: string;
  patient_id: string | null;
  consent_document_id: string;
  decision: string;
  method: string;
  recorded_by: string | null;
  created_at: Generated<Timestamp>;
}

export interface ConversationParticipantsTable {
  conversation_id: string;
  user_id: string;
  role: string;
  joined_at: Generated<Timestamp>;
  left_at: Timestamp | null;
  last_read_at: Timestamp | null;
  muted: Generated<boolean>;
}

export interface ConversationsTable {
  id: Generated<string>;
  kind: string;
  patient_id: string | null;
  subject: string | null;
  status: Generated<string>;
  created_by: string;
  closed_at: Timestamp | null;
  last_message_at: Timestamp | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface EmployeeCredentialsTable {
  id: Generated<string>;
  employee_profile_id: string;
  credential_type: string;
  title: string;
  issuing_body: string | null;
  credential_number: string | null;
  valid_until: string | null;
  verification_status: Generated<string>;
  verified_by: string | null;
  verified_at: Timestamp | null;
  show_in_directory: Generated<boolean>;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface EmployeeProfileChangesTable {
  id: Generated<string>;
  employee_profile_id: string;
  status: Generated<string>;
  bio: string | null;
  experience_years: number | null;
  consultation_languages: string[];
  specializations: Generated<string[]>;
  submitted_by: string;
  submitted_at: Generated<Timestamp>;
  reviewed_by: string | null;
  reviewed_at: Timestamp | null;
  review_note: string | null;
}

export interface EmployeeProfilesTable {
  id: Generated<string>;
  user_id: string | null;
  branch_id: string;
  employee_code: string | null;
  full_name: string;
  designation: string;
  directory_category: string;
  is_clinical: Generated<boolean>;
  employment_status: Generated<string>;
  work_email: string | null;
  work_phone_e164: string | null;
  joined_on: string | null;
  left_on: string | null;
  bio: string | null;
  experience_years: number | null;
  consultation_languages: Generated<string[]>;
  directory_visible: Generated<boolean>;
  directory_approved_by: string | null;
  directory_approved_at: Timestamp | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
  version: Generated<number>;
}

export interface EmployeeServicesTable {
  employee_profile_id: string;
  service_id: string;
  duration_minutes: number | null;
  fee_paise: number | null;
  is_active: Generated<boolean>;
  created_at: Generated<Timestamp>;
}

export interface EscalationsTable {
  id: Generated<string>;
  kind: string;
  patient_id: string | null;
  conversation_id: string | null;
  message_id: string | null;
  raised_by: string;
  summary: string;
  priority: Generated<string>;
  status: Generated<string>;
  assigned_to: string | null;
  acknowledged_at: Timestamp | null;
  resolved_at: Timestamp | null;
  resolution_note: string | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface GuardianRelationshipsTable {
  id: Generated<string>;
  patient_id: string;
  parent_profile_id: string;
  relationship: string;
  relationship_note: string | null;
  is_primary: Generated<boolean>;
  can_book: Generated<boolean>;
  can_view_clinical_reports: Generated<boolean>;
  can_message: Generated<boolean>;
  can_manage_billing: Generated<boolean>;
  verification_status: Generated<string>;
  verification_method: string | null;
  verification_note: string | null;
  verified_by: string | null;
  verified_at: Timestamp | null;
  rejected_reason: string | null;
  revoked_by: string | null;
  revoked_at: Timestamp | null;
  revoked_reason: string | null;
  valid_from: Generated<string>;
  valid_until: string | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
  version: Generated<number>;
}

export interface IdempotencyKeysTable {
  user_id: string;
  key: string;
  request_method: string;
  request_path: string;
  request_hash: Bytes;
  status: Generated<string>;
  response_status: number | null;
  response_body: Json | null;
  created_at: Generated<Timestamp>;
  expires_at: Generated<Timestamp>;
}

export interface InvitationsTable {
  id: Generated<string>;
  email: string;
  account_type: string;
  role_id: string;
  employee_profile_id: string;
  token_hash: Bytes;
  expires_at: Timestamp;
  invited_by: string;
  accepted_at: Timestamp | null;
  accepted_user_id: string | null;
  revoked_at: Timestamp | null;
  created_at: Generated<Timestamp>;
}

export interface LegalHoldsTable {
  id: Generated<string>;
  patient_id: string;
  reason: string;
  placed_by: string;
  placed_at: Generated<Timestamp>;
  released_by: string | null;
  released_at: Timestamp | null;
}

export interface MessageAttachmentsTable {
  message_id: string;
  attachment_id: string;
}

export interface MessagesTable {
  id: Generated<string>;
  conversation_id: string;
  sender_user_id: string | null;
  kind: Generated<string>;
  body: string | null;
  hidden_at: Timestamp | null;
  hidden_by: string | null;
  hidden_reason: string | null;
  created_at: Generated<Timestamp>;
}

export interface NotificationPreferencesTable {
  user_id: string;
  category: string;
  push_enabled: Generated<boolean>;
  email_enabled: Generated<boolean>;
  updated_at: Generated<Timestamp>;
}

export interface NotificationsTable {
  id: Generated<string>;
  user_id: string;
  category: string;
  event_type: string;
  title: string;
  body: string;
  push_title: Generated<string>;
  push_body: Generated<string>;
  link_path: string | null;
  patient_id: string | null;
  read_at: Timestamp | null;
  push_status: Generated<string>;
  push_attempts: Generated<number>;
  push_sent_at: Timestamp | null;
  email_status: Generated<string>;
  created_at: Generated<Timestamp>;
}

export interface ParentProfilesTable {
  id: Generated<string>;
  user_id: string;
  alternate_phone_e164: string | null;
  address_line1: string | null;
  address_line2: string | null;
  city: string | null;
  state: string | null;
  postal_code: string | null;
  preferred_contact_method: Generated<string>;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface PatientProfilesTable {
  id: Generated<string>;
  patient_number: string | null;
  branch_id: string;
  first_name: string;
  last_name: string | null;
  preferred_name: string | null;
  date_of_birth: string;
  preferred_language: Generated<string>;
  status: Generated<string>;
  registered_by_user_id: string;
  activated_at: Timestamp | null;
  activated_by: string | null;
  user_id: string | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
  version: Generated<number>;
}

export interface PatientServiceEnrollmentsTable {
  id: Generated<string>;
  patient_id: string;
  service_id: string;
  status: Generated<string>;
  enrolled_on: string;
  ended_on: string | null;
  enrolled_by: string;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface PermissionsTable {
  id: Generated<string>;
  key: string;
  description: string;
  allowed_account_types: string[];
  created_at: Generated<Timestamp>;
}

export interface PrivacyRequestsTable {
  id: Generated<string>;
  user_id: string;
  patient_id: string | null;
  kind: string;
  details: string | null;
  status: Generated<string>;
  due_at: Timestamp;
  handled_by: string | null;
  resolution_note: string | null;
  closed_at: Timestamp | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface ProgressReportsTable {
  id: Generated<string>;
  patient_id: string;
  therapist_profile_id: string;
  plan_id: string | null;
  title: string;
  period_start: string;
  period_end: string;
  body: string | null;
  attachment_id: string | null;
  status: Generated<string>;
  approved_by: string | null;
  approved_at: Timestamp | null;
  released_by: string | null;
  released_at: Timestamp | null;
  withdrawn_by: string | null;
  withdrawn_at: Timestamp | null;
  withdrawal_reason: string | null;
  version: Generated<number>;
  created_by: string;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface ResourcesTable {
  id: Generated<string>;
  title: string;
  description: string | null;
  kind: string;
  attachment_id: string | null;
  external_url: string | null;
  language: Generated<string>;
  service_id: string | null;
  status: Generated<string>;
  created_by: string;
  approved_by: string | null;
  approved_at: Timestamp | null;
  retired_at: Timestamp | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface RolePermissionsTable {
  role_id: string;
  permission_id: string;
}

export interface RolesTable {
  id: Generated<string>;
  key: string;
  name: string;
  description: string;
  account_type: string;
  grant_requires_clinical_director: Generated<boolean>;
  is_system: Generated<boolean>;
  created_at: Generated<Timestamp>;
}

export interface ServicesTable {
  id: Generated<string>;
  code: string;
  division: string;
  name: string;
  description: string | null;
  is_clinical: Generated<boolean>;
  bookable_by_parent: Generated<boolean>;
  bookable_for_prospective: Generated<boolean>;
  default_duration_minutes: number | null;
  consultation_modes: Generated<string[]>;
  fee_paise: number | null;
  is_active: Generated<boolean>;
  sort_order: Generated<number>;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
  version: Generated<number>;
}

export interface SystemSettingsTable {
  id: Generated<string>;
  branch_id: string | null;
  key: string;
  value: Json;
  description: string | null;
  updated_by: string | null;
  updated_at: Generated<Timestamp>;
}

export interface TaskFeedbackTable {
  id: Generated<string>;
  occurrence_id: string;
  submission_id: string | null;
  author_user_id: string;
  kind: string;
  body: string | null;
  created_at: Generated<Timestamp>;
}

export interface TaskOccurrencesTable {
  id: Generated<string>;
  task_id: string;
  sequence: number;
  due_at: Timestamp;
  status: Generated<string>;
  completed_at: Timestamp | null;
  overdue_at: Timestamp | null;
  reminder_sent_at: Timestamp | null;
  cancelled_at: Timestamp | null;
  version: Generated<number>;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface TaskResourcesTable {
  task_id: string;
  resource_id: string;
  added_at: Generated<Timestamp>;
}

export interface TaskSubmissionAttachmentsTable {
  submission_id: string;
  attachment_id: string;
}

export interface TaskSubmissionsTable {
  id: Generated<string>;
  occurrence_id: string;
  submitted_by: string;
  completion_status: string;
  completed_on: string | null;
  observations: string | null;
  feedback: string | null;
  questions: string | null;
  corrects_submission_id: string | null;
  created_at: Generated<Timestamp>;
}

export interface TherapistAssignmentsTable {
  id: Generated<string>;
  patient_id: string;
  therapist_profile_id: string;
  service_id: string | null;
  assignment_role: Generated<string>;
  status: Generated<string>;
  starts_on: string;
  ends_on: string | null;
  assigned_by: string;
  ended_by: string | null;
  end_reason: string | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface TherapistProfilesTable {
  id: Generated<string>;
  employee_profile_id: string;
  specializations: Generated<string[]>;
  consultation_modes: Generated<string[]>;
  accepts_new_patients: Generated<boolean>;
  is_supervisor: Generated<boolean>;
  requires_supervision: Generated<boolean>;
  supervisor_therapist_id: string | null;
  clinical_access_approval_method: string | null;
  clinical_access_approved_by: string | null;
  clinical_access_approved_at: Timestamp | null;
  clinical_access_revoked_at: Timestamp | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface TherapyPlanGoalsTable {
  id: Generated<string>;
  plan_id: string;
  description: string;
  parent_visible: Generated<boolean>;
  parent_description: string | null;
  status: Generated<string>;
  target_date: string | null;
  sort_order: Generated<number>;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface TherapyPlanRevisionsTable {
  id: GeneratedAlways<number>;
  plan_id: string;
  snapshot: Json;
  changed_by: string | null;
  reason: string | null;
  transaction_id: Generated<string>;
  created_at: Generated<Timestamp>;
}

export interface TherapyPlansTable {
  id: Generated<string>;
  patient_id: string;
  therapist_profile_id: string;
  service_id: string | null;
  title: string;
  parent_summary: string | null;
  internal_observations: string | null;
  status: Generated<string>;
  starts_on: string | null;
  review_on: string | null;
  ends_on: string | null;
  approved_by: string | null;
  approved_at: Timestamp | null;
  version: Generated<number>;
  created_by: string;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface TherapyTasksTable {
  id: Generated<string>;
  patient_id: string;
  plan_id: string | null;
  goal_id: string | null;
  therapist_profile_id: string;
  title: string;
  category: string;
  instructions: string;
  assignee: Generated<string>;
  frequency: string;
  recurrence_rule: string | null;
  starts_on: string;
  ends_on: string;
  due_time: Generated<string>;
  priority: Generated<string>;
  report_required: Generated<boolean>;
  review_required: Generated<boolean>;
  status: Generated<string>;
  assigned_at: Timestamp | null;
  completed_at: Timestamp | null;
  cancelled_at: Timestamp | null;
  cancellation_reason: string | null;
  version: Generated<number>;
  created_by: string;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface UserDevicesTable {
  id: Generated<string>;
  user_id: string;
  platform: string;
  fcm_token: string;
  app_version: string | null;
  locale: string | null;
  last_seen_at: Generated<Timestamp>;
  revoked_at: Timestamp | null;
  created_at: Generated<Timestamp>;
}

export interface UserRolesTable {
  id: Generated<string>;
  user_id: string;
  role_id: string;
  branch_id: string | null;
  granted_by: string | null;
  granted_at: Generated<Timestamp>;
}

export interface UsersTable {
  id: Generated<string>;
  auth_provider: Generated<string>;
  auth_subject: string;
  account_type: string;
  email: string;
  email_verified_at: Timestamp | null;
  phone_e164: string | null;
  phone_verified_at: Timestamp | null;
  full_name: string;
  preferred_language: Generated<string>;
  status: Generated<string>;
  mfa_enrolled_at: Timestamp | null;
  tokens_valid_after: Timestamp | null;
  last_seen_at: Timestamp | null;
  deactivated_at: Timestamp | null;
  deactivation_reason: string | null;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface WaitlistEntriesTable {
  id: Generated<string>;
  patient_id: string;
  service_id: string;
  therapist_profile_id: string | null;
  mode: string | null;
  preferred_weekdays: number[] | null;
  preferred_time_of_day: string | null;
  status: Generated<string>;
  offered_appointment_id: string | null;
  created_by: string;
  created_at: Generated<Timestamp>;
  updated_at: Generated<Timestamp>;
}

export interface DB {
  announcements: AnnouncementsTable;
  appointment_history: AppointmentHistoryTable;
  appointment_series: AppointmentSeriesTable;
  appointments: AppointmentsTable;
  attachments: AttachmentsTable;
  audit_logs: AuditLogsTable;
  availability: AvailabilityTable;
  availability_exceptions: AvailabilityExceptionsTable;
  branch_hours: BranchHoursTable;
  break_glass_sessions: BreakGlassSessionsTable;
  clinic_branches: ClinicBranchesTable;
  clinic_holidays: ClinicHolidaysTable;
  clinical_notes: ClinicalNotesTable;
  consent_documents: ConsentDocumentsTable;
  consent_records: ConsentRecordsTable;
  conversation_participants: ConversationParticipantsTable;
  conversations: ConversationsTable;
  employee_credentials: EmployeeCredentialsTable;
  employee_profile_changes: EmployeeProfileChangesTable;
  employee_profiles: EmployeeProfilesTable;
  employee_services: EmployeeServicesTable;
  escalations: EscalationsTable;
  guardian_relationships: GuardianRelationshipsTable;
  idempotency_keys: IdempotencyKeysTable;
  invitations: InvitationsTable;
  legal_holds: LegalHoldsTable;
  message_attachments: MessageAttachmentsTable;
  messages: MessagesTable;
  notification_preferences: NotificationPreferencesTable;
  notifications: NotificationsTable;
  parent_profiles: ParentProfilesTable;
  patient_profiles: PatientProfilesTable;
  patient_service_enrollments: PatientServiceEnrollmentsTable;
  permissions: PermissionsTable;
  privacy_requests: PrivacyRequestsTable;
  progress_reports: ProgressReportsTable;
  resources: ResourcesTable;
  role_permissions: RolePermissionsTable;
  roles: RolesTable;
  services: ServicesTable;
  system_settings: SystemSettingsTable;
  task_feedback: TaskFeedbackTable;
  task_occurrences: TaskOccurrencesTable;
  task_resources: TaskResourcesTable;
  task_submission_attachments: TaskSubmissionAttachmentsTable;
  task_submissions: TaskSubmissionsTable;
  therapist_assignments: TherapistAssignmentsTable;
  therapist_profiles: TherapistProfilesTable;
  therapy_plan_goals: TherapyPlanGoalsTable;
  therapy_plan_revisions: TherapyPlanRevisionsTable;
  therapy_plans: TherapyPlansTable;
  therapy_tasks: TherapyTasksTable;
  user_devices: UserDevicesTable;
  user_roles: UserRolesTable;
  users: UsersTable;
  waitlist_entries: WaitlistEntriesTable;
}
