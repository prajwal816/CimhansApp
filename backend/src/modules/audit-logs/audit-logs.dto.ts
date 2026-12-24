import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, IsUUID, Matches, Max, MaxLength, Min } from 'class-validator';
import { type AuditOutcome } from '../../core/audit/audit.service';
import { ACCOUNT_TYPES, type AccountType } from '../../core/auth/authenticated-user';
import { IsCalendarDate } from '../../core/http/dto-helpers';

export const AUDIT_OUTCOMES = ['success', 'denied', 'error'] as const satisfies readonly AuditOutcome[];

/**
 * Event categories by the domain part of the action (domain.verb). An action whose domain is
 * not listed has no category; it is still found by its action or without a category filter.
 */
export const AUDIT_CATEGORY_DOMAINS = {
  staff: ['employee', 'credential', 'directory', 'profile_change', 'invitation'],
  accounts: ['user', 'account', 'consent', 'privacy_request'],
  access: ['role', 'clinical_access'],
  patients: ['patient', 'child', 'guardian_link', 'care_team', 'parent_dashboard'],
  allocation: ['assignment'],
  clinic: ['service', 'settings', 'branch', 'branch_hours', 'holiday'],
  audit: ['audit'],
} as const satisfies Record<string, readonly string[]>;

export type AuditCategory = keyof typeof AUDIT_CATEGORY_DOMAINS;
export const AUDIT_CATEGORIES = Object.keys(AUDIT_CATEGORY_DOMAINS) as AuditCategory[];

export function categoryOf(action: string): AuditCategory | null {
  const domain = action.split('.', 1)[0]!;
  return (
    AUDIT_CATEGORIES.find((category) =>
      (AUDIT_CATEGORY_DOMAINS[category] as readonly string[]).includes(domain),
    ) ?? null
  );
}

/** The filters of a search, and of an export. */
export class AuditLogFilterDto {
  @ApiPropertyOptional({ format: 'uuid', description: 'The user who acted' })
  @IsOptional()
  @IsUUID()
  readonly actorUserId?: string;

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  readonly patientId?: string;

  @ApiPropertyOptional({ example: 'guardian_link.verify' })
  @IsOptional()
  @MaxLength(80)
  @Matches(/^[a-z_]+\.[a-z_]+$/, { message: 'action must look like domain.verb' })
  readonly action?: string;

  @ApiPropertyOptional({ enum: AUDIT_CATEGORIES, enumName: 'AuditCategory' })
  @IsOptional()
  @IsIn(AUDIT_CATEGORIES)
  readonly category?: AuditCategory;

  @ApiPropertyOptional({ enum: AUDIT_OUTCOMES, enumName: 'AuditOutcome' })
  @IsOptional()
  @IsIn(AUDIT_OUTCOMES)
  readonly outcome?: AuditOutcome;

  @ApiPropertyOptional({ type: String, format: 'date', description: 'From this clinic date' })
  @IsOptional()
  @IsCalendarDate()
  readonly from?: string;

  @ApiPropertyOptional({ type: String, format: 'date', description: 'To this clinic date, inclusive' })
  @IsOptional()
  @IsCalendarDate()
  readonly to?: string;
}

export class AuditLogQueryDto extends AuditLogFilterDto {
  @ApiPropertyOptional({ minimum: 1, maximum: 100, default: 50 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  readonly limit?: number;

  @ApiPropertyOptional({ description: 'nextCursor of the previous page' })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  readonly cursor?: string;
}

export class AuditActorDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ enum: ACCOUNT_TYPES, enumName: 'AccountType' })
  readonly accountType!: AccountType;

  @ApiProperty({ type: String, nullable: true, description: 'Staff accounts only; null for parents' })
  readonly name!: string | null;
}

/** One recorded detail: ids, keys, states and counts only (audit_logs.details). */
export class AuditDetailDto {
  @ApiProperty({ example: 'from' })
  readonly key!: string;

  @ApiProperty({ example: 'pending' })
  readonly value!: string;
}

export class AuditLogEntryDto {
  @ApiProperty({ example: '1042', description: 'Sequence number' })
  readonly id!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly occurredAt!: Date;

  @ApiProperty({
    type: AuditActorDto,
    nullable: true,
    description: 'Null for system actions and anonymous requests',
  })
  readonly actor!: AuditActorDto | null;

  @ApiProperty({ example: 'guardian_link.verify' })
  readonly action!: string;

  @ApiProperty({ enum: AUDIT_CATEGORIES, enumName: 'AuditCategory', nullable: true })
  readonly category!: AuditCategory | null;

  @ApiProperty({ enum: AUDIT_OUTCOMES, enumName: 'AuditOutcome' })
  readonly outcome!: AuditOutcome;

  @ApiProperty({ type: String, nullable: true })
  readonly entityType!: string | null;

  @ApiProperty({ type: String, nullable: true, format: 'uuid' })
  readonly entityId!: string | null;

  @ApiProperty({ type: String, nullable: true, format: 'uuid' })
  readonly patientId!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly requestId!: string | null;

  @ApiProperty({ type: String, nullable: true, description: 'Shown here, never exported' })
  readonly ipAddress!: string | null;

  @ApiProperty({ type: [AuditDetailDto] })
  readonly details!: AuditDetailDto[];
}

export class AuditLogPageDto {
  @ApiProperty({ type: [AuditLogEntryDto] })
  readonly items!: AuditLogEntryDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}
