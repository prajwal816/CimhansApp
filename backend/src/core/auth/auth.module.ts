import { Global, Module } from '@nestjs/common';
import { AUTHENTICATOR, TokenAuthenticator } from './authenticator';
import { FirebaseIdentityProvider } from './firebase-identity-provider';
import { IDENTITY_PROVIDER } from './identity';

@Global()
@Module({
  providers: [
    { provide: IDENTITY_PROVIDER, useClass: FirebaseIdentityProvider },
    { provide: AUTHENTICATOR, useClass: TokenAuthenticator },
  ],
  exports: [IDENTITY_PROVIDER, AUTHENTICATOR],
})
export class AuthModule {}
