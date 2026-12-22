import { Inject, Injectable } from '@nestjs/common';
import { DATABASE, type Database, type SqlExecutor } from './database';

export interface UnitOfWorkOptions {
  /** Why the change is made, for triggers that keep a history (app.change_reason). */
  readonly changeReason?: string;
}

/**
 * Every write runs in one transaction that first records who acts: database triggers read
 * app.actor_user_id (current_actor_id()) for histories and rule checks. Both settings are local
 * to the transaction. actorUserId is null only for system actions (bootstrap, registration).
 */
export async function runUnitOfWork<T>(
  db: Database,
  actorUserId: string | null,
  work: (tx: SqlExecutor) => Promise<T>,
  options: UnitOfWorkOptions = {},
): Promise<T> {
  return db.transaction(async (tx) => {
    if (actorUserId !== null) {
      await tx.query("select set_config('app.actor_user_id', $1, true)", [actorUserId]);
    }
    if (options.changeReason) {
      await tx.query("select set_config('app.change_reason', $1, true)", [options.changeReason]);
    }
    return work(tx);
  });
}

@Injectable()
export class UnitOfWork {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  run<T>(
    actorUserId: string | null,
    work: (tx: SqlExecutor) => Promise<T>,
    options?: UnitOfWorkOptions,
  ): Promise<T> {
    return runUnitOfWork(this.db, actorUserId, work, options);
  }
}

/**
 * Records who acts for the rest of the transaction, once the actor exists (registration and
 * invitation acceptance create the user inside the transaction).
 */
export async function setActor(tx: SqlExecutor, userId: string): Promise<void> {
  await tx.query("select set_config('app.actor_user_id', $1, true)", [userId]);
}
