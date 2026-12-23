import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { DATABASE, type Database } from '../../core/database/database';
import { type ConsultationMode } from '../clinic/clinic.dto';
import { type AppointmentStatus, type OccurrenceStatus } from './dashboard-common.dto';
import {
  type ClinicalAccessState,
  type SubmittedActivityDto,
  type TherapistAppointmentDto,
  type TherapistDashboardDto,
} from './therapist-dashboard.dto';
import { DISPLAY_NAME, onClinicDates } from './sql';

const ACCESS = `
  select case
           when tp.clinical_access_revoked_at is not null then 'revoked'
           when tp.clinical_access_approved_at is not null then 'approved'
           else 'pending'
         end as state
    from therapist_profiles tp
    join employee_profiles ep on ep.id = tp.employee_profile_id
   where ep.user_id = $1`;

// Every query below keeps to patients the caller may see: has_active_assignment (migration 0004)
// checks the account, the approved clinical access and a current assignment.
const PATIENTS = `
  select p.id as patient_id, ${DISPLAY_NAME} as display_name, p.patient_number,
         coalesce(array_agg(distinct s.name order by s.name) filter (where s.name is not null), '{}') as services
    from therapist_assignments ta
    join therapist_profiles tp on tp.id = ta.therapist_profile_id
    join employee_profiles ep on ep.id = tp.employee_profile_id
    join patient_profiles p on p.id = ta.patient_id
    left join services s on s.id = ta.service_id
   where ep.user_id = $1
     and ta.status = 'active'
     and ta.starts_on <= clinic_today()
     and (ta.ends_on is null or ta.ends_on >= clinic_today())
     and has_active_assignment($1, p.id)
   group by p.id
   order by display_name, p.id`;

const APPOINTMENTS = `
  select a.id, a.starts_at, a.ends_at, a.status, a.mode, s.name as service_name,
         p.id as patient_id, ${DISPLAY_NAME} as patient_name
    from appointments a
    join therapist_profiles tp on tp.id = a.therapist_profile_id
    join employee_profiles ep on ep.id = tp.employee_profile_id
    join services s on s.id = a.service_id
    join patient_profiles p on p.id = a.patient_id
   where ep.user_id = $1
     and has_active_assignment($1, a.patient_id)`;

// Today's schedule keeps cancelled sessions (the slot is free) but not rescheduled ones (the
// replacement is listed in their place).
const TODAY = `${APPOINTMENTS}
     and ${onClinicDates('a.starts_at', 'clinic_today()')}
     and a.status <> 'rescheduled'
   order by a.starts_at, a.id`;

const UPCOMING = `${APPOINTMENTS}
     and ${onClinicDates('a.starts_at', 'clinic_today() + 1', 'clinic_today() + 7')}
     and (a.status = 'confirmed' or (a.status = 'pending' and a.hold_expires_at > now()))
   order by a.starts_at, a.id
   limit 10`;

const ACTIVE_TASKS = `
  select count(*)::int as count
    from therapy_tasks t
    join therapist_profiles tp on tp.id = t.therapist_profile_id
    join employee_profiles ep on ep.id = tp.employee_profile_id
   where ep.user_id = $1
     and t.status in ('assigned', 'in_progress')
     and has_active_assignment($1, t.patient_id)`;

// Occurrences of the caller's own activities that have a submission, with the latest one.
const SUBMITTED = `
  select o.id as occurrence_id, t.title, p.id as patient_id, ${DISPLAY_NAME} as patient_name,
         latest.created_at as submitted_at, o.status
    from therapy_tasks t
    join therapist_profiles tp on tp.id = t.therapist_profile_id
    join employee_profiles ep on ep.id = tp.employee_profile_id
    join patient_profiles p on p.id = t.patient_id
    join task_occurrences o on o.task_id = t.id
    join lateral (select ts.created_at from task_submissions ts
                   where ts.occurrence_id = o.id order by ts.created_at desc, ts.id desc limit 1) latest on true
   where ep.user_id = $1
     and has_active_assignment($1, t.patient_id)`;

const AWAITING_REVIEW_COUNT = `select count(*)::int as count from (${SUBMITTED} and o.status = 'submitted') awaiting`;

const AWAITING_REVIEW = `${SUBMITTED}
     and o.status = 'submitted'
   order by latest.created_at, o.id
   limit 5`;

const RECENT_SUBMISSIONS = `${SUBMITTED}
   order by latest.created_at desc, o.id desc
   limit 5`;

interface PatientRow {
  patient_id: string;
  display_name: string;
  patient_number: string | null;
  services: string[];
}

interface AppointmentRow {
  id: string;
  starts_at: Date;
  ends_at: Date;
  status: AppointmentStatus;
  mode: ConsultationMode;
  service_name: string;
  patient_id: string;
  patient_name: string;
}

interface SubmittedRow {
  occurrence_id: string;
  title: string;
  patient_id: string;
  patient_name: string;
  submitted_at: Date;
  status: OccurrenceStatus;
}

const MAX_PATIENTS = 100;

const toAppointment = (row: AppointmentRow): TherapistAppointmentDto => ({
  id: row.id,
  startsAt: row.starts_at,
  endsAt: row.ends_at,
  status: row.status,
  mode: row.mode,
  serviceName: row.service_name,
  patientId: row.patient_id,
  patientName: row.patient_name,
});

const toSubmitted = (row: SubmittedRow): SubmittedActivityDto => ({
  occurrenceId: row.occurrence_id,
  title: row.title,
  patientId: row.patient_id,
  patientName: row.patient_name,
  submittedAt: row.submitted_at,
  status: row.status,
});

/** The therapist's "Today" (THR-01), from the caller's own assignments and activities only. */
@Injectable()
export class TherapistDashboardService {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  async dashboard(user: AuthenticatedUser): Promise<TherapistDashboardDto> {
    const id = [user.id];
    const access =
      (await this.db.query<{ state: ClinicalAccessState }>(ACCESS, id)).rows[0]?.state ?? 'pending';
    const patients = (await this.db.query<PatientRow>(PATIENTS, id)).rows;
    const count = async (text: string) =>
      (await this.db.query<{ count: number }>(text, id)).rows[0]?.count ?? 0;
    return {
      clinicalAccess: access,
      assignedPatientCount: patients.length,
      assignedPatients: patients.slice(0, MAX_PATIENTS).map((row) => ({
        patientId: row.patient_id,
        displayName: row.display_name,
        patientNumber: row.patient_number,
        services: row.services,
      })),
      today: (await this.db.query<AppointmentRow>(TODAY, id)).rows.map(toAppointment),
      upcoming: (await this.db.query<AppointmentRow>(UPCOMING, id)).rows.map(toAppointment),
      activeTaskCount: await count(ACTIVE_TASKS),
      awaitingReviewCount: await count(AWAITING_REVIEW_COUNT),
      awaitingReview: (await this.db.query<SubmittedRow>(AWAITING_REVIEW, id)).rows.map(toSubmitted),
      recentSubmissions: (await this.db.query<SubmittedRow>(RECENT_SUBMISSIONS, id)).rows.map(toSubmitted),
    };
  }
}
