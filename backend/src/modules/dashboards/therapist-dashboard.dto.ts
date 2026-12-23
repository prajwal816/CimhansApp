import { ApiProperty } from '@nestjs/swagger';
import { OCCURRENCE_STATUSES, type OccurrenceStatus, ScheduledAppointmentDto } from './dashboard-common.dto';

export const CLINICAL_ACCESS_STATES = ['approved', 'pending', 'revoked'] as const;
export type ClinicalAccessState = (typeof CLINICAL_ACCESS_STATES)[number];

export class AssignedPatientDto {
  @ApiProperty({ format: 'uuid' })
  readonly patientId!: string;

  @ApiProperty({ example: 'Sample Child One' })
  readonly displayName!: string;

  @ApiProperty({ type: String, nullable: true, example: 'CIM-2026-000001' })
  readonly patientNumber!: string | null;

  @ApiProperty({ type: [String], description: 'Services of the caller’s current assignments to the patient' })
  readonly services!: string[];
}

export class TherapistAppointmentDto extends ScheduledAppointmentDto {
  @ApiProperty({ format: 'uuid' })
  readonly patientId!: string;

  @ApiProperty({ example: 'Sample Child One' })
  readonly patientName!: string;
}

export class SubmittedActivityDto {
  @ApiProperty({ format: 'uuid', description: 'The occurrence (one day’s activity)' })
  readonly occurrenceId!: string;

  @ApiProperty({ example: 'Sample picture naming practice' })
  readonly title!: string;

  @ApiProperty({ format: 'uuid' })
  readonly patientId!: string;

  @ApiProperty({ example: 'Sample Child One' })
  readonly patientName!: string;

  @ApiProperty({ type: String, format: 'date-time', description: 'The latest submission' })
  readonly submittedAt!: Date;

  @ApiProperty({ enum: OCCURRENCE_STATUSES, enumName: 'OccurrenceStatus' })
  readonly status!: OccurrenceStatus;
}

/**
 * The therapist's "Today" (THR-01): only patients with a current assignment to the caller, and
 * only while the caller's clinical access is approved. Counts are counts of work items.
 */
export class TherapistDashboardDto {
  @ApiProperty({
    enum: CLINICAL_ACCESS_STATES,
    enumName: 'ClinicalAccessState',
    description: 'Patients appear only while it is approved (by the clinical director)',
  })
  readonly clinicalAccess!: ClinicalAccessState;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly assignedPatientCount!: number;

  @ApiProperty({ type: [AssignedPatientDto], description: 'By name; at most 100' })
  readonly assignedPatients!: AssignedPatientDto[];

  @ApiProperty({ type: [TherapistAppointmentDto], description: 'Today (clinic date), in time order' })
  readonly today!: TherapistAppointmentDto[];

  @ApiProperty({
    type: [TherapistAppointmentDto],
    description: 'Confirmed appointments and open requests of the next seven days after today; at most 10',
  })
  readonly upcoming!: TherapistAppointmentDto[];

  @ApiProperty({
    type: 'integer',
    minimum: 0,
    description: 'The caller’s activities that are assigned or in progress',
  })
  readonly activeTaskCount!: number;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly awaitingReviewCount!: number;

  @ApiProperty({
    type: [SubmittedActivityDto],
    description: 'Waiting for the caller’s review, oldest first; at most 5',
  })
  readonly awaitingReview!: SubmittedActivityDto[];

  @ApiProperty({
    type: [SubmittedActivityDto],
    description: 'The latest submissions on the caller’s activities; at most 5',
  })
  readonly recentSubmissions!: SubmittedActivityDto[];
}
