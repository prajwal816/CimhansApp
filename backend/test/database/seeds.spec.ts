import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { seedDevelopmentData, seedReference } from '../../src/core/database/database-setup';
import { sqlDirectories } from '../../src/core/database/sql-paths';
import { createTestDatabase, inRollback, type TestDatabase } from '../helpers/test-database';

describe('seed data', () => {
  describe('reference data', () => {
    let testDb: TestDatabase;

    beforeAll(async () => {
      testDb = await createTestDatabase({ seeds: ['reference'] });
    });
    afterAll(() => testDb?.close());

    it('lists the clinic\u2019s services without inventing durations, fees or online booking', async () => {
      const services = await testDb.db.query<{
        code: string;
        division: string;
        default_duration_minutes: number | null;
        fee_paise: number | null;
        bookable_by_parent: boolean;
        bookable_for_prospective: boolean;
        is_clinical: boolean;
      }>(
        `select code, division, default_duration_minutes, fee_paise, bookable_by_parent, bookable_for_prospective,
                is_clinical
           from services`,
      );
      expect(services.rows).toHaveLength(24);
      expect(services.rows.filter((row) => row.division === 'child_development_centre')).toHaveLength(9);
      expect(services.rows.filter((row) => row.division === 'psychology_memory_clinic')).toHaveLength(7);
      // Training and research programmes (reference seed 0003): catalogue entries, never clinical.
      const programmes = services.rows.filter((row) =>
        ['training_internships', 'research_csr'].includes(row.division),
      );
      expect(programmes.map((row) => row.code).sort()).toEqual([
        'community_awareness',
        'corporate_wellness',
        'fellowships',
        'institutional_collaborations',
        'internships',
        'professional_training',
        'research_initiatives',
        'school_workshops',
      ]);
      expect(programmes.every((row) => !row.is_clinical)).toBe(true);
      for (const service of services.rows) {
        expect(service).toMatchObject({
          default_duration_minutes: null,
          fee_paise: null,
          bookable_by_parent: false,
          bookable_for_prospective: false,
        });
      }
    });

    it('sets opening hours for Monday to Saturday and every policy setting the app reads', async () => {
      const hours = await testDb.db.query<{ weekday: number }>(
        'select weekday from branch_hours order by weekday',
      );
      expect(hours.rows.map((row) => row.weekday)).toEqual([1, 2, 3, 4, 5, 6]);

      const settings = await testDb.db.query<{ key: string }>(
        'select key from system_settings where branch_id is null order by key',
      );
      expect(settings.rows.map((row) => row.key)).toEqual([
        'analytics.min_group_size',
        'booking.confirmation_required',
        'booking.hold_hours',
        'booking.max_days_ahead',
        'booking.min_lead_hours',
        'booking.parent_cancel_cutoff_hours',
        'break_glass.max_minutes',
        'clinic.consultation_modes',
        'clinic.details_confirmed',
        'clinic.languages',
        'clinic.name',
        'clinic.website',
        'files.max_bytes',
        'invitations.expiry_hours',
        'messaging.notice',
        'privacy.request_response_days',
        'reminders.appointment_offsets_minutes',
        'security.staff_idle_lock_minutes',
        'support.details_confirmed',
        'support.urgent_help',
        'tasks.default_due_time',
        'tasks.overdue_reminder',
      ]);
    });

    it('marks the clinic details and support content as not yet confirmed (D15, D12)', async () => {
      const { rows } = await testDb.db.query<{ key: string; value: unknown }>(
        `select key, value from system_settings
          where key in ('clinic.details_confirmed', 'support.details_confirmed', 'security.staff_idle_lock_minutes')
          order by key`,
      );
      expect(rows).toEqual([
        { key: 'clinic.details_confirmed', value: false },
        { key: 'security.staff_idle_lock_minutes', value: 30 },
        { key: 'support.details_confirmed', value: false },
      ]);
      // Two official sources give different PIN codes: none is chosen until CIMHANS confirms one.
      const branch = await testDb.db.query(
        `select address_line1, address_line2, city, state, postal_code, phone_e164 from clinic_branches`,
      );
      expect(branch.rows).toEqual([
        {
          address_line1: 'Plot No. 20, AS Raju Nagar, High Tension Line Road',
          address_line2: 'Nizampet Main Road, Prashant Nagar Colony, Kukatpally',
          city: 'Hyderabad',
          state: 'Telangana',
          postal_code: null,
          phone_e164: '+919515690010',
        },
      ]);
    });

    it('applies once: running it again changes nothing', async () => {
      const again = await seedReference(testDb.db);
      expect(again.applied).toEqual([]);
      expect(again.alreadyApplied).toEqual([
        '0001_clinic_reference.sql',
        '0002_clinic_contact_and_policies.sql',
        '0003_service_programmes.sql',
      ]);
    });

    it('never overwrites contact details the clinic has set', async () => {
      const t = await createTestDatabase();
      try {
        await t.db.exec(`insert into clinic_branches (code, name, postal_code, phone_e164)
                         values ('nizampet', 'Sample Branch', '500072', '+15555550100')`);
        await seedReference(t.db);
        const { rows } = await t.db.query(
          'select name, postal_code, phone_e164, address_line1 from clinic_branches',
        );
        expect(rows).toEqual([
          {
            name: 'Sample Branch',
            postal_code: '500072',
            phone_e164: '+15555550100',
            address_line1: 'Plot No. 20, AS Raju Nagar, High Tension Line Road',
          },
        ]);
      } finally {
        await t.close();
      }
    });

    it('creates no accounts, patients or clinical records', async () => {
      const counts = await testDb.db.query<{ users: number; patients: number; plans: number }>(
        `select (select count(*)::int from users) as users,
                (select count(*)::int from patient_profiles) as patients,
                (select count(*)::int from therapy_plans) as plans`,
      );
      expect(counts.rows[0]).toEqual({ users: 0, patients: 0, plans: 0 });
    });
  });

  describe('synthetic development data', () => {
    let testDb: TestDatabase;

    beforeAll(async () => {
      testDb = await createTestDatabase({ seeds: ['reference'] });
    });
    afterAll(() => testDb?.close());

    it('is never loaded in production', async () => {
      await expect(seedDevelopmentData(testDb.db, 'production')).rejects.toThrow(
        /never loaded in the production/,
      );
      const users = await testDb.db.query<{ n: number }>('select count(*)::int as n from users');
      expect(users.rows[0]!.n).toBe(0);
    });

    it('refuses to run when the environment is not declared, even if the SQL is run by hand', async () => {
      const file = path.join(sqlDirectories().devSeeds, '0001_synthetic_demo.sql');
      const sql = await readFile(file, 'utf8');
      await expect(inRollback(testDb.db, (tx) => tx.exec(sql))).rejects.toThrow(
        /refused in environment "unset"/,
      );
    });

    it('contains only fictional people: example.com addresses, "Sample" names and no phone numbers', async () => {
      await seedDevelopmentData(testDb.db, 'test');
      const users = await testDb.db.query<{ email: string; full_name: string; phone_e164: string | null }>(
        'select email, full_name, phone_e164 from users',
      );
      expect(users.rows.length).toBeGreaterThan(0);
      for (const user of users.rows) {
        expect(user.email).toMatch(/@example\.com$/);
        expect(user.full_name).toMatch(/^Sample /);
        expect(user.phone_e164).toBeNull();
      }
      const patients = await testDb.db.query<{ first_name: string }>(
        'select first_name from patient_profiles',
      );
      expect(patients.rows.length).toBeGreaterThan(0);
      for (const patient of patients.rows) {
        expect(patient.first_name).toBe('Sample');
      }
      const staff = await testDb.db.query<{
        full_name: string;
        work_email: string | null;
        work_phone_e164: string | null;
      }>('select full_name, work_email, work_phone_e164 from employee_profiles');
      expect(staff.rows.length).toBeGreaterThan(0);
      for (const employee of staff.rows) {
        expect(employee.full_name).toMatch(/^Sample /);
        expect(employee.work_email ?? 'none@example.com').toMatch(/@example\.com$/);
        expect(employee.work_phone_e164).toBeNull();
      }
    });
  });
});
