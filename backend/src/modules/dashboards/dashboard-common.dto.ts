import { ApiProperty } from '@nestjs/swagger';
import { CONSULTATION_MODES, type ConsultationMode } from '../clinic/clinic.dto';

/** appointments.status (PRD §7.1). */
export const APPOINTMENT_STATUSES = [
  'pending',
  'confirmed',
  'checked_in',
  'in_progress',
  'completed',
  'rescheduled',
  'cancelled',
  'no_show',
] as const;
export type AppointmentStatus = (typeof APPOINTMENT_STATUSES)[number];

/** task_occurrences.status (PRD §7.2). */
export const OCCURRENCE_STATUSES = [
  'assigned',
  'submitted',
  'reviewed',
  'needs_revision',
  'completed',
  'overdue',
  'cancelled',
] as const;
export type OccurrenceStatus = (typeof OCCURRENCE_STATUSES)[number];

/** An appointment as one person's schedule shows it: when, what, how. */
export class ScheduledAppointmentDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly startsAt!: Date;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly endsAt!: Date;

  @ApiProperty({ enum: APPOINTMENT_STATUSES, enumName: 'AppointmentStatus' })
  readonly status!: AppointmentStatus;

  @ApiProperty({ enum: CONSULTATION_MODES, enumName: 'ConsultationMode' })
  readonly mode!: ConsultationMode;

  @ApiProperty({ example: 'Speech and Language Therapy' })
  readonly serviceName!: string;
}
