import { Logger } from '@nestjs/common';
import { FirebaseIdentityProvider } from '../core/auth/firebase-identity-provider';
import { ConfigError, loadConfig } from '../core/config/env';
import { openDatabase } from '../core/database/database';
import { redact } from '../core/logging/redact';
import {
  BOOTSTRAP_USAGE,
  BootstrapError,
  bootstrapFirstAccounts,
  parseBootstrapArgs,
} from '../modules/accounts/bootstrap';

/**
 * Creates the first super admin and the first clinical director, once (AUTH-05). Both people
 * first create their sign-in in the app and verify their email address; the operator passes
 * their Firebase uids. Usage: see BOOTSTRAP_USAGE (npm run bootstrap -- --help shows it).
 */
async function main(): Promise<void> {
  const argv = process.argv.slice(2);
  if (argv.includes('--help') || argv.includes('-h')) {
    console.log(BOOTSTRAP_USAGE);
    return;
  }
  const input = parseBootstrapArgs(argv);
  const config = loadConfig(process.env);
  Logger.overrideLogger(['error']);
  const db = await openDatabase(config.DATABASE_URL, {
    poolMax: 1,
    applicationName: 'cimhans-care-bootstrap',
  });
  const identities = new FirebaseIdentityProvider(config);
  try {
    const result = await bootstrapFirstAccounts(db, identities, input);
    console.log(`Created the first super admin (user ${result.superAdminUserId}).`);
    console.log(`Created the first clinical director (user ${result.clinicalDirectorUserId}).`);
    console.log(
      'At their first sign-in both enrol a second factor and accept the documents. Invite all other staff from the admin app.',
    );
  } finally {
    await identities.onApplicationShutdown();
    await db.close();
  }
}

main().catch((error: unknown) => {
  if (error instanceof BootstrapError || error instanceof ConfigError) {
    console.error(error.message);
  } else {
    console.error(error instanceof Error ? redact(`${error.name}: ${error.message}`) : 'Bootstrap failed.');
  }
  process.exitCode = 1;
});
