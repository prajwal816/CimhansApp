import { isIP } from 'node:net';

import { z } from 'zod';

/**
 * Configuration comes only from environment variables (in production: injected from Secret
 * Manager). Nothing secret has a default, and error messages name the variable, never its value.
 */
export const APP_ENVIRONMENTS = ['local', 'test', 'staging', 'production'] as const;
export type AppEnvironment = (typeof APP_ENVIRONMENTS)[number];

const ORIGIN = /^https?:\/\/[a-z0-9.-]+(:\d{1,5})?$/i;

const envSchema = z
  .object({
    APP_ENV: z.enum(APP_ENVIRONMENTS),
    PORT: z.coerce.number().int().min(1).max(65_535).default(3000),
    /**
     * The address the API listens on. Default in local development and tests: 127.0.0.1, this
     * computer only. The web app reaches it at localhost and a phone on USB through adb reverse;
     * nothing else on the network can, which matters because the Auth emulator's tokens are
     * unsigned. Default in staging and production: 0.0.0.0, every interface of the container.
     */
    LISTEN_ADDRESS: z
      .string()
      .refine((value) => isIP(value) !== 0, 'must be an IP address such as 127.0.0.1')
      .optional(),
    DATABASE_URL: z
      .string()
      .regex(/^(postgres(ql)?:\/\/|pglite:)/, 'must start with postgres://, postgresql:// or pglite:'),
    DATABASE_POOL_MAX: z.coerce.number().int().min(1).max(50).default(10),
    /** Overrides the location of the database/ folder (migrations and seeds). */
    DATABASE_SQL_DIR: z.string().min(1).optional(),
    LOG_LEVEL: z.enum(['debug', 'info', 'warn', 'error']).default('info'),
    LOG_FORMAT: z.enum(['json', 'pretty']).optional(),
    /** Comma-separated browser origins allowed to call the API (the Flutter web app). */
    CORS_ORIGINS: z
      .string()
      .default('')
      .transform((value) =>
        value
          .split(',')
          .map((origin) => origin.trim())
          .filter((origin) => origin.length > 0),
      )
      .pipe(z.array(z.string().regex(ORIGIN, 'each origin must look like https://host[:port]'))),
    /** Set when running behind Cloud Run / a load balancer so client IPs are read correctly. */
    TRUST_PROXY: z.stringbool().default(false),
    /** Serves interactive API documentation at /api/docs. Never in production. */
    API_DOCS_ENABLED: z.stringbool().default(false),
    /** Requests per minute from one client address, on every route (counted before sign-in). */
    RATE_LIMIT_PER_IP: z.coerce.number().int().min(1).max(100_000).default(600),
    /** Requests per minute from one client address to /auth/* (registration, invitations). */
    RATE_LIMIT_AUTH_PER_IP: z.coerce.number().int().min(1).max(10_000).default(10),
    /** Requests per minute by one signed-in user. */
    RATE_LIMIT_PER_USER: z.coerce.number().int().min(1).max(100_000).default(300),
    /**
     * The Firebase project whose ID tokens are accepted (audience and issuer). demo-… ids work
     * only with the Auth emulator: they never belong to a real project.
     */
    FIREBASE_PROJECT_ID: z
      .string()
      .regex(/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/, 'must be a Firebase project id')
      .default('demo-cimhans-care'),
    /**
     * host:port of the Firebase Auth emulator (local development and tests). firebase-admin reads
     * it from the environment and then accepts unsigned emulator tokens, so it is refused in
     * staging and production.
     */
    FIREBASE_AUTH_EMULATOR_HOST: z
      .string()
      .regex(/^[a-z0-9.-]+:\d{1,5}$/i, 'must look like host:port')
      .optional(),
  })
  .superRefine((env, ctx) => {
    const deployed = env.APP_ENV === 'staging' || env.APP_ENV === 'production';
    if (deployed && env.DATABASE_URL.startsWith('pglite:')) {
      ctx.addIssue({
        code: 'custom',
        path: ['DATABASE_URL'],
        message: 'staging and production require PostgreSQL',
      });
    }
    if (deployed && env.CORS_ORIGINS.some((origin) => !origin.startsWith('https://'))) {
      ctx.addIssue({
        code: 'custom',
        path: ['CORS_ORIGINS'],
        message: 'staging and production allow https origins only',
      });
    }
    if (deployed && env.FIREBASE_AUTH_EMULATOR_HOST) {
      ctx.addIssue({
        code: 'custom',
        path: ['FIREBASE_AUTH_EMULATOR_HOST'],
        message: 'the Auth emulator is for local development and tests only',
      });
    }
    if (deployed && env.FIREBASE_PROJECT_ID.startsWith('demo-')) {
      ctx.addIssue({
        code: 'custom',
        path: ['FIREBASE_PROJECT_ID'],
        message: 'staging and production need a real Firebase project',
      });
    }
    if (env.FIREBASE_AUTH_EMULATOR_HOST && !env.FIREBASE_PROJECT_ID.startsWith('demo-')) {
      ctx.addIssue({
        code: 'custom',
        path: ['FIREBASE_PROJECT_ID'],
        message: 'use a demo-… project id with the Auth emulator',
      });
    }
    if (env.APP_ENV === 'production' && env.API_DOCS_ENABLED) {
      ctx.addIssue({
        code: 'custom',
        path: ['API_DOCS_ENABLED'],
        message: 'API documentation is not served in production',
      });
    }
  })
  .transform((env) => ({
    ...env,
    LISTEN_ADDRESS:
      env.LISTEN_ADDRESS ??
      (env.APP_ENV === 'staging' || env.APP_ENV === 'production' ? '0.0.0.0' : '127.0.0.1'),
  }));

export type AppConfig = Readonly<z.infer<typeof envSchema>>;

export class ConfigError extends Error {
  override readonly name = 'ConfigError';
}

export function loadConfig(source: Record<string, string | undefined>): AppConfig {
  const result = envSchema.safeParse(source);
  if (!result.success) {
    const problems = result.error.issues.map(
      (issue) => `${issue.path.join('.') || '(config)'}: ${issue.message}`,
    );
    throw new ConfigError(`Invalid configuration:\n  ${problems.join('\n  ')}`);
  }
  return Object.freeze(result.data);
}
