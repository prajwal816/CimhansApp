-- SYNTHETIC DEMONSTRATION DATA — local, test and staging environments only (see 0001).
--
-- M04: an employee without an account (to invite and approve), a published non-clinical profile,
-- readable specialisations for the directory, and a professional profile change waiting for
-- approval. Every person is fictional ("Sample …", @example.com, no phone numbers).
--
-- Fixed ids (0001's pattern): 0002 employees 07–08, 0003 therapist profile 07, 0015 profile change 1.

do $$
begin
  if coalesce(current_setting('app.environment', true), '') not in ('local', 'test', 'staging') then
    raise exception 'synthetic demonstration data is refused in environment "%"',
      coalesce(current_setting('app.environment', true), 'unset');
  end if;
end;
$$;

-- Specialisations as families read them in the directory (0001 used internal words).
update therapist_profiles set specializations = '{Psychological assessment,Clinical supervision}'
 where id = '00000000-0003-4000-8000-000000000004';
update therapist_profiles set specializations = '{Speech and language,Early communication}'
 where id = '00000000-0003-4000-8000-000000000005';
update therapist_profiles set specializations = '{Behaviour support}'
 where id = '00000000-0003-4000-8000-000000000006';

-- Sample Occupational Therapist: a clinical employee with no account yet. Not in the directory,
-- no clinical access: onboarding (invitation, clinical director approval, publication) is shown
-- with this profile.
insert into employee_profiles (id, branch_id, employee_code, full_name, designation, directory_category,
                               is_clinical, work_email, consultation_languages, experience_years)
select '00000000-0002-4000-8000-000000000007', b.id, 'DEV-007', 'Sample Occupational Therapist',
       'Occupational Therapist', 'occupational_therapist', true, 'sample.ot.work@example.com', '{en,hi}', 4
from clinic_branches b where b.code = 'nizampet';

insert into therapist_profiles (id, employee_profile_id, specializations)
values ('00000000-0003-4000-8000-000000000007', '00000000-0002-4000-8000-000000000007', '{Sensory integration}');

insert into employee_services (employee_profile_id, service_id)
select '00000000-0002-4000-8000-000000000007', id from services where code = 'occupational_therapy';

-- Sample Centre Coordinator: non-clinical, published by the clinic admin, no account.
insert into employee_profiles (id, branch_id, employee_code, full_name, designation, directory_category,
                               is_clinical, bio, consultation_languages, directory_visible,
                               directory_approved_by, directory_approved_at)
select '00000000-0002-4000-8000-000000000008', b.id, 'DEV-008', 'Sample Centre Coordinator',
       'Centre Coordinator', 'administration', false, 'Synthetic profile for development.', '{en,te}', true,
       '00000000-0001-4000-8000-000000000003', now()
from clinic_branches b where b.code = 'nizampet';

-- The speech therapist proposed a new biography; the directory keeps the approved one until an
-- admin decides.
insert into employee_profile_changes (id, employee_profile_id, bio, experience_years, consultation_languages,
                                      specializations, submitted_by)
values ('00000000-0015-4000-8000-000000000001', '00000000-0002-4000-8000-000000000005',
        'Synthetic proposed biography, waiting for approval.', 6, '{en,te,hi}',
        '{Speech and language,Early communication,Feeding support}', '00000000-0001-4000-8000-000000000005');
