import { Module } from '@nestjs/common';
import { UsersModule } from '../users/users.module';
import { DirectoryService } from './directory.service';
import {
  AdminEmployeesController,
  AdminProfileChangesController,
  DirectoryController,
  TherapistProfileController,
} from './employees.controllers';
import { EmployeesService } from './employees.service';
import { ProfileChangesService } from './profile-changes.service';

/** Employees, their credentials and services, the directory and professional profiles (M04). */
@Module({
  imports: [UsersModule],
  controllers: [
    AdminEmployeesController,
    AdminProfileChangesController,
    TherapistProfileController,
    DirectoryController,
  ],
  providers: [EmployeesService, ProfileChangesService, DirectoryService],
})
export class EmployeesModule {}
