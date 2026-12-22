import { Global, Module } from '@nestjs/common';
import { AUTHENTICATOR, TokenAuthenticator } from './authenticator';
import { FirebaseIdentityProvider } from './firebase-identity-provider';
import { IDENTITY_PROVIDER } from './identity';
import { PatientAccessService } from './patient-access.service';

@Global()
@Module({
  providers: [
    { provide: IDENTITY_PROVIDER, useClass: FirebaseIdentityProvider },
    { provide: AUTHENTICATOR, useClass: TokenAuthenticator },
    PatientAccessService,
  ],
  exports: [IDENTITY_PROVIDER, AUTHENTICATOR, PatientAccessService],
})
export class AuthModule {}
