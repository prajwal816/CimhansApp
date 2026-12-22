import { Module } from '@nestjs/common';
import { AdminRolesController } from './admin-roles.controller';
import { ClinicalRolesController } from './clinical-roles.controller';
import { RolesService } from './roles.service';

/** Roles and permissions: viewing them, and who may grant which role. */
@Module({
  controllers: [AdminRolesController, ClinicalRolesController],
  providers: [RolesService],
})
export class PermissionsModule {}
