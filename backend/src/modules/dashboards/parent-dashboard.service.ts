import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { PatientAccessService } from '../../core/auth/patient-access.service';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { DATABASE, type Database } from '../../core/database/database';
import { type ConsultationMode } from '../clinic/clinic.dto';
import { type AppointmentStatus, type OccurrenceStatus } from './dashboard-common.dto';
import {
  type ActivityCountsDto,
  type ActivityFeedbackDto,
  type CareTeamMemberDto,
  type ChildSummaryDto,
  type DueActivityDto,
  type FeedbackKind,
  type GuardianLinkState,
  type LinkedChildDto,
  type ParentAppointmentDto,
  type ParentDashboardDto,
} from './parent-dashboard.dto';
import { DISPLAY_NAME, onClinicDates, WEEK_END, WEEK_START } from './sql';

// The caller's children: verified links that are valid today, and the registrations the parent
// made that wait for verification (a link the clinic added appears once verified, M04 decision 10).
// Rejected, revoked and expired links are not shown here.
const CHILDREN = `
  select p.id as patient_id, ${DISPLAY_NAME} as display_name,
         case when is_verified_guardian($1, p.id) then 'verified' else 'pending' end as link_status
    from guardian_relationships gr
    join parent_profiles pp on pp.id = gr.parent_profile_id
    join patient_profiles p on p.id = gr.patient_id
   where pp.user_id = $1
     and ((gr.verification_status = 'pending' and p.registered_by_user_id = $1) or is_verified_guardian($1, p.id))
   order by gr.created_at, gr.id`;

// This week's occurrences of the child's activities, by state (PRD §7.2), Monday to Sunday. An
// aggregate without grouping: always one row, with zeros when there is nothing this week.
const ACTIVITY_COUNTS = `
  select ${WEEK_START} as week_start, ${WEEK_END} as week_end,
         count(o.id) filter (where o.status in ('assigned', 'overdue', 'needs_revision'))::int as to_do,
         count(o.id) filter (where o.status = 'submitted')::int as awaiting_feedback,
         count(o.id) filter (where o.status in ('reviewed', 'completed'))::int as done
    from therapy_tasks t
    join task_occurrences o on o.task_id = t.id
   where t.patient_id = $1
     and ${onClinicDates('o.due_at', WEEK_START, WEEK_END)}`;

// The session under way or the next one: confirmed, or a request whose hold has not lapsed.
const NEXT_APPOINTMENT = `
  select a.id, a.starts_at, a.ends_at, a.status, a.mode, s.name as service_name, ep.full_name as therapist_name
    from appointments a
    join services s on s.id = a.service_id
    join therapist_profiles tp on tp.id = a.therapist_profile_id
    join employee_profiles ep on ep.id = tp.employee_profile_id
   where a.patient_id = $1
     and a.ends_at > now()
     and (a.status in ('confirmed', 'checked_in', 'in_progress')
          or (a.status = 'pending' and a.hold_expires_at > now()))
   order by a.starts_at, a.id
   limit 1`;

const DUE_TODAY = `
  select o.id as occurrence_id, t.title, o.due_at, o.status
    from therapy_tasks t
    join task_occurrences o on o.task_id = t.id
   where t.patient_id = $1
     and o.status <> 'cancelled'
     and ${onClinicDates('o.due_at', 'clinic_today()')}
   order by o.due_at, t.title, o.id
   limit 20`;

const RECENT_FEEDBACK = `
  select f.id, f.kind, f.body, f.created_at, t.title as activity_title, u.full_name as author_name
    from task_feedback f
    join task_occurrences o on o.id = f.occurrence_id
    join therapy_tasks t on t.id = o.task_id
    join users u on u.id = f.author_user_id
   where t.patient_id = $1
   order by f.created_at desc, f.id desc
   limit 3`;

// Current assignments of therapists still employed; name, designation and service only.
const CARE_TEAM = `
  select ep.full_name as name, ep.designation, s.name as service_name
    from therapist_assignments ta
    join therapist_profiles tp on tp.id = ta.therapist_profile_id
    join employee_profiles ep on ep.id = tp.employee_profile_id
    left join services s on s.id = ta.service_id
   where ta.patient_id = $1
     and ta.status = 'active'
     and ta.starts_on <= clinic_today()
     and (ta.ends_on is null or ta.ends_on >= clinic_today())
     and ep.employment_status <> 'inactive'
   order by ta.assignment_role, ep.full_name, ta.id`;

interface ChildRow {
  patient_id: string;
  display_name: string;
  link_status: GuardianLinkState;
}

interface CountsRow {
  week_start: string;
  week_end: string;
  to_do: number;
  awaiting_feedback: number;
  done: number;
}

interface AppointmentRow {
  id: string;
  starts_at: Date;
  ends_at: Date;
  status: AppointmentStatus;
  mode: ConsultationMode;
  service_name: string;
  therapist_name: string;
}

interface DueRow {
  occurrence_id: string;
  title: string;
  due_at: Date;
  status: OccurrenceStatus;
}

interface FeedbackRow {
  id: string;
  kind: FeedbackKind;
  body: string | null;
  created_at: Date;
  activity_title: string;
  author_name: string;
}

interface CareTeamRow {
  name: string;
  designation: string;
  service_name: string | null;
}

/**
 * The parent home (PAR-01, PAR-02). Shows one verified child at a time, so two children's
 * information is never mixed; another family's child is refused like one that does not exist
 * (404, audited). Activity counts are counts of activities, never a measure of progress.
 */
@Injectable()
export class ParentDashboardService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly patientAccess: PatientAccessService,
  ) {}

  async dashboard(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    patientId?: string,
  ): Promise<ParentDashboardDto> {
    if (patientId !== undefined) {
      await this.patientAccess.requireGuardian(user, origin, patientId, 'parent_dashboard.view');
    }
    const { rows } = await this.db.query<ChildRow>(CHILDREN, [user.id]);
    const children: LinkedChildDto[] = rows.map((row) => ({
      patientId: row.patient_id,
      displayName: row.display_name,
      linkStatus: row.link_status,
    }));
    const selected =
      patientId === undefined
        ? children.find((child) => child.linkStatus === 'verified')
        : children.find((child) => child.patientId === patientId);
    return { children, selected: selected ? await this.summary(selected) : null };
  }

  private async summary(child: LinkedChildDto): Promise<ChildSummaryDto> {
    const id = [child.patientId];
    const counts = (await this.db.query<CountsRow>(ACTIVITY_COUNTS, id)).rows[0];
    if (!counts) {
      throw new Error('the activity count query returned no row');
    }
    const activities: ActivityCountsDto = {
      weekStart: counts.week_start,
      weekEnd: counts.week_end,
      toDo: counts.to_do,
      awaitingFeedback: counts.awaiting_feedback,
      done: counts.done,
    };
    const next = (await this.db.query<AppointmentRow>(NEXT_APPOINTMENT, id)).rows[0];
    const nextAppointment: ParentAppointmentDto | null = next
      ? {
          id: next.id,
          startsAt: next.starts_at,
          endsAt: next.ends_at,
          status: next.status,
          mode: next.mode,
          serviceName: next.service_name,
          therapistName: next.therapist_name,
        }
      : null;
    const dueToday: DueActivityDto[] = (await this.db.query<DueRow>(DUE_TODAY, id)).rows.map((row) => ({
      occurrenceId: row.occurrence_id,
      title: row.title,
      dueAt: row.due_at,
      status: row.status,
    }));
    const recentFeedback: ActivityFeedbackDto[] = (
      await this.db.query<FeedbackRow>(RECENT_FEEDBACK, id)
    ).rows.map((row) => ({
      id: row.id,
      kind: row.kind,
      body: row.body,
      createdAt: row.created_at,
      activityTitle: row.activity_title,
      authorName: row.author_name,
    }));
    const careTeam: CareTeamMemberDto[] = (await this.db.query<CareTeamRow>(CARE_TEAM, id)).rows.map(
      (row) => ({
        name: row.name,
        designation: row.designation,
        serviceName: row.service_name,
      }),
    );
    return {
      patientId: child.patientId,
      displayName: child.displayName,
      activities,
      nextAppointment,
      dueToday,
      recentFeedback,
      careTeam,
    };
  }
}
