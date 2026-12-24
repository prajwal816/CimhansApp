import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Put,
  Query,
  Res,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { type Response } from 'express';
import { RequirePermissions, RequireRecentSignIn } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { ApiIfMatch, expectedVersion, withEntityTag } from '../../core/http/if-match';
import { DirectoryService } from './directory.service';
import {
  CreateCredentialDto,
  CreateEmployeeDto,
  DirectoryEmployeeDto,
  DirectoryFiltersDto,
  DirectoryPageDto,
  DirectoryQueryDto,
  EmployeeDto,
  EmployeeListQueryDto,
  EmployeePageDto,
  OwnProfessionalProfileDto,
  ProfileChangeDto,
  ProfileChangeListQueryDto,
  ProfileChangePageDto,
  ProposeProfileChangeDto,
  RejectProfileChangeDto,
  SetEmployeeServicesDto,
  SetEmploymentDto,
  UpdateCredentialDto,
  UpdateEmployeeDto,
  VerifyCredentialDto,
} from './employees.dto';
import { EmployeesService } from './employees.service';
import { ProfileChangesService } from './profile-changes.service';

const uuid = () => new ParseUUIDPipe();

/** Employee administration (ADM-04). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/employees')
export class AdminEmployeesController {
  constructor(private readonly employees: EmployeesService) {}

  @Get()
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeePageDto })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@Query() query: EmployeeListQueryDto): Promise<EmployeePageDto> {
    return this.employees.list(query);
  }

  @Post()
  @RequirePermissions('employees.manage')
  @ApiCreatedResponse({ type: EmployeeDto })
  @ApiProblemResponses(401, 403, 409, 422)
  async create(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: CreateEmployeeDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<EmployeeDto> {
    return withEntityTag(response, await this.employees.create(user, origin, body));
  }

  @Get(':id')
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404)
  async get(
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<EmployeeDto> {
    return withEntityTag(response, await this.employees.get(id));
  }

  @Patch(':id')
  @RequirePermissions('employees.manage')
  @ApiIfMatch()
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  async update(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Headers('if-match') ifMatch: string | undefined,
    @Body() body: UpdateEmployeeDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<EmployeeDto> {
    const version = expectedVersion(ifMatch);
    return withEntityTag(response, await this.employees.update(user, origin, id, version, body));
  }

  @Post(':id/employment')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 422)
  setEmployment(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: SetEmploymentDto,
  ): Promise<EmployeeDto> {
    return this.employees.setEmployment(user, origin, id, body);
  }

  @Put(':id/services')
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 422)
  setServices(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: SetEmployeeServicesDto,
  ): Promise<EmployeeDto> {
    return this.employees.setServices(user, origin, id, body);
  }

  @Post(':id/credentials')
  @RequirePermissions('employees.manage')
  @ApiCreatedResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 422)
  addCredential(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: CreateCredentialDto,
  ): Promise<EmployeeDto> {
    return this.employees.addCredential(user, origin, id, body);
  }

  @Patch(':id/credentials/:credentialId')
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 422)
  updateCredential(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Param('credentialId', uuid()) credentialId: string,
    @Body() body: UpdateCredentialDto,
  ): Promise<EmployeeDto> {
    return this.employees.updateCredential(user, origin, id, credentialId, body);
  }

  @Post(':id/credentials/:credentialId/verify')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 422)
  verifyCredential(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Param('credentialId', uuid()) credentialId: string,
    @Body() body: VerifyCredentialDto,
  ): Promise<EmployeeDto> {
    return this.employees.decideCredential(user, origin, id, credentialId, {
      verified: true,
      showInDirectory: body.showInDirectory,
    });
  }

  @Post(':id/credentials/:credentialId/reject')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404)
  rejectCredential(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Param('credentialId', uuid()) credentialId: string,
  ): Promise<EmployeeDto> {
    return this.employees.decideCredential(user, origin, id, credentialId, { verified: false });
  }

  @Post(':id/directory/publish')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeeDto, description: 'Approves the profile as it is and lists it' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  publish(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
  ): Promise<EmployeeDto> {
    return this.employees.publish(user, origin, id, true);
  }

  @Post(':id/directory/unpublish')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  unpublish(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
  ): Promise<EmployeeDto> {
    return this.employees.publish(user, origin, id, false);
  }

  @Post(':id/account/suspend')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @RequireRecentSignIn()
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  suspend(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
  ): Promise<EmployeeDto> {
    return this.employees.changeAccount(user, origin, id, 'suspend');
  }

  @Post(':id/account/reactivate')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @RequireRecentSignIn()
  @ApiOkResponse({ type: EmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  reactivate(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
  ): Promise<EmployeeDto> {
    return this.employees.changeAccount(user, origin, id, 'reactivate');
  }
}

/** Professional profile changes waiting for approval (THR-12). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/profile-changes')
export class AdminProfileChangesController {
  constructor(private readonly changes: ProfileChangesService) {}

  @Get()
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: ProfileChangePageDto })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@Query() query: ProfileChangeListQueryDto): Promise<ProfileChangePageDto> {
    return this.changes.list(query);
  }

  @Post(':id/approve')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: ProfileChangeDto })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  approve(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
  ): Promise<ProfileChangeDto> {
    return this.changes.decide(user, origin, id, { approve: true });
  }

  @Post(':id/reject')
  @HttpCode(200)
  @RequirePermissions('employees.manage')
  @ApiOkResponse({ type: ProfileChangeDto })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  reject(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: RejectProfileChangeDto,
  ): Promise<ProfileChangeDto> {
    return this.changes.decide(user, origin, id, { approve: false, note: body.note });
  }
}

/** A therapist's own professional profile (THR-12); changes wait for an admin's approval. */
@ApiTags('therapist')
@ApiBearerAuth('firebase')
@Controller('therapist/profile')
export class TherapistProfileController {
  constructor(private readonly changes: ProfileChangesService) {}

  @Get()
  @RequirePermissions('profile.manage_own')
  @ApiOkResponse({ type: OwnProfessionalProfileDto })
  @ApiProblemResponses(401, 403, 404)
  get(@CurrentUser() user: AuthenticatedUser): Promise<OwnProfessionalProfileDto> {
    return this.changes.own(user);
  }

  @Patch()
  @RequirePermissions('profile.manage_own')
  @ApiOkResponse({ type: OwnProfessionalProfileDto, description: 'The proposal waits for approval' })
  @ApiProblemResponses(401, 403, 404, 422)
  propose(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: ProposeProfileChangeDto,
  ): Promise<OwnProfessionalProfileDto> {
    return this.changes.propose(user, origin, body);
  }

  @Delete('pending-change')
  @HttpCode(204)
  @RequirePermissions('profile.manage_own')
  @ApiNoContentResponse({ description: 'The waiting proposal is withdrawn' })
  @ApiProblemResponses(401, 403, 404)
  async withdraw(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
  ): Promise<void> {
    await this.changes.withdraw(user, origin);
  }
}

/** The employee directory (PAR-08): approved profiles only, never contact details (COM-08). */
@ApiTags('directory')
@ApiBearerAuth('firebase')
@Controller('directory')
export class DirectoryController {
  constructor(private readonly directory: DirectoryService) {}

  @Get('employees')
  @RequirePermissions('directory.view')
  @ApiOkResponse({ type: DirectoryPageDto })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@Query() query: DirectoryQueryDto): Promise<DirectoryPageDto> {
    return this.directory.list(query);
  }

  @Get('employees/:id')
  @RequirePermissions('directory.view')
  @ApiOkResponse({ type: DirectoryEmployeeDto })
  @ApiProblemResponses(400, 401, 403, 404)
  get(@Param('id', uuid()) id: string): Promise<DirectoryEmployeeDto> {
    return this.directory.get(id);
  }

  @Get('filters')
  @RequirePermissions('directory.view')
  @ApiOkResponse({ type: DirectoryFiltersDto })
  @ApiProblemResponses(401, 403)
  filters(): Promise<DirectoryFiltersDto> {
    return this.directory.filters();
  }
}
