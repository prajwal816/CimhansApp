import { type INestApplication, RequestMethod, type Type } from '@nestjs/common';
import { METHOD_METADATA, PATH_METADATA } from '@nestjs/common/constants';
import { ModulesContainer, Reflector } from '@nestjs/core';
import {
  ACCESS_POLICY,
  type AccessPolicy,
  CONSENT_NOT_REQUIRED,
  MFA_NOT_REQUIRED,
  RECENT_SIGN_IN,
} from '../../src/core/auth/access.decorators';
import { STRICT_RATE_LIMIT } from '../../src/core/http/rate-limit';

export interface RouteInfo {
  readonly method: string;
  /** Path below /api/v1, with :parameters */
  readonly path: string;
  readonly handler: string;
  readonly policy: AccessPolicy | undefined;
  readonly mfaNotRequired: boolean;
  readonly consentNotRequired: boolean;
  readonly recentSignIn: boolean;
  readonly strictRateLimit: boolean;
}

const normalise = (...parts: string[]) =>
  ('/' + parts.join('/')).replace(/\/+/g, '/').replace(/(.)\/$/, '$1');

/** Every route of the application's controllers, with the access metadata the guard reads. */
export function listRoutes(app: INestApplication): RouteInfo[] {
  const reflector = new Reflector();
  const routes: RouteInfo[] = [];
  for (const module of app.get(ModulesContainer).values()) {
    for (const wrapper of module.controllers.values()) {
      const controller = wrapper.metatype as Type;
      const basePath = Reflect.getMetadata(PATH_METADATA, controller) as string | undefined;
      const prototype = controller.prototype as Record<string, unknown>;
      for (const name of Object.getOwnPropertyNames(prototype)) {
        const handler = prototype[name];
        if (name === 'constructor' || typeof handler !== 'function') {
          continue;
        }
        const path = Reflect.getMetadata(PATH_METADATA, handler) as string | undefined;
        const method = Reflect.getMetadata(METHOD_METADATA, handler) as RequestMethod | undefined;
        if (path === undefined || method === undefined) {
          continue;
        }
        const targets = [handler, controller];
        const marked = (key: string) =>
          reflector.getAllAndOverride<boolean | undefined>(key, targets) === true;
        routes.push({
          method: RequestMethod[method],
          path: normalise(basePath ?? '', path),
          handler: `${controller.name}.${name}`,
          policy: reflector.getAllAndOverride<AccessPolicy | undefined>(ACCESS_POLICY, targets),
          mfaNotRequired: marked(MFA_NOT_REQUIRED),
          consentNotRequired: marked(CONSENT_NOT_REQUIRED),
          recentSignIn: marked(RECENT_SIGN_IN),
          strictRateLimit: marked(STRICT_RATE_LIMIT),
        });
      }
    }
  }
  // Code-unit order, the same on every machine (localeCompare depends on the ICU data).
  const order = (a: string, b: string) => (a < b ? -1 : a > b ? 1 : 0);
  return routes.sort((a, b) => order(a.path, b.path) || order(a.method, b.method));
}
