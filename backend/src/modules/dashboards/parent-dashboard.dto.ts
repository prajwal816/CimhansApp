import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsUUID } from 'class-validator';
import { OCCURRENCE_STATUSES, type OccurrenceStatus, ScheduledAppointmentDto } from './dashboard-common.dto';

export class ParentDashboardQueryDto {
  @ApiPropertyOptional({
    format: 'uuid',
    description:
      'The child to show; the first verified child when left out. Not the caller’s verified child → 404.',
  })
  @IsOptional()
  @IsUUID('all')
  readonly patientId?: string;
}

export const GUARDIAN_LINK_STATES = ['verified', 'pending'] as const;
export type GuardianLinkState = (typeof GUARDIAN_LINK_STATES)[number];

export class LinkedChildDto {
  @ApiProperty({ format: 'uuid' })
  readonly patientId!: string;

  @ApiProperty({ example: 'Sample Child One', description: 'The name the family registered' })
  readonly displayName!: string;

  @ApiProperty({
    enum: GUARDIAN_LINK_STATES,
    enumName: 'GuardianLinkState',
    description: 'pending: the clinic has not verified the relationship yet; nothing else is shown',
  })
  readonly linkStatus!: GuardianLinkState;
}

/**
 * How many of this week's activities are in each state. Counts only: never a percentage, score
 * or comparison (PRD §8). The three groups do not overlap.
 */
export class ActivityCountsDto {
  @ApiProperty({ type: String, format: 'date', example: '2026-12-21', description: 'Monday, clinic time' })
  readonly weekStart!: string;

  @ApiProperty({ type: String, format: 'date', example: '2026-12-27', description: 'Sunday, clinic time' })
  readonly weekEnd!: string;

  @ApiProperty({ type: 'integer', minimum: 0, description: 'Assigned, past due or asked to be done again' })
  readonly toDo!: number;

  @ApiProperty({ type: 'integer', minimum: 0, description: 'Submitted; the therapist has not responded yet' })
  readonly awaitingFeedback!: number;

  @ApiProperty({
    type: 'integer',
    minimum: 0,
    description: 'Reviewed by the therapist, or done where no review is needed',
  })
  readonly done!: number;
}

export class ParentAppointmentDto extends ScheduledAppointmentDto {
  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly therapistName!: string;
}

export class DueActivityDto {
  @ApiProperty({ format: 'uuid', description: 'The occurrence (one day’s activity)' })
  readonly occurrenceId!: string;

  @ApiProperty({ example: 'Sample picture naming practice' })
  readonly title!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly dueAt!: Date;

  @ApiProperty({ enum: OCCURRENCE_STATUSES, enumName: 'OccurrenceStatus' })
  readonly status!: OccurrenceStatus;
}

export const FEEDBACK_KINDS = [
  'acknowledgement',
  'revision_request',
  'clarification_request',
  'comment',
] as const;
export type FeedbackKind = (typeof FEEDBACK_KINDS)[number];

export class ActivityFeedbackDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: FEEDBACK_KINDS, enumName: 'FeedbackKind' })
  readonly kind!: FeedbackKind;

  @ApiProperty({
    type: String,
    nullable: true,
    description: 'The therapist’s words; may be empty for an acknowledgement',
  })
  readonly body!: string | null;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly createdAt!: Date;

  @ApiProperty({ example: 'Sample picture naming practice' })
  readonly activityTitle!: string;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly authorName!: string;
}

/** A therapist currently assigned to the child. Never their personal contact details (COM-08). */
export class CareTeamMemberDto {
  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly name!: string;

  @ApiProperty({ example: 'Speech-Language Pathologist' })
  readonly designation!: string;

  @ApiProperty({ type: String, nullable: true, example: 'Speech and Language Therapy' })
  readonly serviceName!: string | null;
}

export class ChildSummaryDto {
  @ApiProperty({ format: 'uuid' })
  readonly patientId!: string;

  @ApiProperty({ example: 'Sample Child One' })
  readonly displayName!: string;

  @ApiProperty({ type: ActivityCountsDto })
  readonly activities!: ActivityCountsDto;

  @ApiProperty({
    type: ParentAppointmentDto,
    nullable: true,
    description: 'The next confirmed appointment or open request, or the one under way',
  })
  readonly nextAppointment!: ParentAppointmentDto | null;

  @ApiProperty({ type: [DueActivityDto], description: 'Activities due today (clinic date), in due order' })
  readonly dueToday!: DueActivityDto[];

  @ApiProperty({ type: [ActivityFeedbackDto], description: 'The latest three, newest first' })
  readonly recentFeedback!: ActivityFeedbackDto[];

  @ApiProperty({ type: [CareTeamMemberDto] })
  readonly careTeam!: CareTeamMemberDto[];
}

/** The parent home (PAR-01, PAR-02): the family's children and one verified child's week. */
export class ParentDashboardDto {
  @ApiProperty({
    type: [LinkedChildDto],
    description: 'Verified and pending links of the caller, oldest first',
  })
  readonly children!: LinkedChildDto[];

  @ApiProperty({
    type: ChildSummaryDto,
    nullable: true,
    description: 'The selected verified child; null when the caller has none',
  })
  readonly selected!: ChildSummaryDto | null;
}
