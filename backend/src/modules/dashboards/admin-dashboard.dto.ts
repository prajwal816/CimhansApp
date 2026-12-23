import { ApiProperty } from '@nestjs/swagger';

/** Clinic-wide counts; every section is null unless the caller holds its permission. */
export class AdminPatientCountsDto {
  @ApiProperty({ type: 'integer', minimum: 0, description: 'Every patient record that is not archived' })
  readonly registered!: number;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly active!: number;

  @ApiProperty({
    type: 'integer',
    minimum: 0,
    description: 'Registered by a family, not yet activated by the clinic',
  })
  readonly prospective!: number;
}

export class AdminEmployeeCountsDto {
  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly active!: number;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly onLeave!: number;

  @ApiProperty({
    type: 'integer',
    minimum: 0,
    description: 'Therapists whose clinical access is approved and not revoked',
  })
  readonly therapistsWithClinicalAccess!: number;
}

export class AppointmentDayDto {
  @ApiProperty({ type: String, format: 'date', example: '2026-12-21' })
  readonly date!: string;

  @ApiProperty({
    type: 'integer',
    minimum: 0,
    description: 'Confirmed, including those since attended or missed',
  })
  readonly confirmed!: number;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly cancelled!: number;
}

export class AdminAppointmentTodayDto {
  @ApiProperty({
    type: 'integer',
    minimum: 0,
    description: 'Confirmed for today, including those already attended or missed',
  })
  readonly scheduled!: number;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly completed!: number;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly noShow!: number;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly cancelled!: number;
}

export class AdminAppointmentsDto {
  @ApiProperty({ type: AdminAppointmentTodayDto })
  readonly today!: AdminAppointmentTodayDto;

  @ApiProperty({ type: 'integer', minimum: 0, description: 'Confirmed this week, Monday to Sunday' })
  readonly thisWeek!: number;

  @ApiProperty({
    type: 'integer',
    minimum: 0,
    description: 'Requests waiting for confirmation, hold not lapsed',
  })
  readonly pendingRequests!: number;

  @ApiProperty({
    type: [AppointmentDayDto],
    description: 'Every day of this week, Monday to Sunday, for the chart',
  })
  readonly week!: AppointmentDayDto[];
}

export class AdminTherapyActivityDto {
  @ApiProperty({ type: 'integer', minimum: 0, description: 'Activities assigned or in progress' })
  readonly activeTasks!: number;

  @ApiProperty({ type: 'integer', minimum: 0, description: 'Submissions waiting for the therapist’s review' })
  readonly awaitingReview!: number;

  @ApiProperty({
    type: 'integer',
    minimum: 0,
    description: 'Occurrences past their due time without a submission',
  })
  readonly overdue!: number;
}

export const ADMIN_QUEUE_KINDS = [
  'booking_requests',
  'guardian_verifications',
  'escalations',
  'privacy_requests',
  'invitations',
] as const;
export type AdminQueueKind = (typeof ADMIN_QUEUE_KINDS)[number];

export class AdminQueueDto {
  @ApiProperty({ enum: ADMIN_QUEUE_KINDS, enumName: 'AdminQueueKind' })
  readonly kind!: AdminQueueKind;

  @ApiProperty({ type: 'integer', minimum: 0 })
  readonly count!: number;
}

/**
 * The admin clinic overview (ADM-01): counts only, never a patient's name or clinical content.
 * Each section needs its own permission (docs/05-permissions.md), so every admin role sees the
 * part of the clinic it works with.
 */
export class AdminDashboardDto {
  @ApiProperty({ type: AdminPatientCountsDto, nullable: true, description: 'patients.view_admin' })
  readonly patients!: AdminPatientCountsDto | null;

  @ApiProperty({ type: AdminEmployeeCountsDto, nullable: true, description: 'employees.manage' })
  readonly employees!: AdminEmployeeCountsDto | null;

  @ApiProperty({ type: AdminAppointmentsDto, nullable: true, description: 'appointments.manage_all' })
  readonly appointments!: AdminAppointmentsDto | null;

  @ApiProperty({ type: AdminTherapyActivityDto, nullable: true, description: 'tasks.view_aggregates' })
  readonly therapyActivity!: AdminTherapyActivityDto | null;

  @ApiProperty({
    type: [AdminQueueDto],
    description:
      'Work waiting for action, each kind by its permission: booking requests (appointments.manage_all), ' +
      'guardian verifications (guardians.verify), administrative and technical escalations ' +
      '(escalations.handle_admin), privacy requests (privacy_requests.manage), open invitations ' +
      '(invitations.manage)',
  })
  readonly queues!: AdminQueueDto[];
}
