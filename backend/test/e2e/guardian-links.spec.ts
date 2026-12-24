import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { consentDocuments, guardianLinks, patients, users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Link {
  id: string;
  version: number;
  status: string;
  isPrimary: boolean;
  requestedByParent: boolean;
  permissions: Record<string, boolean>;
  patient: { id: string; isMinor: boolean };
  parent: { userId: string; email: string };
  verification: { method: string; note: string | null; verifiedBy: string | null } | null;
  rejectedReason: string | null;
  revocation: { revokedBy: string | null; reason: string | null } | null;
  history: Array<{ action: string; actorName: string | null }>;
}

const verification = { method: 'in_person_documents', note: 'Birth certificate and photo ID seen.' };

describe('Guardian verification (ADM-03, PRD §7.5)', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let frontDesk: string;
  let parentTwo: string;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    frontDesk = api.token(subjects.frontDesk);
    parentTwo = api.token(subjects.parentTwo);
    // Seed 0002 leaves Parent Two's documents pending on purpose.
    await t.db.query(
      `insert into consent_records (user_id, consent_document_id, decision, method)
       values ($1, $2, 'granted', 'in_app'), ($1, $3, 'granted', 'in_app')`,
      [users.parentTwo, consentDocuments.privacyNotice, consentDocuments.terms],
    );
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  const link = async (id: string) => (await api.get(`/admin/guardian-links/${id}`, frontDesk)).body as Link;
  const capability = async (userId: string, patientId: string, name: string | null) =>
    (
      await t.db.query<{ allowed: boolean }>('select is_verified_guardian($1, $2, $3) as allowed', [
        userId,
        patientId,
        name,
      ])
    ).rows[0]!.allowed;
  const childIds = async (token: string) =>
    ((await api.get('/parent/children', token)).body as { items: Array<{ patientId: string }> }).items.map(
      (child) => child.patientId,
    );

  describe('access', () => {
    it.each([
      ['get', '/admin/guardian-links'],
      ['get', `/admin/guardian-links/${guardianLinks.childTwoParentTwo}`],
      ['post', `/admin/guardian-links/${guardianLinks.childTwoParentTwo}/verify`],
      ['post', `/admin/guardian-links/${guardianLinks.childTwoParentTwo}/reject`],
      ['post', `/admin/guardian-links/${guardianLinks.childOneParentOne}/revoke`],
      ['patch', `/admin/guardian-links/${guardianLinks.childOneParentOne}`],
    ] as const)('%s %s needs guardians.verify', async (method, path) => {
      const send = (token?: string) =>
        method === 'get'
          ? api.get(path, token)
          : method === 'post'
            ? api.post(path, token, {})
            : api.patch(path, token, {});
      expectProblem(await send(), 401, 'authentication_required');
      for (const subject of [
        subjects.superAdmin,
        subjects.clinicalDirector,
        subjects.speechTherapist,
        subjects.parentOne,
      ]) {
        expectProblem(await send(api.token(subject)), 403, 'forbidden');
      }
    });
  });

  describe('the queue', () => {
    it('lists pending requests oldest first with what the family submitted', async () => {
      const response = await api.get('/admin/guardian-links?status=pending', frontDesk);
      expect(response.status).toBe(200);
      const { items } = response.body as { items: Link[] };
      expect(items.map((item) => item.id)).toEqual([guardianLinks.childTwoParentTwo]);
      expect(items[0]).toMatchObject({
        status: 'pending',
        requestedByParent: true,
        relationship: 'father',
        patient: {
          id: patients.childTwo,
          displayName: 'Sample Child Two',
          isMinor: true,
          status: 'prospective',
        },
        parent: { userId: users.parentTwo, fullName: 'Sample Parent Two', email: 'parent.two@example.com' },
        verification: null,
      });

      const all = (await api.get('/admin/guardian-links?limit=2', frontDesk)).body as {
        items: Link[];
        nextCursor: string;
      };
      expect(all.items).toHaveLength(2);
      const rest = (await api.get(`/admin/guardian-links?limit=10&cursor=${all.nextCursor}`, frontDesk))
        .body as {
        items: Link[];
        nextCursor: string | null;
      };
      expect([...all.items, ...rest.items].map((item) => item.id).sort()).toEqual(
        Object.values(guardianLinks).sort(),
      );
      expect(rest.nextCursor).toBeNull();

      const byEmail = (await api.get('/admin/guardian-links?q=parent.three', frontDesk)).body as {
        items: Link[];
      };
      expect(byEmail.items.map((item) => item.id).sort()).toEqual(
        [guardianLinks.childThreeParentThree, guardianLinks.childFourParentThree].sort(),
      );
      const byPatient = (await api.get(`/admin/guardian-links?patientId=${patients.childOne}`, frontDesk))
        .body as {
        items: Link[];
      };
      expect(byPatient.items.map((item) => item.id)).toEqual([guardianLinks.childOneParentOne]);
      expectProblem(await api.get('/admin/guardian-links?status=lost', frontDesk), 422, 'validation_failed');
      expectProblem(await api.get('/admin/guardian-links?cursor=bogus', frontDesk), 400, 'bad_request');
      expectProblem(
        await api.get('/admin/guardian-links/00000000-0000-4000-8000-000000000000', frontDesk),
        404,
        'not_found',
      );
    });
  });

  describe('verification', () => {
    it('needs a method and a note', async () => {
      const path = `/admin/guardian-links/${guardianLinks.childTwoParentTwo}/verify`;
      for (const body of [
        {},
        { method: 'in_person_documents' },
        { method: 'in_person_documents', note: 'ok' },
        { method: 'phone_call', note: verification.note },
        { ...verification, validUntil: '2000-01-01' },
        { ...verification, canBook: 'yes' },
      ]) {
        expectProblem(await api.post(path, frontDesk, body), 422, 'validation_failed');
      }
      expect((await link(guardianLinks.childTwoParentTwo)).status).toBe('pending');
    });

    it('records who verified how, sets each capability on its own and opens the child', async () => {
      expectProblem(await api.get(`/parent/children/${patients.childTwo}`, parentTwo), 404, 'not_found');
      const response = await api.post(
        `/admin/guardian-links/${guardianLinks.childTwoParentTwo}/verify`,
        frontDesk,
        {
          ...verification,
          canBook: false,
          canManageBilling: false,
        },
      );
      expect(response.status).toBe(200);
      const verified = response.body as Link;
      expect(response.headers.etag).toBe(`"${verified.version}"`);
      expect(verified).toMatchObject({
        status: 'verified',
        isPrimary: true,
        permissions: {
          canBook: false,
          canViewClinicalReports: true,
          canMessage: true,
          canManageBilling: false,
        },
        verification: {
          method: 'in_person_documents',
          note: verification.note,
          verifiedBy: 'Sample Front Desk',
        },
        history: [{ action: 'guardian_link.verify', actorName: 'Sample Front Desk' }],
      });
      // The four flags are checked one by one by the database.
      expect(await capability(users.parentTwo, patients.childTwo, 'book')).toBe(false);
      expect(await capability(users.parentTwo, patients.childTwo, 'view_clinical_reports')).toBe(true);
      expect(await capability(users.parentTwo, patients.childTwo, 'message')).toBe(true);
      expect(await capability(users.parentTwo, patients.childTwo, 'manage_billing')).toBe(false);

      const profile = await api.get(`/parent/children/${patients.childTwo}`, parentTwo);
      expect(profile.status).toBe(200);
      expect(profile.body).toMatchObject({
        status: 'prospective',
        patientNumber: null,
        permissions: {
          canBook: false,
          canViewClinicalReports: true,
          canMessage: true,
          canManageBilling: false,
        },
      });
      const audit = await t.db.query<{ actor_user_id: string; patient_id: string; details: unknown }>(
        `select actor_user_id, patient_id, details from audit_logs where action = 'guardian_link.verify'`,
      );
      expect(audit.rows).toEqual([
        {
          actor_user_id: users.frontDesk,
          patient_id: patients.childTwo,
          details: { from: 'pending', method: 'in_person_documents', isPrimary: true },
        },
      ]);
      expectProblem(
        await api.post(
          `/admin/guardian-links/${guardianLinks.childTwoParentTwo}/verify`,
          frontDesk,
          verification,
        ),
        409,
        'invalid_status_change',
      );
    });

    it('allows several guardians, one of them primary', async () => {
      const added = await api.post(`/admin/patients/${patients.childTwo}/guardian-links`, frontDesk, {
        parentEmail: 'parent.three@example.com',
        relationship: 'grandparent',
      });
      expect(added.status).toBe(201);
      const second = added.body as Link;
      // A link the clinic added is not shown to the parent before verification (decision 10).
      expect(await childIds(api.token(subjects.parentThree))).not.toContain(patients.childTwo);
      expect(
        (
          (await api.get('/parent/dashboard', api.token(subjects.parentThree))).body as {
            children: Array<{ patientId: string }>;
          }
        ).children.map((child) => child.patientId),
      ).not.toContain(patients.childTwo);

      const path = `/admin/guardian-links/${second.id}/verify`;
      expectProblem(await api.post(path, frontDesk, { ...verification, isPrimary: true }), 409, 'conflict');
      const verified = await api.post(path, frontDesk, { ...verification, method: 'existing_clinic_record' });
      expect(verified.status).toBe(200);
      expect(verified.body).toMatchObject({ isPrimary: false, requestedByParent: false });
      expect((await link(second.id)).history.map((event) => event.action)).toEqual([
        'guardian_link.create',
        'guardian_link.verify',
      ]);
      expect(await childIds(api.token(subjects.parentThree))).toContain(patients.childTwo);
      expect(
        (
          (await api.get(`/parent/children/${patients.childTwo}`, parentTwo)).body as {
            otherGuardians: unknown;
          }
        ).otherGuardians,
      ).toEqual([{ name: 'Sample Parent Three', relationship: 'grandparent' }]);
    });
  });

  describe('changes to capabilities', () => {
    it('changes one flag at a time with If-Match', async () => {
      const before = await link(guardianLinks.childOneParentOne);
      const path = `/admin/guardian-links/${guardianLinks.childOneParentOne}`;
      expectProblem(await api.patch(path, frontDesk, { canMessage: false }), 428, 'precondition_required');
      expectProblem(
        await api.patch(path, frontDesk, { canMessage: false }, { 'If-Match': `"${before.version + 1}"` }),
        412,
        'precondition_failed',
      );
      const updated = await api.patch(
        path,
        frontDesk,
        { canMessage: false },
        { 'If-Match': `"${before.version}"` },
      );
      expect(updated.status).toBe(200);
      expect(updated.headers.etag).toBe(`"${before.version + 1}"`);
      expect((updated.body as Link).permissions).toEqual({
        canBook: true,
        canViewClinicalReports: true,
        canMessage: false,
        canManageBilling: true,
      });
      expect(await capability(users.parentOne, patients.childOne, 'message')).toBe(false);
      expect(await capability(users.parentOne, patients.childOne, 'book')).toBe(true);
      expect(await capability(users.parentOne, patients.childOne, null)).toBe(true);
      for (const body of [
        {},
        { canMessage: null },
        { relationship: 'neighbour' },
        { validUntil: '2000-01-01' },
      ]) {
        expectProblem(
          await api.patch(path, frontDesk, body, { 'If-Match': `"${before.version + 1}"` }),
          422,
          'validation_failed',
        );
      }
      const audit = await t.db.query<{ details: unknown }>(
        `select details from audit_logs where action = 'guardian_link.update' and entity_id = $1`,
        [guardianLinks.childOneParentOne],
      );
      expect(audit.rows).toEqual([{ details: { from: 'verified', fields: 'canMessage' } }]);
    });
  });

  describe('revocation and rejection', () => {
    it('revokes at once: the next request is refused', async () => {
      const path = `/admin/guardian-links/${guardianLinks.childTwoParentTwo}/revoke`;
      expectProblem(await api.post(path, frontDesk, {}), 422, 'validation_failed');
      expect((await api.get(`/parent/children/${patients.childTwo}`, parentTwo)).status).toBe(200);
      const response = await api.post(path, frontDesk, { reason: 'Court order received.' });
      expect(response.status).toBe(200);
      expect(response.body).toMatchObject({
        status: 'revoked',
        revocation: { revokedBy: 'Sample Front Desk', reason: 'Court order received.' },
      });
      expectProblem(await api.get(`/parent/children/${patients.childTwo}`, parentTwo), 404, 'not_found');
      expect(await childIds(parentTwo)).toEqual([]);
      expect((await api.get('/parent/dashboard', parentTwo)).body).toEqual({ children: [], selected: null });

      expectProblem(
        await api.post(path, frontDesk, { reason: 'Court order received.' }),
        409,
        'invalid_status_change',
      );
      expectProblem(
        await api.post(
          `/admin/guardian-links/${guardianLinks.childTwoParentTwo}/verify`,
          frontDesk,
          verification,
        ),
        409,
        'invalid_status_change',
      );
      const revoked = await link(guardianLinks.childTwoParentTwo);
      expectProblem(
        await api.patch(
          `/admin/guardian-links/${guardianLinks.childTwoParentTwo}`,
          frontDesk,
          { canBook: true },
          { 'If-Match': `"${revoked.version}"` },
        ),
        409,
        'invalid_status_change',
      );
      expectProblem(
        await api.post(`/admin/guardian-links/${guardianLinks.childOneParentOne}/reject`, frontDesk, {
          reason: 'Already verified.',
        }),
        409,
        'invalid_status_change',
      );
    });

    it('rejects a pending registration with a reason; the decision is final', async () => {
      const registered = await api.post('/parent/children', api.token(subjects.parentOne), {
        firstName: 'Sample',
        lastName: 'Child Six',
        dateOfBirth: '2020-07-07',
        preferredLanguage: 'en',
        relationship: 'legal_guardian',
      });
      const patientId = (registered.body as { patientId: string }).patientId;
      const pending = (
        (await api.get(`/admin/guardian-links?patientId=${patientId}`, frontDesk)).body as { items: Link[] }
      ).items[0]!;
      expect(pending).toMatchObject({ status: 'pending', requestedByParent: true });
      const path = `/admin/guardian-links/${pending.id}/reject`;
      expectProblem(await api.post(path, frontDesk, { reason: 'no' }), 422, 'validation_failed');
      const rejected = await api.post(path, frontDesk, { reason: 'The documents did not match.' });
      expect(rejected.body).toMatchObject({
        status: 'rejected',
        rejectedReason: 'The documents did not match.',
        history: [{ action: 'child.register' }, { action: 'guardian_link.reject' }],
      });
      expectProblem(await api.post(path, frontDesk, { reason: 'Again.' }), 409, 'invalid_status_change');
      expectProblem(
        await api.post(`/admin/guardian-links/${pending.id}/verify`, frontDesk, verification),
        409,
        'invalid_status_change',
      );
      expect(await capability(users.parentOne, patientId, null)).toBe(false);
    });

    it('verifies nothing for a deactivated parent account', async () => {
      const added = await api.post(`/admin/patients/${patients.childFour}/guardian-links`, frontDesk, {
        parentEmail: 'parent.two@example.com',
        relationship: 'other_family',
      });
      expect(added.status).toBe(201);
      await t.db.query(
        `update users set status = 'deactivated', deactivated_at = now(), deactivation_reason = 'Synthetic test.'
          where id = $1`,
        [users.parentTwo],
      );
      expectProblem(
        await api.post(`/admin/guardian-links/${(added.body as Link).id}/verify`, frontDesk, verification),
        409,
        'account_deactivated',
      );
      expectProblem(
        await api.post(`/admin/patients/${patients.childThree}/guardian-links`, frontDesk, {
          parentEmail: 'parent.two@example.com',
          relationship: 'other_family',
        }),
        409,
        'account_deactivated',
      );
    });
  });
});
