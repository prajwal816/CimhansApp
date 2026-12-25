-- 0012 · Archiving a registration that was never activated (M04).
--
-- The lifecycle allows prospective → archived (PRD §7.6): staff archive a duplicate or withdrawn
-- registration (M04 decision 9). The check from 0003 required a patient number for every status
-- but prospective, so such a record could not be archived. An archived record that was never
-- activated now keeps no number; every patient who was activated keeps theirs for life.
alter table patient_profiles drop constraint patient_profiles_check;
alter table patient_profiles add constraint patient_profiles_activation_check check (
  status = 'prospective'
  or (patient_number is not null and activated_at is not null)
  or (status = 'archived' and patient_number is null and activated_at is null)
);
