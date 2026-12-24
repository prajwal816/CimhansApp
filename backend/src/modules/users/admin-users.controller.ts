import { Body, Controller, HttpCode, Param, ParseUUIDPipe, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { RequirePermissions, RequireRecentSignIn } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { AccountStatusDto, DeactivateAccountDto } from './account-status.dto';
import { AccountStatusService } from './account-status.service';

/** Security administration of staff accounts (users.manage_security, super admin). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/users')
export class AdminUsersController {
  constructor(private readonly accounts: AccountStatusService) {}

  @Post(':userId/deactivate')
  @HttpCode(200)
  @RequirePermissions('users.manage_security')
  @RequireRecentSignIn()
  @ApiOkResponse({ type: AccountStatusDto })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  deactivate(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('userId', new ParseUUIDPipe()) userId: string,
    @Body() body: DeactivateAccountDto,
  ): Promise<AccountStatusDto> {
    return this.accounts.deactivateStaff(user, origin, userId, body.reason);
  }
}
