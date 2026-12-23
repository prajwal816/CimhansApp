import { ConfigError, loadConfig } from './env';

const base = { APP_ENV: 'local', DATABASE_URL: 'pglite:memory' };
const deployed = {
  APP_ENV: 'production',
  DATABASE_URL: 'postgres://app@10.0.0.5:5432/cimhans',
  FIREBASE_PROJECT_ID: 'sample-clinic-prod',
};

function configErrorOf(source: Record<string, string>): string {
  try {
    loadConfig(source);
  } catch (error) {
    expect(error).toBeInstanceOf(ConfigError);
    return (error as Error).message;
  }
  throw new Error('expected the configuration to be refused');
}

describe('loadConfig', () => {
  it('applies safe defaults and freezes the result', () => {
    const config = loadConfig(base);
    expect(config).toMatchObject({
      APP_ENV: 'local',
      PORT: 3000,
      DATABASE_POOL_MAX: 10,
      LOG_LEVEL: 'info',
      CORS_ORIGINS: [],
      TRUST_PROXY: false,
      API_DOCS_ENABLED: false,
    });
    expect(Object.isFrozen(config)).toBe(true);
  });

  it('has rate limits per minute that can be tuned but not switched off', () => {
    expect(loadConfig(base)).toMatchObject({
      RATE_LIMIT_PER_IP: 600,
      RATE_LIMIT_AUTH_PER_IP: 10,
      RATE_LIMIT_PER_USER: 300,
    });
    expect(loadConfig({ ...base, RATE_LIMIT_PER_USER: '120' }).RATE_LIMIT_PER_USER).toBe(120);
    for (const value of ['0', '-5', '2.5', 'unlimited']) {
      expect(configErrorOf({ ...base, RATE_LIMIT_PER_IP: value })).toContain('RATE_LIMIT_PER_IP');
    }
    expect(configErrorOf({ ...base, RATE_LIMIT_AUTH_PER_IP: '20000' })).toContain('RATE_LIMIT_AUTH_PER_IP');
  });

  it('listens on this computer only in local development and tests, on every interface when deployed', () => {
    expect(loadConfig(base).LISTEN_ADDRESS).toBe('127.0.0.1');
    expect(loadConfig({ ...base, APP_ENV: 'test' }).LISTEN_ADDRESS).toBe('127.0.0.1');
    expect(loadConfig(deployed).LISTEN_ADDRESS).toBe('0.0.0.0');
    expect(loadConfig({ ...deployed, APP_ENV: 'staging' }).LISTEN_ADDRESS).toBe('0.0.0.0');
    expect(loadConfig({ ...base, LISTEN_ADDRESS: '::1' }).LISTEN_ADDRESS).toBe('::1');
    expect(loadConfig({ ...deployed, LISTEN_ADDRESS: '::' }).LISTEN_ADDRESS).toBe('::');
    for (const value of ['localhost', '192.168.1', 'every-interface', '127.0.0.1:3000']) {
      const message = configErrorOf({ ...base, LISTEN_ADDRESS: value });
      expect(message).toContain('LISTEN_ADDRESS');
      expect(message).not.toContain(value);
    }
  });

  it('requires the environment name and the database URL', () => {
    const message = configErrorOf({});
    expect(message).toContain('APP_ENV');
    expect(message).toContain('DATABASE_URL');
  });

  it('names the invalid variable but never prints its value', () => {
    const message = configErrorOf({
      ...base,
      DATABASE_URL: 'mysql://admin:hunter2-secret@db.internal/clinic',
    });
    expect(message).toContain('DATABASE_URL');
    expect(message).not.toContain('hunter2-secret');
    expect(message).not.toContain('db.internal');
  });

  it('parses the CORS origin list and refuses anything that is not an origin', () => {
    const config = loadConfig({
      ...base,
      CORS_ORIGINS: ' https://app.example.org , http://localhost:5173 ,',
    });
    expect(config.CORS_ORIGINS).toEqual(['https://app.example.org', 'http://localhost:5173']);
    expect(configErrorOf({ ...base, CORS_ORIGINS: 'https://app.example.org/path' })).toContain(
      'CORS_ORIGINS',
    );
    expect(configErrorOf({ ...base, CORS_ORIGINS: '*' })).toContain('CORS_ORIGINS');
  });

  it('reads boolean switches strictly', () => {
    expect(loadConfig({ ...base, TRUST_PROXY: 'true' }).TRUST_PROXY).toBe(true);
    expect(loadConfig({ ...base, TRUST_PROXY: 'false' }).TRUST_PROXY).toBe(false);
    expect(configErrorOf({ ...base, TRUST_PROXY: 'maybe' })).toContain('TRUST_PROXY');
  });

  it('requires PostgreSQL and https origins in staging and production', () => {
    expect(configErrorOf({ ...deployed, DATABASE_URL: 'pglite:./.local/pgdata' })).toContain(
      'require PostgreSQL',
    );
    expect(
      configErrorOf({ ...deployed, APP_ENV: 'staging', CORS_ORIGINS: 'http://app.example.org' }),
    ).toContain('https origins only');
    expect(loadConfig({ ...deployed, CORS_ORIGINS: 'https://app.example.org' }).APP_ENV).toBe('production');
  });

  it('accepts emulator tokens only in local development and tests, with a demo project', () => {
    expect(loadConfig(base).FIREBASE_PROJECT_ID).toBe('demo-cimhans-care');
    expect(loadConfig(base).FIREBASE_AUTH_EMULATOR_HOST).toBeUndefined();
    expect(
      loadConfig({ ...base, FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099' }).FIREBASE_AUTH_EMULATOR_HOST,
    ).toBe('127.0.0.1:9099');
    expect(configErrorOf({ ...deployed, FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099' })).toContain(
      'local development and tests only',
    );
    expect(
      configErrorOf({
        ...base,
        FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099',
        FIREBASE_PROJECT_ID: 'sample-clinic-prod',
      }),
    ).toContain('demo-');
    expect(configErrorOf({ ...base, FIREBASE_AUTH_EMULATOR_HOST: 'http://127.0.0.1:9099' })).toContain(
      'host:port',
    );
  });

  it('needs a real Firebase project in staging and production', () => {
    const { FIREBASE_PROJECT_ID: _ignored, ...withoutProject } = deployed;
    expect(configErrorOf(withoutProject)).toContain('real Firebase project');
    expect(
      configErrorOf({ ...deployed, APP_ENV: 'staging', FIREBASE_PROJECT_ID: 'demo-anything' }),
    ).toContain('real Firebase project');
    expect(configErrorOf({ ...deployed, FIREBASE_PROJECT_ID: 'Not A Project' })).toContain(
      'FIREBASE_PROJECT_ID',
    );
  });

  it('never serves API documentation in production', () => {
    expect(configErrorOf({ ...deployed, API_DOCS_ENABLED: 'true' })).toContain('API_DOCS_ENABLED');
    expect(loadConfig({ ...base, API_DOCS_ENABLED: 'true' }).API_DOCS_ENABLED).toBe(true);
  });
});
