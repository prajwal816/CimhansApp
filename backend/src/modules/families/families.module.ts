import { Module } from '@nestjs/common';
import { UsersModule } from '../users/users.module';
import { ChildrenService } from './children.service';
import {
  AdminGuardianLinksController,
  AdminParentsController,
  AdminPatientsController,
  ParentChildrenController,
} from './families.controllers';
import { GuardianLinksService } from './guardian-links.service';
import { ParentsService } from './parents.service';
import { PatientsService } from './patients.service';

/** Children, patients, guardian verification and parent accounts (M04-B). */
@Module({
  imports: [UsersModule],
  controllers: [
    ParentChildrenController,
    AdminPatientsController,
    AdminGuardianLinksController,
    AdminParentsController,
  ],
  providers: [ChildrenService, PatientsService, GuardianLinksService, ParentsService],
})
export class FamiliesModule {}
