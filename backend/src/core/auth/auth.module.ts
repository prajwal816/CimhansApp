import { Module } from '@nestjs/common';
import { AUTHENTICATOR, NoIdentityProviderAuthenticator } from './authenticator';

@Module({
  providers: [{ provide: AUTHENTICATOR, useClass: NoIdentityProviderAuthenticator }],
  exports: [AUTHENTICATOR],
})
export class AuthModule {}
