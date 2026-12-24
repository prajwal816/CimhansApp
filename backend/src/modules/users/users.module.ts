import { Module } from '@nestjs/common';
import { ConsentsModule } from '../consents/consents.module';
import { AccountStatusService } from './account-status.service';
import { AdminUsersController } from './admin-users.controller';
import { MeController } from './me.controller';
import { UsersService } from './users.service';

@Module({
  imports: [ConsentsModule],
  controllers: [MeController, AdminUsersController],
  providers: [UsersService, AccountStatusService],
  exports: [UsersService, AccountStatusService],
})
export class UsersModule {}
