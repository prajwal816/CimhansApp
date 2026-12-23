-- SYNTHETIC DEMONSTRATION DATA — local, test and staging environments only (see 0001).
--
-- M03 dashboards. A second family whose child is cared for by another therapist, so that each
-- dashboard can be checked for what it must not show, and a parent with two children for the
-- child switcher. Dates and times are relative to the day the seed runs (clinic time).
--
--   Sample Parent Three (consents accepted): verified guardian of Sample Child Three (active,
--     assigned to the trainee therapist) and Sample Child Four (active, no therapist yet).
--   Appointments: Child Three today 15:00 (confirmed) and on Wednesday of this week 11:00
--     (cancelled by the clinic); Child One a request for the Monday after next, 11:00 (pending).
--   A daily activity for Child Three: yesterday's submitted and waiting for review, today's due.
--   An administrative and a clinical escalation, a privacy request, a staff announcement.
--
-- Additional ids: 0012 escalations, 0013 privacy requests, 0014 announcements.

do $$
begin
  if coalesce(current_setting('app.environment', true), '') not in ('local', 'test', 'staging') then
    raise exception 'synthetic demo data is refused in environment "%"',
      coalesce(current_setting('app.environment', true), 'unset');
  end if;
end;
$$;

-- ─── Family ──────────────────────────────────────────────────────────────
insert into users (id, auth_subject, account_type, email, email_verified_at, full_name, status) values
  ('00000000-0001-4000-8000-000000000009', 'dev-parent-three', 'parent', 'parent.three@example.com', now(),
   'Sample Parent Three', 'active');

insert into user_roles (user_id, role_id, granted_by)
select '00000000-0001-4000-8000-000000000009', id, null from roles where key = 'parent';

insert into parent_profiles (id, user_id, city, state) values
  ('00000000-0004-4000-8000-000000000009', '00000000-0001-4000-8000-000000000009', 'Hyderabad', 'Telangana');

insert into consent_records (user_id, consent_document_id, decision, method) values
  ('00000000-0001-4000-8000-000000000009', '00000000-000f-4000-8000-000000000001', 'granted', 'in_app'),
  ('00000000-0001-4000-8000-000000000009', '00000000-000f-4000-8000-000000000002', 'granted', 'in_app');

insert into patient_profiles (id, branch_id, first_name, last_name, date_of_birth, registered_by_user_id)
select v.id::uuid, b.id, 'Sample', v.last_name, (clinic_today() - v.age)::date, '00000000-0001-4000-8000-000000000009'
from clinic_branches b
cross join (values
  ('00000000-0005-4000-8000-000000000003', 'Child Three', interval '7 years 1 month'),
  ('00000000-0005-4000-8000-000000000004', 'Child Four', interval '3 years 10 months')
) as v (id, last_name, age)
where b.code = 'nizampet';

insert into guardian_relationships (id, patient_id, parent_profile_id, relationship, is_primary) values
  ('00000000-0006-4000-8000-000000000003', '00000000-0005-4000-8000-000000000003', '00000000-0004-4000-8000-000000000009', 'father', true),
  ('00000000-0006-4000-8000-000000000004', '00000000-0005-4000-8000-000000000004', '00000000-0004-4000-8000-000000000009', 'father', true);

update guardian_relationships
   set verification_status = 'verified', verification_method = 'in_person_documents',
       verified_by = '00000000-0001-4000-8000-000000000002', verified_at = now()
 where id in ('00000000-0006-4000-8000-000000000003', '00000000-0006-4000-8000-000000000004');

update patient_profiles
   set status = 'active', patient_number = next_patient_number(),
       activated_at = now(), activated_by = '00000000-0001-4000-8000-000000000002'
 where id = '00000000-0005-4000-8000-000000000003';
update patient_profiles
   set status = 'active', patient_number = next_patient_number(),
       activated_at = now(), activated_by = '00000000-0001-4000-8000-000000000002'
 where id = '00000000-0005-4000-8000-000000000004';

insert into consent_records (user_id, patient_id, consent_document_id, decision, method) values
  ('00000000-0001-4000-8000-000000000009', '00000000-0005-4000-8000-000000000003',
   '00000000-000f-4000-8000-000000000003', 'granted', 'in_app');

-- ─── Care: Child Three with the trainee therapist ────────────────────────
insert into patient_service_enrollments (patient_id, service_id, enrolled_on, enrolled_by)
select '00000000-0005-4000-8000-000000000003', id, clinic_today() - 20, '00000000-0001-4000-8000-000000000003'
from services where code = 'behaviour_therapy';

insert into therapist_assignments (id, patient_id, therapist_profile_id, service_id, starts_on, assigned_by)
select '00000000-0007-4000-8000-000000000002', '00000000-0005-4000-8000-000000000003',
       '00000000-0003-4000-8000-000000000006', id, clinic_today() - 20, '00000000-0001-4000-8000-000000000003'
from services where code = 'behaviour_therapy';

insert into appointments (id, branch_id, patient_id, service_id, therapist_profile_id, mode, starts_at, ends_at,
                          status, booked_via, requested_by_user_id, confirmed_at, confirmed_by)
select v.id::uuid, b.id, '00000000-0005-4000-8000-000000000003', s.id, '00000000-0003-4000-8000-000000000006',
       'in_person', v.starts_at, v.starts_at + interval '60 minutes', 'confirmed', 'front_desk',
       '00000000-0001-4000-8000-000000000002', now(), '00000000-0001-4000-8000-000000000002'
from clinic_branches b
cross join services s
cross join (values
  ('00000000-0008-4000-8000-000000000003', ((clinic_today()::timestamp + time '15:00') at time zone 'Asia/Kolkata')),
  ('00000000-0008-4000-8000-000000000004',
   ((date_trunc('week', clinic_today()::timestamp) + interval '2 days' + time '11:00') at time zone 'Asia/Kolkata'))
) as v (id, starts_at)
where b.code = 'nizampet' and s.code = 'behaviour_therapy';

update appointments
   set status = 'cancelled', cancelled_at = now(), cancelled_by = '00000000-0001-4000-8000-000000000002',
       cancellation_reason_code = 'clinic_request'
 where id = '00000000-0008-4000-8000-000000000004';

-- Parent One asks for another speech session (a request the front desk has not confirmed yet).
-- The hold is a development value, not the booking policy (D4).
insert into appointments (id, branch_id, patient_id, service_id, therapist_profile_id, mode, starts_at, ends_at,
                          status, booked_via, requested_by_user_id, hold_expires_at)
select '00000000-0008-4000-8000-000000000005', b.id, '00000000-0005-4000-8000-000000000001', s.id,
       '00000000-0003-4000-8000-000000000005', 'in_person', v.starts_at, v.starts_at + interval '45 minutes',
       'pending', 'parent_app', '00000000-0001-4000-8000-000000000007', now() + interval '7 days'
from clinic_branches b
cross join services s
cross join (values
  (((date_trunc('week', clinic_today()::timestamp) + interval '14 days' + time '11:00') at time zone 'Asia/Kolkata'))
) as v (starts_at)
where b.code = 'nizampet' and s.code = 'speech_language_therapy';

-- A daily activity from yesterday to five days ahead; yesterday's was done in part and waits for review.
insert into therapy_tasks (id, patient_id, therapist_profile_id, title, category, instructions,
                           frequency, starts_on, ends_on, status, assigned_at, created_by)
values ('00000000-000b-4000-8000-000000000002', '00000000-0005-4000-8000-000000000003',
        '00000000-0003-4000-8000-000000000006', 'Sample calm-down routine', 'emotional_wellbeing',
        'Synthetic instructions: practise the calm-down routine together once a day.',
        'daily', clinic_today() - 1, clinic_today() + 5, 'assigned', now(), '00000000-0001-4000-8000-000000000006');

insert into task_occurrences (task_id, sequence, due_at)
select '00000000-000b-4000-8000-000000000002', n,
       ((clinic_today() - 1 + (n - 1))::timestamp + time '20:00') at time zone 'Asia/Kolkata'
from generate_series(1, 7) as n;

insert into task_submissions (id, occurrence_id, submitted_by, completion_status, completed_on, observations)
select '00000000-0011-4000-8000-000000000002', id, '00000000-0001-4000-8000-000000000009', 'partly_done',
       clinic_today() - 1, 'Synthetic observation: practised for a few minutes.'
from task_occurrences where task_id = '00000000-000b-4000-8000-000000000002' and sequence = 1;

update task_occurrences set status = 'submitted'
 where task_id = '00000000-000b-4000-8000-000000000002' and sequence = 1;
update therapy_tasks set status = 'in_progress' where id = '00000000-000b-4000-8000-000000000002';

-- ─── Queues and notices ──────────────────────────────────────────────────
insert into escalations (id, kind, raised_by, summary) values
  ('00000000-0012-4000-8000-000000000001', 'administrative', '00000000-0001-4000-8000-000000000002',
   'Synthetic escalation: a sample administrative matter for development.');
insert into escalations (id, kind, patient_id, raised_by, summary) values
  ('00000000-0012-4000-8000-000000000002', 'clinical', '00000000-0005-4000-8000-000000000001',
   '00000000-0001-4000-8000-000000000005', 'Synthetic escalation: a sample clinical matter for development.');

insert into privacy_requests (id, user_id, kind, due_at) values
  ('00000000-0013-4000-8000-000000000001', '00000000-0001-4000-8000-000000000009', 'access', now() + interval '30 days');

insert into announcements (id, title, body, audience, created_by) values
  ('00000000-0014-4000-8000-000000000001', 'Sample staff announcement',
   'Synthetic announcement text for staff, for development.', 'staff', '00000000-0001-4000-8000-000000000003');
update announcements set status = 'published', published_by = '00000000-0001-4000-8000-000000000003', published_at = now()
 where id = '00000000-0014-4000-8000-000000000001';
