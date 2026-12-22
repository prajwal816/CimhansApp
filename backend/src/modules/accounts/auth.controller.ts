import { Body, Controller, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiCreatedResponse, ApiTags } from '@nestjs/swagger';
import { IdentityTokenOnly } from '../../core/auth/access.decorators';
import { type VerifiedIdentity } from '../../core/auth/identity';
import { CurrentIdentity, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { StrictRateLimit } from '../../core/http/rate-limit';
import { MeDto } from '../users/users.dto';
import { AcceptInvitationDto, RegisterParentDto } from './accounts.dto';
import { InvitationsService } from './invitations.service';
import { RegistrationService } from './registration.service';

/**
 * Creating an account for a signed-in identity that has none yet. These are the only routes with
 * the @IdentityTokenOnly() policy (test/e2e/routes.spec.ts).
 */
@ApiTags('auth')
@ApiBearerAuth('firebase')
@IdentityTokenOnly()
@StrictRateLimit()
@Controller('auth')
export class AuthController {
  constructor(
    private readonly registration: RegistrationService,
    private readonly invitations: InvitationsService,
  ) {}

  @Post('register-parent')
  @ApiCreatedResponse({ type: MeDto, description: 'The new parent account' })
  @ApiProblemResponses(401, 403, 409, 422, 503)
  registerParent(
    @CurrentIdentity() identity: VerifiedIdentity,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: RegisterParentDto,
  ): Promise<MeDto> {
    return this.registration.registerParent(identity, origin, body);
  }

  @Post('accept-invitation')
  @ApiCreatedResponse({ type: MeDto, description: 'The new staff account' })
  @ApiProblemResponses(401, 403, 404, 409, 422, 503)
  acceptInvitation(
    @CurrentIdentity() identity: VerifiedIdentity,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: AcceptInvitationDto,
  ): Promise<MeDto> {
    return this.invitations.accept(identity, origin, body);
  }
}
