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
    if (env.APP_ENV === 'production' && env.API_DOCS_ENABLED) {
      ctx.addIssue({
        code: 'custom',
        path: ['API_DOCS_ENABLED'],
        message: 'API documentation is not served in production',
      });
    }
  });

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
