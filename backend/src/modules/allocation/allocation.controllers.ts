import { Body, Controller, Get, HttpCode, Param, ParseUUIDPipe, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiCreatedResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { RequirePermissions, RequireRecentSignIn } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import {
  AllocatableTherapistPageDto,
  AllocatableTherapistQueryDto,
  AssignmentDto,
  AssignmentPageDto,
  AssignmentQueryDto,
  ClinicalAccessEntryDto,
  ClinicalAccessPageDto,
  ClinicalAccessQueryDto,
  CreateAssignmentDto,
  EndAssignmentDto,
  TherapistPatientOverviewDto,
  TherapistPatientPageDto,
  TherapistPatientQueryDto,
  TransferAssignmentDto,
  TransferResultDto,
} from './allocation.dto';
import { AssignmentsService } from './assignments.service';
import { ClinicalAccessService } from './clinical-access.service';
import { TherapistPatientsService } from './therapist-patients.service';

const uuid = () => new ParseUUIDPipe();

/** Clinical access for therapists, decided by the clinical director (05-permissions.md §1). */
@ApiTags('therapist')
@ApiBearerAuth('firebase')
@Controller('therapist/clinical-access')
export class ClinicalAccessController {
  constructor(private readonly access: ClinicalAccessService) {}

  @Get()
  @RequirePermissions('clinical_access.approve')
  @ApiOkResponse({ type: ClinicalAccessPageDto })
  @ApiProblemResponses(400, 401, 403, 422)
  list(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ClinicalAccessQueryDto,
  ): Promise<ClinicalAccessPageDto> {
    return this.access.list(user, query);
  }

  @Post(':therapistProfileId/approve')
  @HttpCode(200)
  @RequirePermissions('clinical_access.approve')
  @RequireRecentSignIn()
  @ApiOkResponse({ type: ClinicalAccessEntryDto, description: 'Pending or revoked → approved' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  approve(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('therapistProfileId', uuid()) id: string,
  ): Promise<ClinicalAccessEntryDto> {
    return this.access.approve(user, origin, id);
  }

  @Post(':therapistProfileId/revoke')
  @HttpCode(200)
  @RequirePermissions('clinical_access.approve')
  @RequireRecentSignIn()
  @ApiOkResponse({
    type: ClinicalAccessEntryDto,
    description: 'Approved → revoked; applies on the next request',
  })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  revoke(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('therapistProfileId', uuid()) id: string,
  ): Promise<ClinicalAccessEntryDto> {
    return this.access.revoke(user, origin, id);
  }
}

/** Allocation of therapists to patients (ADM-05). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin')
export class AdminAllocationController {
  constructor(private readonly assignments: AssignmentsService) {}

  @Get('assignments')
  @RequirePermissions('assignments.manage')
  @ApiOkResponse({ type: AssignmentPageDto, description: 'Newest first' })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@Query() query: AssignmentQueryDto): Promise<AssignmentPageDto> {
    return this.assignments.list(query);
  }

  @Get('therapists')
  @RequirePermissions('assignments.manage')
  @ApiOkResponse({ type: AllocatableTherapistPageDto, description: 'Therapists who can take assignments' })
  @ApiProblemResponses(400, 401, 403, 422)
  therapists(@Query() query: AllocatableTherapistQueryDto): Promise<AllocatableTherapistPageDto> {
    return this.assignments.therapists(query);
  }

  @Post('assignments')
  @RequirePermissions('assignments.manage')
  @ApiCreatedResponse({ type: AssignmentDto })
  @ApiProblemResponses(401, 403, 409, 422)
  create(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: CreateAssignmentDto,
  ): Promise<AssignmentDto> {
    return this.assignments.create(user, origin, body);
  }

  @Post('assignments/:id/end')
  @HttpCode(200)
  @RequirePermissions('assignments.manage')
  @ApiOkResponse({ type: AssignmentDto, description: 'Active → ended; access ends with it' })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  end(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: EndAssignmentDto,
  ): Promise<AssignmentDto> {
    return this.assignments.end(user, origin, id, body.reason);
  }

  @Post('assignments/:id/transfer')
  @HttpCode(200)
  @RequirePermissions('assignments.manage')
  @ApiOkResponse({
    type: TransferResultDto,
    description: 'Ends the assignment and starts it with another therapist',
  })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  transfer(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: TransferAssignmentDto,
  ): Promise<TransferResultDto> {
    return this.assignments.transfer(user, origin, id, body);
  }
}

/** My Patients (THR-02, THR-03). */
@ApiTags('therapist')
@ApiBearerAuth('firebase')
@Controller('therapist/patients')
export class TherapistPatientsController {
  constructor(private readonly patients: TherapistPatientsService) {}

  @Get()
  @RequirePermissions('patients.view_assigned')
  @ApiOkResponse({ type: TherapistPatientPageDto })
  @ApiProblemResponses(400, 401, 403, 422)
  list(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: TherapistPatientQueryDto,
  ): Promise<TherapistPatientPageDto> {
    return this.patients.list(user, query);
  }

  @Get(':patientId')
  @RequirePermissions('patients.view_assigned')
  @ApiOkResponse({ type: TherapistPatientOverviewDto })
  @ApiProblemResponses(400, 401, 403, 404)
  overview(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('patientId', uuid()) patientId: string,
  ): Promise<TherapistPatientOverviewDto> {
    return this.patients.overview(user, origin, patientId);
  }
}
