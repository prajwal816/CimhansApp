import { type RequestContext } from '../../src/core/auth/authenticated-user';
import { auditOriginOf, type AuditOrigin, AuditService } from '../../src/core/audit/audit.service';
import { runUnitOfWork } from '../../src/core/database/unit-of-work';
import { users } from '../helpers/fixtures';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

describe('Units of work and the audit log', () => {
  let t: TestDatabase;
  let audit: AuditService;

  const origin = (requestId: string): AuditOrigin => ({
    actorUserId: users.clinicAdmin,
    actorAccountType: 'admin',
    requestId,
    ipAddress: '203.0.113.7',
  });
  const entriesFor = async (requestId: string) =>
    (
      await t.db.query<Record<string, unknown>>(
        'select actor_user_id, actor_account_type, action, outcome, entity_type, entity_id, patient_id, ip_address, details from audit_logs where request_id = $1',
        [requestId],
      )
    ).rows;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    audit = new AuditService(t.db);
  });
  afterAll(() => t?.close());

  it('tells database triggers who acts, only inside the transaction', async () => {
    const inside = await runUnitOfWork(
      t.db,
      users.clinicAdmin,
      async (tx) => {
        const { rows } = await tx.query<{ actor: string | null; reason: string | null }>(
          "select current_actor_id() as actor, current_setting('app.change_reason', true) as reason",
        );
        return rows[0];
      },
      { changeReason: 'test reason' },
    );
    expect(inside).toEqual({ actor: users.clinicAdmin, reason: 'test reason' });

    const { rows } = await t.db.query<{ actor: string | null }>('select current_actor_id() as actor');
    expect(rows[0]?.actor).toBeNull();
  });

  it('commits an audit entry together with the change it describes', async () => {
    await runUnitOfWork(t.db, users.clinicAdmin, (tx) =>
      audit.record(tx, origin('audit-test-commit'), {
        action: 'invitation.create',
        outcome: 'success',
        entityType: 'invitation',
        entityId: '00000000-9999-4000-8000-000000000001',
        details: { roleKey: 'front_desk' },
      }),
    );
    expect(await entriesFor('audit-test-commit')).toEqual([
      {
        actor_user_id: users.clinicAdmin,
        actor_account_type: 'admin',
        action: 'invitation.create',
        outcome: 'success',
        entity_type: 'invitation',
        entity_id: '00000000-9999-4000-8000-000000000001',
        patient_id: null,
        ip_address: '203.0.113.7',
        details: { roleKey: 'front_desk' },
      },
    ]);
  });

  it('rolls an audit entry back when the change fails', async () => {
    await expect(
      runUnitOfWork(t.db, users.clinicAdmin, async (tx) => {
        await audit.record(tx, origin('audit-test-rollback'), { action: 'user.update', outcome: 'success' });
        throw new Error('the change failed');
      }),
    ).rejects.toThrow('the change failed');
    expect(await entriesFor('audit-test-rollback')).toEqual([]);
  });

  it('rolls a change and its audit entry back together when a later statement fails', async () => {
    const account = () =>
      t.db.query('select full_name, preferred_language from users where id = $1', [users.parentOne]);
    const before = (await account()).rows;
    await expect(
      runUnitOfWork(t.db, users.parentOne, async (tx) => {
        await tx.query("update users set full_name = 'Sample Changed Name' where id = $1", [users.parentOne]);
        await audit.record(tx, origin('audit-test-statement-failed'), {
          action: 'user.update',
          outcome: 'success',
          entityType: 'user',
          entityId: users.parentOne,
        });
        // Refused by the database (check constraint): the whole unit of work is rolled back.
        await tx.query("update users set preferred_language = 'xx' where id = $1", [users.parentOne]);
      }),
    ).rejects.toMatchObject({ code: '23514' });
    expect((await account()).rows).toEqual(before);
    expect(await entriesFor('audit-test-statement-failed')).toEqual([]);
  });

  it('records a denied request in a transaction of its own', async () => {
    await audit.recordDenied(origin('audit-test-denied'), {
      action: 'patient.read',
      entityType: 'patient_profile',
      patientId: '00000000-9999-4000-8000-000000000002',
    });
    expect(await entriesFor('audit-test-denied')).toMatchObject([
      { action: 'patient.read', outcome: 'denied', patient_id: '00000000-9999-4000-8000-000000000002' },
    ]);
  });

  it('refuses an action that is not domain.verb', async () => {
    await expect(
      t.db.transaction((tx) =>
        audit.record(tx, origin('audit-test-bad'), { action: 'Invite', outcome: 'success' }),
      ),
    ).rejects.toThrow('domain.verb');
  });

  it('takes the actor, request id and client address from the request', () => {
    const request = {
      ip: '::ffff:198.51.100.20',
      requestId: 'request-1234',
      user: { id: users.parentOne, accountType: 'parent' },
    } as unknown as RequestContext;
    expect(auditOriginOf(request)).toEqual({
      actorUserId: users.parentOne,
      actorAccountType: 'parent',
      requestId: 'request-1234',
      ipAddress: '198.51.100.20',
    });
    expect(auditOriginOf({} as RequestContext)).toEqual({
      actorUserId: null,
      actorAccountType: null,
      requestId: null,
      ipAddress: null,
    });
  });
});
