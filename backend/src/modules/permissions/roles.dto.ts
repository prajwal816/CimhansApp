import { ApiProperty } from '@nestjs/swagger';
import { IsString, Matches } from 'class-validator';
import { ACCOUNT_TYPES, type AccountType } from '../../core/auth/authenticated-user';
import { PERMISSIONS, type PermissionKey } from '../../core/auth/permissions';
import { ROLE_KEY } from '../accounts/invitations.dto';

export const USER_STATUSES = ['pending_verification', 'active', 'suspended', 'deactivated'] as const;
export type UserStatus = (typeof USER_STATUSES)[number];

export class RoleHolderDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ example: 'Sample Front Desk' })
  readonly fullName!: string;

  @ApiProperty({ enum: USER_STATUSES, enumName: 'UserStatus' })
  readonly status!: UserStatus;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly grantedAt!: Date;

  @ApiProperty({
    type: String,
    format: 'uuid',
    nullable: true,
    description: 'Null for system grants (bootstrap, parent registration)',
  })
  readonly grantedBy!: string | null;
}

export class RoleDto {
  @ApiProperty({ example: 'front_desk' })
  readonly key!: string;

  @ApiProperty({ example: 'Front desk' })
  readonly name!: string;

  @ApiProperty()
  readonly description!: string;

  @ApiProperty({ enum: ACCOUNT_TYPES, enumName: 'AccountType' })
  readonly accountType!: AccountType;

  @ApiProperty({ description: 'Granted and revoked only by an active clinical director' })
  readonly grantRequiresClinicalDirector!: boolean;

  @ApiProperty({ type: [String], enum: PERMISSIONS, enumName: 'PermissionKey' })
  readonly permissions!: PermissionKey[];

  @ApiProperty({ minimum: 0 })
  readonly holderCount!: number;

  @ApiProperty({
    type: [RoleHolderDto],
    description: 'Staff holding the role. Empty for the parent role, which every parent account holds.',
  })
  readonly holders!: RoleHolderDto[];
}

export class RoleListDto {
  @ApiProperty({ type: [RoleDto] })
  readonly items!: RoleDto[];
}

export class GrantRoleDto {
  @ApiProperty({ example: 'front_desk' })
  @IsString()
  @Matches(ROLE_KEY, { message: 'roleKey is not a valid role key' })
  readonly roleKey!: string;
}

export class UserRolesDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ type: [String], example: ['front_desk'] })
  readonly roles!: string[];
}
