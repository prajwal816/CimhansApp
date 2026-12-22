import {
  type CanActivate,
  type ExecutionContext,
  Global,
  Inject,
  Injectable,
  Module,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { normalizeIp, ThrottlerStorageService } from '@nestjs/throttler';
import { type Request, type Response } from 'express';
import { type RequestContext } from '../auth/authenticated-user';
import { APP_CONFIG } from '../config/config.module';
import { type AppConfig } from '../config/env';
import { AppError } from '../errors/problem-details';

/** Every limit counts requests in a window of one minute; a client over it waits out the window. */
const WINDOW_MS = 60_000;

export const STRICT_RATE_LIMIT = 'cimhans:strict-rate-limit';

/** Routes that create accounts (/auth/*): a much lower limit per client address (AUTH-12). */
export const StrictRateLimit = () => SetMetadata(STRICT_RATE_LIMIT, true);

const rateLimited = () => new AppError(429, 'rate_limited', 'Too many requests. Please wait and try again.');

/**
 * Counters of @nestjs/throttler's in-memory storage. They are per API instance: with several
 * instances a client can make that many requests to each (a shared store is an M10 decision).
 */
@Injectable()
export class RateLimiter {
  constructor(private readonly storage: ThrottlerStorageService) {}

  /** Counts one request for key; over the limit, answers 429 with Retry-After (seconds). */
  async consume(response: Response, key: string, limit: number): Promise<void> {
    const { isBlocked, timeToBlockExpire } = await this.storage.increment(
      key,
      WINDOW_MS,
      limit,
      WINDOW_MS,
      'api',
    );
    if (isBlocked) {
      response.setHeader('Retry-After', String(Math.max(1, timeToBlockExpire)));
      throw rateLimited();
    }
  }
}

const httpOf = (context: ExecutionContext) => ({
  request: context.switchToHttp().getRequest<Request & RequestContext>(),
  response: context.switchToHttp().getResponse<Response>(),
});

/**
 * First guard of every request, before the token is verified, so that floods of invalid tokens
 * are limited too: a limit per client address (IPv6 per /64), and the stricter one on /auth/*.
 * Behind a proxy, TRUST_PROXY makes the client address the forwarded one.
 */
@Injectable()
export class ClientRateLimitGuard implements CanActivate {
  constructor(
    @Inject(APP_CONFIG) private readonly config: AppConfig,
    private readonly limiter: RateLimiter,
    private readonly reflector: Reflector,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const { request, response } = httpOf(context);
    const client = normalizeIp(request.ip ?? 'unknown');
    await this.limiter.consume(response, `ip:${client}`, this.config.RATE_LIMIT_PER_IP);
    const strict = this.reflector.getAllAndOverride<boolean | undefined>(STRICT_RATE_LIMIT, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (strict === true) {
      await this.limiter.consume(response, `auth:${client}`, this.config.RATE_LIMIT_AUTH_PER_IP);
    }
    return true;
  }
}

/** After the access guard: a limit per signed-in user, whatever address they use. */
@Injectable()
export class UserRateLimitGuard implements CanActivate {
  constructor(
    @Inject(APP_CONFIG) private readonly config: AppConfig,
    private readonly limiter: RateLimiter,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const { request, response } = httpOf(context);
    if (request.user) {
      await this.limiter.consume(response, `user:${request.user.id}`, this.config.RATE_LIMIT_PER_USER);
    }
    return true;
  }
}

@Global()
@Module({
  providers: [ThrottlerStorageService, RateLimiter],
  exports: [RateLimiter],
})
export class RateLimitModule {}
