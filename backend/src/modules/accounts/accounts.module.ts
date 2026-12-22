import { Module } from '@nestjs/common';
import { ConsentsModule } from '../consents/consents.module';
import { UsersModule } from '../users/users.module';
import { AdminInvitationsController } from './admin-invitations.controller';
import { AuthController } from './auth.controller';
import { InvitationsService } from './invitations.service';
import { RegistrationService } from './registration.service';

/** Account creation: parent registration and staff invitations. */
@Module({
  imports: [ConsentsModule, UsersModule],
  controllers: [AuthController, AdminInvitationsController],
  providers: [RegistrationService, InvitationsService],
})
export class AccountsModule {}
