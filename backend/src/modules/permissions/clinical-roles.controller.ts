import { Body, Controller, Delete, Param, ParseUUIDPipe, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiCreatedResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { RequirePermissions, RequireRecentSignIn } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { GrantRoleDto, UserRolesDto } from './roles.dto';
import { RolesService } from './roles.service';

/**
 * Clinical supervisor and clinical director roles, granted only by an active clinical director:
 * an admin can never create clinical authority (ADM-13, 05-permissions.md).
 */
@ApiTags('therapist')
@ApiBearerAuth('firebase')
@RequirePermissions('roles.grant_clinical')
@RequireRecentSignIn()
@Controller('therapist/staff')
export class ClinicalRolesController {
  constructor(private readonly roles: RolesService) {}

  @Post(':userId/clinical-roles')
  @ApiCreatedResponse({ type: UserRolesDto, description: 'The therapist’s roles after the change' })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  grant(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('userId', new ParseUUIDPipe()) userId: string,
    @Body() body: GrantRoleDto,
  ): Promise<UserRolesDto> {
    return this.roles.grant(user, origin, userId, body.roleKey, 'clinical');
  }

  @Delete(':userId/clinical-roles/:roleKey')
  @ApiOkResponse({ type: UserRolesDto, description: 'The therapist’s roles after the change' })
  @ApiProblemResponses(400, 401, 403, 404, 422)
  revoke(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('userId', new ParseUUIDPipe()) userId: string,
    @Param('roleKey') roleKey: string,
  ): Promise<UserRolesDto> {
    return this.roles.revoke(user, origin, userId, roleKey, 'clinical');
  }
}
