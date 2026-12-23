import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { announcements, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Page {
  items: Array<{ id: string; title: string; body: string; publishedAt: string; expiresAt: string | null }>;
  nextCursor: string | null;
}

describe('Announcements (GET /announcements)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;

  const titles = async (subject: string, query = '') =>
    ((await api.get(`/announcements${query}`, api.token(subject))).body as Page).items.map(
      (item) => item.title,
    );

  let published = 0;

  /**
   * Publishes an announcement as the clinic admin, optionally for a branch, from a later time or
   * until an earlier one. Publication times are a second apart, so the order is certain.
   */
  const publish = async (
    title: string,
    audience: string,
    options: { branch?: string; publishIn?: string; expiresIn?: string } = {},
  ) => {
    published += 1;
    await t.db.query(
      `insert into announcements (title, body, audience, created_by, branch_id)
       values ($1, 'Synthetic announcement text.', $2, $3, (select id from clinic_branches where code = $4))`,
      [title, audience, users.clinicAdmin, options.branch ?? null],
    );
    await t.db.query(
      `update announcements
          set status = 'published', published_by = $2, published_at = now() + make_interval(secs => $3),
              publish_at = now() + $4::interval, expires_at = now() + $5::interval
        where title = $1`,
      [title, users.clinicAdmin, published, options.publishIn ?? null, options.expiresIn ?? null],
    );
  };

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    await t.db.exec(
      `insert into clinic_branches (code, name) values ('sample-other', 'Sample Other Branch')`,
    );
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('shows each account type the announcements for its audience', async () => {
    const parent = await api.get('/announcements', api.token(subjects.parentOne));
    expect(parent.status).toBe(200);
    expect(parent.body).toEqual({
      items: [
        {
          id: expect.any(String) as unknown,
          title: 'Sample announcement',
          body: 'Synthetic announcement text for development.',
          publishedAt: expect.any(String) as unknown,
          expiresAt: null,
        },
      ],
      nextCursor: null,
    });
    for (const staff of [subjects.speechTherapist, subjects.frontDesk, subjects.superAdmin]) {
      const body = (await api.get('/announcements', api.token(staff))).body as Page;
      expect(body.items.map((item) => item.id)).toEqual([announcements.staff]);
    }
  });

  it('keeps drafts, future, expired and withdrawn ones and other audiences and branches out', async () => {
    await t.db.query(
      `insert into announcements (title, body, audience, created_by) values ('Sample draft', 'Synthetic.', 'everyone', $1)`,
      [users.clinicAdmin],
    );
    await publish('Sample for everyone', 'everyone');
    await publish('Sample later', 'everyone', { publishIn: '1 day' });
    await publish('Sample expired', 'everyone', { expiresIn: '-1 minute' });
    await publish('Sample withdrawn', 'everyone');
    await t.db.exec(`update announcements set status = 'withdrawn' where title = 'Sample withdrawn'`);
    await publish('Sample for therapists', 'therapists');
    await publish('Sample for admins', 'admins');
    await publish('Sample for the other branch', 'everyone', { branch: 'sample-other' });
    await publish('Sample for this branch', 'everyone', { branch: 'nizampet' });

    expect(await titles(subjects.parentOne)).toEqual([
      'Sample for this branch',
      'Sample for everyone',
      'Sample announcement',
    ]);
    expect(await titles(subjects.speechTherapist)).toEqual([
      'Sample for this branch',
      'Sample for therapists',
      'Sample for everyone',
      'Sample staff announcement',
    ]);
    expect(await titles(subjects.frontDesk)).toEqual([
      'Sample for this branch',
      'Sample for admins',
      'Sample for everyone',
      'Sample staff announcement',
    ]);
    // A parent's branches are those of the children (Parent Three's are at this branch too); a
    // staff member without an employee profile has no branch (the super admin).
    expect(await titles(subjects.superAdmin)).toEqual([
      'Sample for admins',
      'Sample for everyone',
      'Sample staff announcement',
    ]);
    expect(await titles(subjects.parentThree)).toEqual([
      'Sample for this branch',
      'Sample for everyone',
      'Sample announcement',
    ]);
  });

  it('pages through the list, newest first', async () => {
    const first = (await api.get('/announcements?limit=2', api.token(subjects.parentOne))).body as Page;
    expect(first.items.map((item) => item.title)).toEqual(['Sample for this branch', 'Sample for everyone']);
    expect(first.nextCursor).toEqual(expect.any(String));
    const second = (
      await api.get(`/announcements?limit=2&cursor=${first.nextCursor}`, api.token(subjects.parentOne))
    ).body as Page;
    expect(second).toEqual({
      items: [expect.objectContaining({ title: 'Sample announcement' })],
      nextCursor: null,
    });
    expectProblem(
      await api.get('/announcements?cursor=sample', api.token(subjects.parentOne)),
      400,
      'bad_request',
    );
    expectProblem(
      await api.get('/announcements?limit=0', api.token(subjects.parentOne)),
      422,
      'validation_failed',
    );
  });

  it('needs a signed-in account that has accepted the current documents', async () => {
    expectProblem(await api.get('/announcements'), 401, 'authentication_required');
    expectProblem(await api.get('/announcements', api.token(subjects.parentTwo)), 403, 'consent_required');
    expectProblem(
      await api.get('/announcements', api.token(subjects.frontDesk, { secondFactor: null })),
      403,
      'mfa_required',
    );
  });
});
