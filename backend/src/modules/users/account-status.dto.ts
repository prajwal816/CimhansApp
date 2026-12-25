import { ApiProperty } from '@nestjs/swagger';
import { IsString, Length } from 'class-validator';
import { Trim } from '../../core/http/dto-helpers';
import { USER_STATUSES, type UserStatus } from '../permissions/roles.dto';

/** Why an account is deactivated: kept with the account for the clinic, never shown to its holder. */
export class DeactivateAccountDto {
  @ApiProperty({ minLength: 5, maxLength: 500, example: 'Sample: left the clinic.' })
  @Trim()
  @IsString()
  @Length(5, 500)
  readonly reason!: string;
}

export class AccountStatusDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ enum: USER_STATUSES, enumName: 'UserStatus' })
  readonly status!: UserStatus;
}
