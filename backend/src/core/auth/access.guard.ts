import {
  type CanActivate,
  type ExecutionContext,
  ForbiddenException,
  Inject,
  Injectable,
  Logger,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { ACCESS_POLICY, type AccessPolicy } from './access.decorators';
import { type RequestContext } from './authenticated-user';
import { AUTHENTICATOR, type Authenticator } from './authenticator';

/** Global guard: authentication and role permissions for every route. */
@Injectable()
export class AccessGuard implements CanActivate {
  private readonly logger = new Logger(AccessGuard.name);

  constructor(
    private readonly reflector: Reflector,
    @Inject(AUTHENTICATOR) private readonly authenticator: Authenticator,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const policy = this.reflector.getAllAndOverride<AccessPolicy | undefined>(ACCESS_POLICY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (!policy) {
      this.logger.error(
        `${context.getClass().name}.${context.getHandler().name} declares no access policy; request refused`,
      );
      throw new ForbiddenException();
    }
    if (policy.kind === 'public') {
      return true;
    }

    const request = context.switchToHttp().getRequest<RequestContext>();
    const user = await this.authenticator.authenticate(request);
    if (!user) {
      throw new UnauthorizedException();
    }
    request.user = user;

    if (policy.kind === 'permissions' && !policy.permissions.every((key) => user.permissions.has(key))) {
      throw new ForbiddenException();
    }
    return true;
  }
}
