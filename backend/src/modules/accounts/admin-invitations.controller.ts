import { Body, Controller, Get, HttpCode, Inject, Param, ParseUUIDPipe, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiCreatedResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { RequirePermissions, RequireRecentSignIn } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { DATABASE, type Database } from '../../core/database/database';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import {
  CreatedInvitationDto,
  CreateInvitationDto,
  InvitationDto,
  InvitationListQueryDto,
  InvitationPageDto,
} from './invitations.dto';
import { InvitationsService } from './invitations.service';

/** Staff invitations, managed by clinic and super admins (AUTH-03). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@RequirePermissions('invitations.manage')
@Controller('admin/invitations')
export class AdminInvitationsController {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly invitations: InvitationsService,
  ) {}

  @Post()
  @RequireRecentSignIn()
  @ApiCreatedResponse({ type: CreatedInvitationDto })
  @ApiProblemResponses(401, 403, 409, 422)
  create(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: CreateInvitationDto,
  ): Promise<CreatedInvitationDto> {
    return this.invitations.create(user, origin, body);
  }

  @Get()
  @ApiOkResponse({ type: InvitationPageDto, description: 'Newest first' })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@Query() query: InvitationListQueryDto): Promise<InvitationPageDto> {
    return this.invitations.list(this.db, query);
  }

  @Post(':invitationId/revoke')
  @HttpCode(200)
  @RequireRecentSignIn()
  @ApiOkResponse({ type: InvitationDto })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  revoke(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('invitationId', new ParseUUIDPipe()) invitationId: string,
  ): Promise<InvitationDto> {
    return this.invitations.revoke(user, origin, invitationId);
  }
}
