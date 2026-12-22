import swc from 'unplugin-swc';
import { defineConfig } from 'vitest/config';

/**
 * Tests run on Vitest. NestJS needs decorator metadata, which SWC emits (esbuild cannot).
 * Each database test file starts its own PGlite instance, or its own database on the server
 * named by TEST_DATABASE_URL (CI).
 */
export default defineConfig({
  plugins: [
    swc.vite({
      jsc: {
        parser: { syntax: 'typescript', decorators: true },
        transform: { legacyDecorator: true, decoratorMetadata: true },
        target: 'es2023',
      },
      module: { type: 'es6' },
    }),
  ],
  test: {
    globals: true,
    environment: 'node',
    include: ['src/**/*.spec.ts', 'test/**/*.spec.ts'],
    testTimeout: 60_000,
    hookTimeout: 120_000,
    // Every database test file starts its own PostgreSQL (PGlite, compiled to WebAssembly).
    // `npm test` runs Node with --liftoff-only: without it V8 optimises PostgreSQL's WebAssembly
    // in many parallel background jobs (one per CPU core), which can exhaust memory and abort the
    // process ("Fatal process out of memory: Zone"). Worker threads cost less memory than forked
    // processes, and files run one at a time locally unless VITEST_MAX_WORKERS says otherwise.
    pool: 'threads',
    maxWorkers: Number(process.env.VITEST_MAX_WORKERS ?? (process.env.CI ? 2 : 1)),
    coverage: {
      provider: 'v8',
      include: ['src/**/*.ts'],
      exclude: ['src/main.ts', 'src/cli/**', 'src/**/*.spec.ts'],
      reporter: ['text-summary', 'lcov'],
      // AGENTS.md §6, enforced: npm run test:cov fails below these. Access-policy code is
      // src/core/auth, domain code src/modules. Never lower them to make a run pass.
      thresholds: {
        lines: 80,
        'src/core/auth/**': { lines: 90 },
        'src/modules/**': { lines: 90 },
      },
    },
  },
});
