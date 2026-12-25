import {
  Body,
  Controller,
  Get,
  Headers,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  Res,
} from '@nestjs/common';
import { ApiBearerAuth, ApiCreatedResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { type Response } from 'express';
import { RequirePermissions, RequireRecentSignIn } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { ApiIfMatch, expectedVersion, withEntityTag } from '../../core/http/if-match';
import { DeactivateAccountDto } from '../users/account-status.dto';
import { ChildrenService } from './children.service';
import {
  AddGuardianLinkDto,
  AdminPatientDto,
  AdminPatientPageDto,
  ChildCareTeamDto,
  ChildListDto,
  ChildListItemDto,
  ChildProfileDto,
  CreatePatientDto,
  GuardianLinkDetailDto,
  GuardianLinkDto,
  GuardianLinkListQueryDto,
  GuardianLinkPageDto,
  GuardianLinkReasonDto,
  ParentAccountDto,
  ParentListQueryDto,
  ParentPageDto,
  PatientListQueryDto,
  RegisterChildDto,
  UpdateGuardianLinkDto,
  UpdatePatientDto,
  VerifyGuardianLinkDto,
} from './families.dto';
import { GuardianLinksService } from './guardian-links.service';
import { ParentsService } from './parents.service';
import { type PatientAction, PatientsService } from './patients.service';

const uuid = () => new ParseUUIDPipe();

/** A parent's children (PAR-03, PAR-04, PAR-07). */
@ApiTags('parent')
@ApiBearerAuth('firebase')
@Controller('parent/children')
export class ParentChildrenController {
  constructor(private readonly children: ChildrenService) {}

  @Get()
  @RequirePermissions('children.view_own')
  @ApiOkResponse({ type: ChildListDto })
  @ApiProblemResponses(401, 403)
  list(@CurrentUser() user: AuthenticatedUser): Promise<ChildListDto> {
    return this.children.list(user);
  }

  @Post()
  @RequirePermissions('children.register')
  @ApiCreatedResponse({ type: ChildListItemDto, description: 'A prospective patient with a pending link' })
  @ApiProblemResponses(401, 403, 409, 422)
  register(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: RegisterChildDto,
  ): Promise<ChildListItemDto> {
    return this.children.register(user, origin, body);
  }

  @Get(':patientId')
  @RequirePermissions('children.view_own')
  @ApiOkResponse({ type: ChildProfileDto })
  @ApiProblemResponses(400, 401, 403, 404)
  profile(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('patientId', uuid()) patientId: string,
  ): Promise<ChildProfileDto> {
    return this.children.profile(user, origin, patientId);
  }

  @Get(':patientId/care-team')
  @RequirePermissions('children.view_own')
  @ApiOkResponse({ type: ChildCareTeamDto })
  @ApiProblemResponses(400, 401, 403, 404)
  careTeam(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('patientId', uuid()) patientId: string,
  ): Promise<ChildCareTeamDto> {
    return this.children.careTeam(user, origin, patientId);
  }
}

/** Administrative patient records (ADM-02). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/patients')
export class AdminPatientsController {
  constructor(private readonly patients: PatientsService) {}

  @Get()
  @RequirePermissions('patients.view_admin')
  @ApiOkResponse({ type: AdminPatientPageDto })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@Query() query: PatientListQueryDto): Promise<AdminPatientPageDto> {
    return this.patients.list(query);
  }

  @Post()
  @RequirePermissions('patients.manage')
  @ApiCreatedResponse({ type: AdminPatientDto, description: 'A prospective patient' })
  @ApiProblemResponses(401, 403, 422)
  async create(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: CreatePatientDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    return withEntityTag(response, await this.patients.create(user, origin, body));
  }

  @Get(':id')
  @RequirePermissions('patients.view_admin')
  @ApiOkResponse({ type: AdminPatientDto })
  @ApiProblemResponses(400, 401, 403, 404)
  async get(
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    return withEntityTag(response, await this.patients.get(id));
  }

  @Patch(':id')
  @RequirePermissions('patients.manage')
  @ApiIfMatch()
  @ApiOkResponse({ type: AdminPatientDto })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  async update(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Headers('if-match') ifMatch: string | undefined,
    @Body() body: UpdatePatientDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    const version = expectedVersion(ifMatch);
    return withEntityTag(response, await this.patients.update(user, origin, id, version, body));
  }

  @Post(':id/activate')
  @HttpCode(200)
  @RequirePermissions('patients.manage')
  @ApiOkResponse({ type: AdminPatientDto, description: 'Prospective → active; assigns the patient number' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  activate(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    return this.transition(user, origin, id, 'activate', response);
  }

  @Post(':id/hold')
  @HttpCode(200)
  @RequirePermissions('patients.manage')
  @ApiOkResponse({ type: AdminPatientDto, description: 'Active → on hold' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  hold(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    return this.transition(user, origin, id, 'hold', response);
  }

  @Post(':id/resume')
  @HttpCode(200)
  @RequirePermissions('patients.manage')
  @ApiOkResponse({ type: AdminPatientDto, description: 'On hold → active' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  resume(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    return this.transition(user, origin, id, 'resume', response);
  }

  @Post(':id/discharge')
  @HttpCode(200)
  @RequirePermissions('patients.manage')
  @ApiOkResponse({
    type: AdminPatientDto,
    description: 'Active or on hold → discharged; assignments must have ended',
  })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  discharge(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    return this.transition(user, origin, id, 'discharge', response);
  }

  @Post(':id/readmit')
  @HttpCode(200)
  @RequirePermissions('patients.manage')
  @ApiOkResponse({ type: AdminPatientDto, description: 'Discharged → active; keeps the patient number' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  readmit(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    return this.transition(user, origin, id, 'readmit', response);
  }

  @Post(':id/archive')
  @HttpCode(200)
  @RequirePermissions('patients.manage')
  @ApiOkResponse({ type: AdminPatientDto, description: 'Prospective or discharged → archived (final)' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  archive(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminPatientDto> {
    return this.transition(user, origin, id, 'archive', response);
  }

  @Post(':id/guardian-links')
  @RequirePermissions('guardians.verify')
  @ApiCreatedResponse({ type: GuardianLinkDto, description: 'A pending link to an existing parent account' })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  addGuardianLink(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: AddGuardianLinkDto,
  ): Promise<GuardianLinkDto> {
    return this.patients.addGuardianLink(user, origin, id, body);
  }

  private async transition(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    action: PatientAction,
    response: Response,
  ): Promise<AdminPatientDto> {
    return withEntityTag(response, await this.patients.transition(user, origin, id, action));
  }
}

/** The guardian verification queue and guardian capabilities (ADM-03). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/guardian-links')
export class AdminGuardianLinksController {
  constructor(private readonly links: GuardianLinksService) {}

  @Get()
  @RequirePermissions('guardians.verify')
  @ApiOkResponse({ type: GuardianLinkPageDto, description: 'Oldest first' })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@Query() query: GuardianLinkListQueryDto): Promise<GuardianLinkPageDto> {
    return this.links.list(query);
  }

  @Get(':id')
  @RequirePermissions('guardians.verify')
  @ApiOkResponse({ type: GuardianLinkDetailDto })
  @ApiProblemResponses(400, 401, 403, 404)
  async get(
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<GuardianLinkDetailDto> {
    return withEntityTag(response, await this.links.get(id));
  }

  @Patch(':id')
  @RequirePermissions('guardians.verify')
  @ApiIfMatch()
  @ApiOkResponse({ type: GuardianLinkDetailDto, description: 'Pending and verified links only' })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  async update(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Headers('if-match') ifMatch: string | undefined,
    @Body() body: UpdateGuardianLinkDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<GuardianLinkDetailDto> {
    const version = expectedVersion(ifMatch);
    return withEntityTag(response, await this.links.update(user, origin, id, version, body));
  }

  @Post(':id/verify')
  @HttpCode(200)
  @RequirePermissions('guardians.verify')
  @ApiOkResponse({ type: GuardianLinkDetailDto, description: 'Pending → verified, with method and note' })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  async verify(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: VerifyGuardianLinkDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<GuardianLinkDetailDto> {
    return withEntityTag(response, await this.links.verify(user, origin, id, body));
  }

  @Post(':id/reject')
  @HttpCode(200)
  @RequirePermissions('guardians.verify')
  @ApiOkResponse({ type: GuardianLinkDetailDto, description: 'Pending → rejected (final)' })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  async reject(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: GuardianLinkReasonDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<GuardianLinkDetailDto> {
    return withEntityTag(response, await this.links.reject(user, origin, id, body.reason));
  }

  @Post(':id/revoke')
  @HttpCode(200)
  @RequirePermissions('guardians.verify')
  @ApiOkResponse({
    type: GuardianLinkDetailDto,
    description: 'Verified → revoked (final); access ends at once',
  })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  async revoke(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: GuardianLinkReasonDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<GuardianLinkDetailDto> {
    return withEntityTag(response, await this.links.revoke(user, origin, id, body.reason));
  }
}

/** Parent accounts (ADM-03, PRD §7.7). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/parents')
export class AdminParentsController {
  constructor(private readonly parents: ParentsService) {}

  @Get()
  @RequirePermissions('parents.manage')
  @ApiOkResponse({ type: ParentPageDto })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@Query() query: ParentListQueryDto): Promise<ParentPageDto> {
    return this.parents.list(query);
  }

  @Get(':userId')
  @RequirePermissions('parents.manage')
  @ApiOkResponse({ type: ParentAccountDto })
  @ApiProblemResponses(400, 401, 403, 404)
  get(@Param('userId', uuid()) userId: string): Promise<ParentAccountDto> {
    return this.parents.get(userId);
  }

  @Post(':userId/suspend')
  @HttpCode(200)
  @RequirePermissions('parents.manage')
  @ApiOkResponse({
    type: ParentAccountDto,
    description: 'Active → suspended; refused from the next request on',
  })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  suspend(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('userId', uuid()) userId: string,
  ): Promise<ParentAccountDto> {
    return this.parents.changeStatus(user, origin, userId, 'suspend');
  }

  @Post(':userId/reactivate')
  @HttpCode(200)
  @RequirePermissions('parents.manage')
  @ApiOkResponse({ type: ParentAccountDto, description: 'Suspended → active' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  reactivate(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('userId', uuid()) userId: string,
  ): Promise<ParentAccountDto> {
    return this.parents.changeStatus(user, origin, userId, 'reactivate');
  }

  @Post(':userId/deactivate')
  @HttpCode(200)
  @RequirePermissions('parents.manage')
  @RequireRecentSignIn()
  @ApiOkResponse({ type: ParentAccountDto, description: 'Final; ends the account’s sessions' })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  deactivate(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('userId', uuid()) userId: string,
    @Body() body: DeactivateAccountDto,
  ): Promise<ParentAccountDto> {
    return this.parents.changeStatus(user, origin, userId, 'deactivate', body.reason);
  }
}
