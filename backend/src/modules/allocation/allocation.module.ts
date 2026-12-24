import { Module } from '@nestjs/common';
import {
  AdminAllocationController,
  ClinicalAccessController,
  TherapistPatientsController,
} from './allocation.controllers';
import { AssignmentsService } from './assignments.service';
import { ClinicalAccessService } from './clinical-access.service';
import { TherapistPatientsService } from './therapist-patients.service';

/** Clinical access, therapist allocation and My Patients (M04-C). */
@Module({
  controllers: [ClinicalAccessController, AdminAllocationController, TherapistPatientsController],
  providers: [ClinicalAccessService, AssignmentsService, TherapistPatientsService],
})
export class AllocationModule {}
