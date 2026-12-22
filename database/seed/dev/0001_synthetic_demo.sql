-- SYNTHETIC DEMONSTRATION DATA — local, test and staging environments only.
--
-- Every person here is fictional ("Sample …", @example.com addresses, no phone numbers).
-- Never add real patient, parent or employee information to this file or to any environment
-- other than production. Durations set below are development values, not CIMHANS policy.
--
-- The data is created through the same rules the application must follow (triggers enforce
-- them), so this file also exercises the database rules end to end.
--
-- Fixed ids: 00000000-TTTT-4000-8000-0000000000NN, where TTTT is the entity type:
--   0001 users  0002 employees  0003 therapist profiles  0004 parent profiles  0005 patients
--   0006 guardian links  0007 assignments  0008 appointments  0009 plans  000a goals  000b tasks
--   000c resources  000d notes  000e conversations  000f consent documents  0010 reports
--   0011 submissions

do $$
begin
  if coalesce(current_setting('app.environment', true), '') not in ('local', 'test', 'staging') then
    raise exception 'synthetic demo data is refused in environment "%"',
      coalesce(current_setting('app.environment', true), 'unset');
  end if;
end;
$$;

-- ─── Accounts ────────────────────────────────────────────────────────────
insert into users (id, auth_subject, account_type, email, email_verified_at, full_name, status, mfa_enrolled_at) values
  ('00000000-0001-4000-8000-000000000001', 'dev-super-admin',       'admin',     'super.admin@example.com',       now(), 'Sample Super Admin',       'active', now()),
  ('00000000-0001-4000-8000-000000000002', 'dev-front-desk',        'admin',     'front.desk@example.com',        now(), 'Sample Front Desk',        'active', now()),
  ('00000000-0001-4000-8000-000000000003', 'dev-clinic-admin',      'admin',     'clinic.admin@example.com',      now(), 'Sample Clinic Admin',      'active', now()),
  ('00000000-0001-4000-8000-000000000004', 'dev-clinical-director', 'therapist', 'clinical.director@example.com', now(), 'Sample Clinical Director', 'active', now()),
  ('00000000-0001-4000-8000-000000000005', 'dev-speech-therapist',  'therapist', 'speech.therapist@example.com',  now(), 'Sample Speech Therapist',  'active', now()),
  ('00000000-0001-4000-8000-000000000006', 'dev-trainee-therapist', 'therapist', 'trainee.therapist@example.com', now(), 'Sample Trainee Therapist', 'active', now()),
  ('00000000-0001-4000-8000-000000000007', 'dev-parent-one',        'parent',    'parent.one@example.com',        now(), 'Sample Parent One',        'active', null),
  ('00000000-0001-4000-8000-000000000008', 'dev-parent-two',        'parent',    'parent.two@example.com',        now(), 'Sample Parent Two',        'active', null);

-- Bootstrap grants (granted_by null) are only for the first super admin, the first clinical
-- director and parent self-registration; everything else is granted by an authorised person.
insert into user_roles (user_id, role_id, granted_by)
select v.user_id::uuid, r.id, v.granted_by::uuid
from (values
  ('00000000-0001-4000-8000-000000000001', 'super_admin',  null),
  ('00000000-0001-4000-8000-000000000002', 'front_desk',   '00000000-0001-4000-8000-000000000001'),
  ('00000000-0001-4000-8000-000000000003', 'clinic_admin', '00000000-0001-4000-8000-000000000001'),
  ('00000000-0001-4000-8000-000000000004', 'therapist',    '00000000-0001-4000-8000-000000000001'),
  ('00000000-0001-4000-8000-000000000005', 'therapist',    '00000000-0001-4000-8000-000000000001'),
  ('00000000-0001-4000-8000-000000000006', 'therapist',    '00000000-0001-4000-8000-000000000001'),
  ('00000000-0001-4000-8000-000000000007', 'parent',       null),
  ('00000000-0001-4000-8000-000000000008', 'parent',       null)
) as v (user_id, role_key, granted_by)
join roles r on r.key = v.role_key;

-- ─── Employees and therapists ────────────────────────────────────────────
insert into employee_profiles (id, user_id, branch_id, employee_code, full_name, designation, directory_category,
                               is_clinical, bio, consultation_languages, directory_visible, directory_approved_by, directory_approved_at)
select v.id::uuid, v.user_id::uuid, b.id, v.code, v.full_name, v.designation, v.category, v.is_clinical, v.bio,
       v.languages::text[], v.visible, case when v.visible then '00000000-0001-4000-8000-000000000003'::uuid end,
       case when v.visible then now() end
from clinic_branches b
cross join (values
  ('00000000-0002-4000-8000-000000000002', '00000000-0001-4000-8000-000000000002', 'DEV-002', 'Sample Front Desk',
   'Front Desk Coordinator', 'administration', false, null, '{en,te}', false),
  ('00000000-0002-4000-8000-000000000004', '00000000-0001-4000-8000-000000000004', 'DEV-004', 'Sample Clinical Director',
   'Clinical Psychologist and Clinical Director', 'clinical_psychologist', true, 'Synthetic profile for development.', '{en,te,hi}', true),
  ('00000000-0002-4000-8000-000000000005', '00000000-0001-4000-8000-000000000005', 'DEV-005', 'Sample Speech Therapist',
   'Speech-Language Pathologist', 'speech_language_pathologist', true, 'Synthetic profile for development.', '{en,te}', true),
  ('00000000-0002-4000-8000-000000000006', '00000000-0001-4000-8000-000000000006', 'DEV-006', 'Sample Trainee Therapist',
   'Trainee Behaviour Therapist', 'behavioral_therapist', true, null, '{en}', false)
) as v (id, user_id, code, full_name, designation, category, is_clinical, bio, languages, visible)
where b.code = 'nizampet';

-- The first clinical director is approved by the bootstrap procedure (no approver exists yet).
insert into therapist_profiles (id, employee_profile_id, specializations, consultation_modes, is_supervisor,
                                clinical_access_approval_method, clinical_access_approved_at)
values ('00000000-0003-4000-8000-000000000004', '00000000-0002-4000-8000-000000000004',
        '{psychological_assessment,supervision}', '{in_person,online}', true, 'bootstrap', now());

insert into user_roles (user_id, role_id, granted_by)
select '00000000-0001-4000-8000-000000000004', id, null from roles where key = 'clinical_director';

-- Everyone else is approved by the clinical director (two-person rule).
insert into therapist_profiles (id, employee_profile_id, specializations, requires_supervision, supervisor_therapist_id,
                                clinical_access_approval_method, clinical_access_approved_by, clinical_access_approved_at)
values
  ('00000000-0003-4000-8000-000000000005', '00000000-0002-4000-8000-000000000005', '{speech_language}',
   false, null, 'clinical_director', '00000000-0001-4000-8000-000000000004', now()),
  ('00000000-0003-4000-8000-000000000006', '00000000-0002-4000-8000-000000000006', '{behaviour}',
   true, '00000000-0003-4000-8000-000000000004', 'clinical_director', '00000000-0001-4000-8000-000000000004', now());

insert into employee_credentials (employee_profile_id, credential_type, title, issuing_body, credential_number,
                                  verification_status, verified_by, verified_at, show_in_directory)
values ('00000000-0002-4000-8000-000000000005', 'degree', 'Sample degree in audiology and speech-language pathology',
        'Sample University', 'SAMPLE-0001', 'verified', '00000000-0001-4000-8000-000000000003', now(), true);

-- Development-only service configuration (not CIMHANS policy; fees stay unset).
update services set default_duration_minutes = 45, bookable_by_parent = true where code = 'speech_language_therapy';
update services set default_duration_minutes = 60 where code in ('psychological_assessment', 'individual_counselling', 'behaviour_therapy');

insert into employee_services (employee_profile_id, service_id)
select v.employee_id::uuid, s.id
from (values
  ('00000000-0002-4000-8000-000000000005', 'speech_language_therapy'),
  ('00000000-0002-4000-8000-000000000004', 'psychological_assessment'),
  ('00000000-0002-4000-8000-000000000004', 'individual_counselling'),
  ('00000000-0002-4000-8000-000000000006', 'behaviour_therapy')
) as v (employee_id, service_code)
join services s on s.code = v.service_code;

insert into availability (therapist_profile_id, branch_id, weekday, start_time, end_time, effective_from, created_by)
select v.therapist_id::uuid, b.id, v.weekday, v.start_time::time, v.end_time::time, clinic_today() - 30,
       '00000000-0001-4000-8000-000000000003'
from clinic_branches b
cross join (values
  ('00000000-0003-4000-8000-000000000005', 1, '10:00', '13:00'),
  ('00000000-0003-4000-8000-000000000005', 3, '10:00', '13:00'),
  ('00000000-0003-4000-8000-000000000005', 5, '10:00', '13:00'),
  ('00000000-0003-4000-8000-000000000004', 2, '14:00', '17:00'),
  ('00000000-0003-4000-8000-000000000004', 4, '14:00', '17:00')
) as v (therapist_id, weekday, start_time, end_time)
where b.code = 'nizampet';

-- ─── Families ────────────────────────────────────────────────────────────
insert into parent_profiles (id, user_id, city, state) values
  ('00000000-0004-4000-8000-000000000007', '00000000-0001-4000-8000-000000000007', 'Hyderabad', 'Telangana'),
  ('00000000-0004-4000-8000-000000000008', '00000000-0001-4000-8000-000000000008', 'Hyderabad', 'Telangana');

-- Children are registered by a parent as prospective patients.
insert into patient_profiles (id, branch_id, first_name, last_name, date_of_birth, registered_by_user_id)
select v.id::uuid, b.id, 'Sample', v.last_name, (clinic_today() - v.age)::date, v.registered_by::uuid
from clinic_branches b
cross join (values
  ('00000000-0005-4000-8000-000000000001', 'Child One', interval '6 years 3 months', '00000000-0001-4000-8000-000000000007'),
  ('00000000-0005-4000-8000-000000000002', 'Child Two', interval '4 years 8 months', '00000000-0001-4000-8000-000000000008')
) as v (id, last_name, age, registered_by)
where b.code = 'nizampet';

insert into guardian_relationships (id, patient_id, parent_profile_id, relationship, is_primary) values
  ('00000000-0006-4000-8000-000000000001', '00000000-0005-4000-8000-000000000001', '00000000-0004-4000-8000-000000000007', 'mother', true),
  ('00000000-0006-4000-8000-000000000002', '00000000-0005-4000-8000-000000000002', '00000000-0004-4000-8000-000000000008', 'father', true);

-- The front desk verifies Child One's guardian in person, then activates Child One.
-- Child Two stays prospective with a pending guardian link.
update guardian_relationships
   set verification_status = 'verified', verification_method = 'in_person_documents',
       verified_by = '00000000-0001-4000-8000-000000000002', verified_at = now()
 where id = '00000000-0006-4000-8000-000000000001';

update patient_profiles
   set status = 'active', patient_number = next_patient_number(),
       activated_at = now(), activated_by = '00000000-0001-4000-8000-000000000002'
 where id = '00000000-0005-4000-8000-000000000001';

-- ─── Care ────────────────────────────────────────────────────────────────
insert into patient_service_enrollments (patient_id, service_id, enrolled_on, enrolled_by)
select '00000000-0005-4000-8000-000000000001', id, clinic_today() - 30, '00000000-0001-4000-8000-000000000003'
from services where code = 'speech_language_therapy';

insert into therapist_assignments (id, patient_id, therapist_profile_id, service_id, starts_on, assigned_by)
select '00000000-0007-4000-8000-000000000001', '00000000-0005-4000-8000-000000000001',
       '00000000-0003-4000-8000-000000000005', id, clinic_today() - 30, '00000000-0001-4000-8000-000000000003'
from services where code = 'speech_language_therapy';

-- Last Monday's session (completed) and next Monday's (confirmed), 10:00–10:45 clinic time.
insert into appointments (id, branch_id, patient_id, service_id, therapist_profile_id, mode, starts_at, ends_at,
                          status, booked_via, requested_by_user_id, confirmed_at, confirmed_by)
select v.id::uuid, b.id, '00000000-0005-4000-8000-000000000001', s.id, '00000000-0003-4000-8000-000000000005',
       'in_person', v.starts_at, v.starts_at + interval '45 minutes', 'confirmed', 'front_desk',
       '00000000-0001-4000-8000-000000000002', now(), '00000000-0001-4000-8000-000000000002'
from clinic_branches b
cross join services s
cross join (values
  ('00000000-0008-4000-8000-000000000001',
   ((date_trunc('week', clinic_today()::timestamp) - interval '7 days' + time '10:00') at time zone 'Asia/Kolkata')),
  ('00000000-0008-4000-8000-000000000002',
   ((date_trunc('week', clinic_today()::timestamp) + interval '7 days' + time '10:00') at time zone 'Asia/Kolkata'))
) as v (id, starts_at)
where b.code = 'nizampet' and s.code = 'speech_language_therapy';

update appointments set status = 'checked_in', checked_in_at = starts_at - interval '5 minutes'
 where id = '00000000-0008-4000-8000-000000000001';
update appointments set status = 'in_progress', started_at = starts_at
 where id = '00000000-0008-4000-8000-000000000001';
update appointments set status = 'completed', completed_at = ends_at
 where id = '00000000-0008-4000-8000-000000000001';

-- Therapy plan: drafted, goals added, then approved by its (unsupervised) author.
insert into therapy_plans (id, patient_id, therapist_profile_id, service_id, title, parent_summary,
                           internal_observations, created_by)
select '00000000-0009-4000-8000-000000000001', '00000000-0005-4000-8000-000000000001',
       '00000000-0003-4000-8000-000000000005', id, 'Sample speech and language plan',
       'Synthetic summary for development: practising naming everyday objects at home.',
       'Synthetic internal observation for development only.', '00000000-0001-4000-8000-000000000005'
from services where code = 'speech_language_therapy';

insert into therapy_plan_goals (id, plan_id, description, parent_visible, parent_description, sort_order) values
  ('00000000-000a-4000-8000-000000000001', '00000000-0009-4000-8000-000000000001',
   'Sample goal: names common household objects in structured play.', true,
   'Naming everyday objects during play at home.', 1),
  ('00000000-000a-4000-8000-000000000002', '00000000-0009-4000-8000-000000000001',
   'Sample internal goal visible to the care team only.', false, null, 2);

update therapy_plans
   set status = 'active', approved_by = '00000000-0001-4000-8000-000000000005', approved_at = now(),
       starts_on = clinic_today() - 14, review_on = clinic_today() + 76
 where id = '00000000-0009-4000-8000-000000000001';

-- An approved resource (approved by the clinical director).
insert into resources (id, title, description, kind, external_url, created_by) values
  ('00000000-000c-4000-8000-000000000001', 'Sample picture cards', 'Synthetic resource for development.', 'link',
   'https://example.com/sample-picture-cards', '00000000-0001-4000-8000-000000000005');
update resources set status = 'approved', approved_by = '00000000-0001-4000-8000-000000000004', approved_at = now()
 where id = '00000000-000c-4000-8000-000000000001';

-- A daily home activity running from two days ago to four days ahead.
insert into therapy_tasks (id, patient_id, plan_id, goal_id, therapist_profile_id, title, category, instructions,
                           frequency, starts_on, ends_on, status, assigned_at, created_by)
values ('00000000-000b-4000-8000-000000000001', '00000000-0005-4000-8000-000000000001',
        '00000000-0009-4000-8000-000000000001', '00000000-000a-4000-8000-000000000001',
        '00000000-0003-4000-8000-000000000005', 'Sample picture naming practice', 'speech_language',
        'Synthetic instructions: spend ten minutes naming pictures together and note any new words.',
        'daily', clinic_today() - 2, clinic_today() + 4, 'assigned', now(), '00000000-0001-4000-8000-000000000005');

insert into task_resources (task_id, resource_id)
values ('00000000-000b-4000-8000-000000000001', '00000000-000c-4000-8000-000000000001');

insert into task_occurrences (task_id, sequence, due_at)
select '00000000-000b-4000-8000-000000000001', n,
       ((clinic_today() - 2 + (n - 1))::timestamp + time '20:00') at time zone 'Asia/Kolkata'
from generate_series(1, 7) as n;

-- Day 1: submitted by Parent One and acknowledged by the therapist. Day 2: overdue.
insert into task_submissions (id, occurrence_id, submitted_by, completion_status, completed_on, observations)
select '00000000-0011-4000-8000-000000000001', id, '00000000-0001-4000-8000-000000000007', 'done',
       clinic_today() - 2, 'Synthetic observation: practised for ten minutes.'
from task_occurrences where task_id = '00000000-000b-4000-8000-000000000001' and sequence = 1;

update task_occurrences set status = 'submitted'
 where task_id = '00000000-000b-4000-8000-000000000001' and sequence = 1;
update therapy_tasks set status = 'in_progress' where id = '00000000-000b-4000-8000-000000000001';

insert into task_feedback (occurrence_id, submission_id, author_user_id, kind, body)
select id, '00000000-0011-4000-8000-000000000001', '00000000-0001-4000-8000-000000000005', 'acknowledgement',
       'Synthetic feedback: thank you for practising.'
from task_occurrences where task_id = '00000000-000b-4000-8000-000000000001' and sequence = 1;

update task_occurrences set status = 'reviewed'
 where task_id = '00000000-000b-4000-8000-000000000001' and sequence = 1;
update task_occurrences set status = 'overdue', overdue_at = now()
 where task_id = '00000000-000b-4000-8000-000000000001' and sequence = 2;

-- A signed session note (author only) and a draft progress report.
insert into clinical_notes (id, patient_id, author_user_id, appointment_id, note_type, body, status, signed_at)
values ('00000000-000d-4000-8000-000000000001', '00000000-0005-4000-8000-000000000001',
        '00000000-0001-4000-8000-000000000005', '00000000-0008-4000-8000-000000000001', 'session',
        'Synthetic session note for development only.', 'signed', now());

insert into progress_reports (id, patient_id, therapist_profile_id, plan_id, title, period_start, period_end, body, created_by)
values ('00000000-0010-4000-8000-000000000001', '00000000-0005-4000-8000-000000000001',
        '00000000-0003-4000-8000-000000000005', '00000000-0009-4000-8000-000000000001',
        'Sample monthly progress update', clinic_today() - 30, clinic_today(),
        'Synthetic report text for development only.', '00000000-0001-4000-8000-000000000005');

-- ─── Communication ───────────────────────────────────────────────────────
insert into conversations (id, kind, patient_id, subject, created_by)
values ('00000000-000e-4000-8000-000000000001', 'guardian_therapist', '00000000-0005-4000-8000-000000000001',
        'Home practice', '00000000-0001-4000-8000-000000000007');

insert into conversation_participants (conversation_id, user_id, role) values
  ('00000000-000e-4000-8000-000000000001', '00000000-0001-4000-8000-000000000007', 'guardian'),
  ('00000000-000e-4000-8000-000000000001', '00000000-0001-4000-8000-000000000005', 'therapist');

insert into messages (conversation_id, sender_user_id, body, created_at) values
  ('00000000-000e-4000-8000-000000000001', '00000000-0001-4000-8000-000000000007',
   'Synthetic message from a parent.', now() - interval '2 hours'),
  ('00000000-000e-4000-8000-000000000001', '00000000-0001-4000-8000-000000000005',
   'Synthetic reply from the therapist.', now() - interval '1 hour');
update conversations set last_message_at = now() - interval '1 hour'
 where id = '00000000-000e-4000-8000-000000000001';

insert into notifications (user_id, category, event_type, title, body, link_path, patient_id)
values ('00000000-0001-4000-8000-000000000007', 'appointment', 'appointment.confirmed', 'Appointment confirmed',
        'Sample Child One''s appointment next Monday at 10:00 is confirmed.',
        '/parent/appointments/00000000-0008-4000-8000-000000000002', '00000000-0005-4000-8000-000000000001');

insert into announcements (title, body, audience, created_by) values
  ('Sample announcement', 'Synthetic announcement text for development.', 'parents', '00000000-0001-4000-8000-000000000003');
update announcements set status = 'published', published_by = '00000000-0001-4000-8000-000000000003', published_at = now()
 where title = 'Sample announcement';

-- ─── Consent (placeholder texts: NOT LEGAL TEXT, decision D9) ────────────
insert into consent_documents (id, kind, version, title, body) values
  ('00000000-000f-4000-8000-000000000001', 'privacy_notice', 1, 'Privacy notice (placeholder)',
   'NOT LEGAL TEXT. Placeholder privacy notice for development only.'),
  ('00000000-000f-4000-8000-000000000002', 'terms_of_use', 1, 'Terms of use (placeholder)',
   'NOT LEGAL TEXT. Placeholder terms of use for development only.'),
  ('00000000-000f-4000-8000-000000000003', 'treatment_consent', 1, 'Consent to assessment and therapy (placeholder)',
   'NOT LEGAL TEXT. Placeholder treatment consent for development only.');
update consent_documents set status = 'published', published_by = '00000000-0001-4000-8000-000000000001', published_at = now();

insert into consent_records (user_id, patient_id, consent_document_id, decision, method) values
  ('00000000-0001-4000-8000-000000000007', null, '00000000-000f-4000-8000-000000000001', 'granted', 'in_app'),
  ('00000000-0001-4000-8000-000000000007', null, '00000000-000f-4000-8000-000000000002', 'granted', 'in_app'),
  ('00000000-0001-4000-8000-000000000007', '00000000-0005-4000-8000-000000000001',
   '00000000-000f-4000-8000-000000000003', 'granted', 'in_app');
