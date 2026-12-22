import { Body, Controller, Get, HttpCode, Patch, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import {
  AuthenticatedOnly,
  ConsentNotRequired,
  MfaNotRequired,
  RequirePermissions,
} from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type VerifiedIdentity } from '../../core/auth/identity';
import { CurrentIdentity, CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { AcceptConsentsDto } from '../consents/consents.dto';
import { MeDto, UpdateMeDto } from './users.dto';
import { UsersService } from './users.service';

/** The signed-in user's own account. Every route here works while consents are pending. */
@ApiTags('me')
@ApiBearerAuth('firebase')
@ConsentNotRequired()
@Controller('me')
export class MeController {
  constructor(private readonly users: UsersService) {}

  @Get()
  @AuthenticatedOnly()
  @MfaNotRequired()
  @ApiOkResponse({ type: MeDto })
  @ApiProblemResponses(401, 403)
  get(@CurrentUser() user: AuthenticatedUser): Promise<MeDto> {
    return this.users.meOf(user);
  }

  @Patch()
  @RequirePermissions('profile.manage_own')
  @ApiOkResponse({ type: MeDto })
  @ApiProblemResponses(401, 403, 422)
  update(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: UpdateMeDto,
  ): Promise<MeDto> {
    return this.users.update(user, origin, body);
  }

  @Post('consents')
  @HttpCode(200)
  @RequirePermissions('profile.manage_own')
  @ApiOkResponse({ type: MeDto, description: 'The account after recording the acceptance' })
  @ApiProblemResponses(401, 403, 409, 422)
  acceptConsents(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: AcceptConsentsDto,
  ): Promise<MeDto> {
    return this.users.acceptConsents(user, origin, body.consentDocumentIds);
  }

  @Post('sign-out-everywhere')
  @HttpCode(204)
  @AuthenticatedOnly()
  @MfaNotRequired()
  @ApiNoContentResponse({ description: 'Earlier sign-ins on every device no longer work' })
  @ApiProblemResponses(401, 403)
  signOutEverywhere(
    @CurrentUser() user: AuthenticatedUser,
    @CurrentIdentity() identity: VerifiedIdentity,
    @RequestOrigin() origin: AuditOrigin,
  ): Promise<void> {
    return this.users.signOutEverywhere(user, identity, origin);
  }
}
