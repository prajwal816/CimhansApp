import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type PermissionKey } from '../../core/auth/permissions';
import { DATABASE, type Database } from '../../core/database/database';
import { AppError } from '../../core/errors/problem-details';
import {
  type AdminAppointmentsDto,
  type AdminDashboardDto,
  type AdminEmployeeCountsDto,
  type AdminPatientCountsDto,
  type AdminQueueDto,
  type AdminQueueKind,
  type AdminTherapyActivityDto,
  type AppointmentDayDto,
} from './admin-dashboard.dto';
import { confirmedStatus, onClinicDates, WEEK_END, WEEK_START } from './sql';

const PATIENTS = `
  select count(*) filter (where status <> 'archived')::int as registered,
         count(*) filter (where status = 'active')::int as active,
         count(*) filter (where status = 'prospective')::int as prospective
    from patient_profiles`;

const EMPLOYEES = `
  select count(*) filter (where ep.employment_status = 'active')::int as active,
         count(*) filter (where ep.employment_status = 'on_leave')::int as on_leave,
         count(tp.id) filter (where ep.employment_status <> 'inactive'
                                and tp.clinical_access_approved_at is not null
                                and tp.clinical_access_revoked_at is null)::int as therapists_with_clinical_access
    from employee_profiles ep
    left join therapist_profiles tp on tp.employee_profile_id = ep.id`;

// "Confirmed" includes sessions that have since been attended, completed or missed; rescheduled
// ones are left out (the replacement counts) and requests are a queue of their own.
const APPOINTMENTS_TODAY = `
  select count(*) filter (where ${confirmedStatus('status')})::int as scheduled,
         count(*) filter (where status = 'completed')::int as completed,
         count(*) filter (where status = 'no_show')::int as no_show,
         count(*) filter (where status = 'cancelled')::int as cancelled
    from appointments
   where ${onClinicDates('starts_at', 'clinic_today()')}`;

const APPOINTMENTS_THIS_WEEK = `
  select count(*)::int as count
    from appointments
   where ${confirmedStatus('status')} and ${onClinicDates('starts_at', WEEK_START, WEEK_END)}`;

// Monday to Sunday, one row per day even without appointments: the whole week, never only the
// days the opening hours list, so the chart always adds up to the week's counts.
const APPOINTMENT_WEEK = `
  select d.day::date as date,
         count(a.id) filter (where ${confirmedStatus('a.status')})::int as confirmed,
         count(a.id) filter (where a.status = 'cancelled')::int as cancelled
    from generate_series(${WEEK_START}::timestamp, ${WEEK_END}::timestamp, interval '1 day') as d (day)
    left join appointments a on ${onClinicDates('a.starts_at', 'd.day::date')}
   group by d.day
   order by d.day`;

const PENDING_REQUESTS = `select count(*)::int as count from appointments where status = 'pending' and hold_expires_at > now()`;

const THERAPY_ACTIVITY = `
  select (select count(*) from therapy_tasks where status in ('assigned', 'in_progress'))::int as active_tasks,
         (select count(*) from task_occurrences where status = 'submitted')::int as awaiting_review,
         (select count(*) from task_occurrences where status = 'overdue')::int as overdue`;

/** Each queue with the permission that shows it and the query that counts it. */
const QUEUES: ReadonlyArray<{ kind: AdminQueueKind; permission: PermissionKey; count: string }> = [
  { kind: 'booking_requests', permission: 'appointments.manage_all', count: PENDING_REQUESTS },
  {
    kind: 'guardian_verifications',
    permission: 'guardians.verify',
    count: `select count(*)::int as count from guardian_relationships where verification_status = 'pending'`,
  },
  {
    // Clinical and safeguarding escalations go to the clinical director, never to admin accounts.
    kind: 'escalations',
    permission: 'escalations.handle_admin',
    count: `select count(*)::int as count from escalations
             where kind in ('administrative', 'technical') and status in ('open', 'acknowledged')`,
  },
  {
    kind: 'privacy_requests',
    permission: 'privacy_requests.manage',
    count: `select count(*)::int as count from privacy_requests where status in ('submitted', 'in_review')`,
  },
  {
    kind: 'invitations',
    permission: 'invitations.manage',
    count: `select count(*)::int as count from invitations
             where accepted_at is null and revoked_at is null and expires_at > now()`,
  },
];

/**
 * The admin clinic overview (ADM-01). Admin accounts only; what each section shows depends on the
 * caller's permissions, and all of it is counts: no names, no clinical content.
 */
@Injectable()
export class AdminDashboardService {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  async dashboard(user: AuthenticatedUser): Promise<AdminDashboardDto> {
    if (user.accountType !== 'admin') {
      throw new AppError(403, 'forbidden', 'You do not have permission to do this.');
    }
    const can = (permission: PermissionKey) => user.permissions.has(permission);
    const queues: AdminQueueDto[] = [];
    for (const queue of QUEUES) {
      if (can(queue.permission)) {
        queues.push({ kind: queue.kind, count: await this.count(queue.count) });
      }
    }
    return {
      patients: can('patients.view_admin') ? await this.patients() : null,
      employees: can('employees.manage') ? await this.employees() : null,
      appointments: can('appointments.manage_all') ? await this.appointments() : null,
      therapyActivity: can('tasks.view_aggregates') ? await this.therapyActivity() : null,
      queues,
    };
  }

  private async count(text: string): Promise<number> {
    return (await this.db.query<{ count: number }>(text)).rows[0]?.count ?? 0;
  }

  private async one<Row>(text: string): Promise<Row> {
    const row = (await this.db.query<Row>(text)).rows[0];
    if (!row) {
      throw new Error('an aggregate query returned no row');
    }
    return row;
  }

  private async patients(): Promise<AdminPatientCountsDto> {
    return this.one<AdminPatientCountsDto>(PATIENTS);
  }

  private async employees(): Promise<AdminEmployeeCountsDto> {
    const row = await this.one<{ active: number; on_leave: number; therapists_with_clinical_access: number }>(
      EMPLOYEES,
    );
    return {
      active: row.active,
      onLeave: row.on_leave,
      therapistsWithClinicalAccess: row.therapists_with_clinical_access,
    };
  }

  private async appointments(): Promise<AdminAppointmentsDto> {
    const today = await this.one<{
      scheduled: number;
      completed: number;
      no_show: number;
      cancelled: number;
    }>(APPOINTMENTS_TODAY);
    const week = (await this.db.query<AppointmentDayDto>(APPOINTMENT_WEEK)).rows.map((row) => ({
      date: row.date,
      confirmed: row.confirmed,
      cancelled: row.cancelled,
    }));
    return {
      today: {
        scheduled: today.scheduled,
        completed: today.completed,
        noShow: today.no_show,
        cancelled: today.cancelled,
      },
      thisWeek: await this.count(APPOINTMENTS_THIS_WEEK),
      pendingRequests: await this.count(PENDING_REQUESTS),
      week,
    };
  }

  private async therapyActivity(): Promise<AdminTherapyActivityDto> {
    const row = await this.one<{ active_tasks: number; awaiting_review: number; overdue: number }>(
      THERAPY_ACTIVITY,
    );
    return { activeTasks: row.active_tasks, awaitingReview: row.awaiting_review, overdue: row.overdue };
  }
}
