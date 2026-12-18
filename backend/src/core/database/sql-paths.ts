import path from 'node:path';

/** The repository's database/ folder (same depth from src/ and dist/). */
export const DEFAULT_SQL_ROOT = path.resolve(__dirname, '..', '..', '..', '..', 'database');

export interface SqlDirectories {
  migrations: string;
  referenceSeeds: string;
  devSeeds: string;
}

export function sqlDirectories(root: string = DEFAULT_SQL_ROOT): SqlDirectories {
  return {
    migrations: path.join(root, 'migrations'),
    referenceSeeds: path.join(root, 'seed', 'reference'),
    devSeeds: path.join(root, 'seed', 'dev'),
  };
}
