import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiCreatedResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { RequirePermissions, RequireRecentSignIn } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { GrantRoleDto, RoleListDto, UserRolesDto } from './roles.dto';
import { RolesService } from './roles.service';

/** Roles and who holds them; granting the roles an admin may grant (ADM-13). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin')
export class AdminRolesController {
  constructor(private readonly roles: RolesService) {}

  @Get('roles')
  @RequirePermissions('roles.view')
  @ApiOkResponse({ type: RoleListDto })
  @ApiProblemResponses(401, 403)
  async list(): Promise<RoleListDto> {
    return { items: await this.roles.list() };
  }

  @Post('users/:userId/roles')
  @RequirePermissions('roles.manage')
  @RequireRecentSignIn()
  @ApiCreatedResponse({ type: UserRolesDto, description: 'The account’s roles after the change' })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  grant(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('userId', new ParseUUIDPipe()) userId: string,
    @Body() body: GrantRoleDto,
  ): Promise<UserRolesDto> {
    return this.roles.grant(user, origin, userId, body.roleKey, 'admin');
  }

  @Delete('users/:userId/roles/:roleKey')
  @RequirePermissions('roles.manage')
  @RequireRecentSignIn()
  @ApiOkResponse({ type: UserRolesDto, description: 'The account’s roles after the change' })
  @ApiProblemResponses(400, 401, 403, 404, 422)
  revoke(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('userId', new ParseUUIDPipe()) userId: string,
    @Param('roleKey') roleKey: string,
  ): Promise<UserRolesDto> {
    return this.roles.revoke(user, origin, userId, roleKey, 'admin');
  }
}
