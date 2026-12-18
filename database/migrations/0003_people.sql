-- 0003 · People: parents, patients, guardian relationships, employees, credentials,
--        therapist profiles, staff invitations

-- ─── Parents ─────────────────────────────────────────────────────────────
create table parent_profiles (
  id                        uuid primary key default gen_random_uuid(),
  user_id                   uuid not null unique references users (id) on delete restrict,
  alternate_phone_e164      text check (alternate_phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  address_line1             text check (length(address_line1) <= 200),
  address_line2             text check (length(address_line2) <= 200),
  city                      text check (length(city) <= 80),
  state                     text check (length(state) <= 80),
  postal_code               text check (postal_code ~ '^[0-9]{6}$'),
  preferred_contact_method  text not null default 'app' check (preferred_contact_method in ('app', 'phone', 'email')),
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now()
);
create trigger parent_profiles_set_updated_at before update on parent_profiles
  for each row execute function set_updated_at();

create function check_parent_profile() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.user_id, array['parent'], 'parent_profiles.user_id');
  return new;
end;
$$;
create trigger parent_profiles_account_type before insert or update of user_id on parent_profiles
  for each row execute function check_parent_profile();

-- ─── Patients ────────────────────────────────────────────────────────────
create sequence patient_number_seq;

-- Human-readable patient number, e.g. CIM-2026-000123 (year of assignment, never reused).
create function next_patient_number() returns text
language sql volatile as $$
  select 'CIM-' || to_char(now() at time zone 'Asia/Kolkata', 'YYYY') || '-' || lpad(n::text, greatest(6, length(n::text)), '0')
  from (select nextval('patient_number_seq') as n) s
$$;

create table patient_profiles (
  id                     uuid primary key default gen_random_uuid(),
  patient_number         text unique check (patient_number ~ '^CIM-[0-9]{4}-[0-9]{6,}$'),
  branch_id              uuid not null references clinic_branches (id),
  first_name             text not null check (length(btrim(first_name)) between 1 and 80),
  last_name              text check (length(last_name) <= 80),
  preferred_name         text check (length(preferred_name) <= 80),
  date_of_birth          date not null check (date_of_birth > date '1900-01-01'),
  preferred_language     text not null default 'en' check (preferred_language in ('en', 'te', 'hi')),
  status                 text not null default 'prospective'
                           check (status in ('prospective', 'active', 'on_hold', 'discharged', 'archived')),
  registered_by_user_id  uuid not null references users (id),
  activated_at           timestamptz,
  activated_by           uuid references users (id),
  -- Reserved for future independent adult access (plan §23). Stays null in release 1; the account
  -- model for adult self-access is decided when that feature is designed.
  user_id                uuid unique references users (id),
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  check (status = 'prospective' or (patient_number is not null and activated_at is not null))
);
create index patient_profiles_branch_status_idx on patient_profiles (branch_id, status);
create index patient_profiles_name_idx on patient_profiles (lower(first_name), lower(last_name));
create trigger patient_profiles_set_updated_at before update on patient_profiles
  for each row execute function set_updated_at();
create trigger patient_profiles_no_delete before delete on patient_profiles
  for each row execute function forbid_delete();

-- PRD §7.6. Every patient starts as prospective; a minor is activated only with a verified guardian.
create function check_patient_profile() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.activated_by, array['admin'], 'patient activation');
  if tg_op = 'INSERT' then
    if new.status <> 'prospective' then
      raise exception 'new patients start as prospective, not %', new.status using errcode = 'CH004';
    end if;
    return new;
  end if;

  perform assert_transition('patient', old.id, old.status, new.status, '{
    "prospective": ["active", "archived"],
    "active":      ["on_hold", "discharged"],
    "on_hold":     ["active", "discharged"],
    "discharged":  ["active", "archived"]
  }');
  if old.status = 'prospective' and new.status = 'active'
     and new.date_of_birth > clinic_today() - interval '18 years'
     and not exists (select 1 from guardian_relationships
                     where patient_id = new.id and verification_status = 'verified') then
    raise exception 'patient % is a minor and needs a verified guardian before activation', new.id
      using errcode = 'CH006';
  end if;
  return new;
end;
$$;
create trigger patient_profiles_account_types before insert or update on patient_profiles
  for each row execute function check_patient_profile();

-- ─── Guardian relationships ──────────────────────────────────────────────
-- Access to a patient is granted only by a verified, currently valid relationship,
-- and only for the capabilities its flags allow.
create table guardian_relationships (
  id                         uuid primary key default gen_random_uuid(),
  patient_id                 uuid not null references patient_profiles (id) on delete restrict,
  parent_profile_id          uuid not null references parent_profiles (id) on delete restrict,
  relationship               text not null check (relationship in
                               ('mother', 'father', 'legal_guardian', 'grandparent', 'sibling',
                                'other_family', 'caregiver', 'other')),
  relationship_note          text check (length(relationship_note) <= 200),
  is_primary                 boolean not null default false,
  can_book                   boolean not null default true,
  can_view_clinical_reports  boolean not null default true,
  can_message                boolean not null default true,
  can_manage_billing         boolean not null default true,
  verification_status        text not null default 'pending'
                               check (verification_status in ('pending', 'verified', 'rejected', 'revoked')),
  verification_method        text check (verification_method in
                               ('in_person_documents', 'court_order_reviewed', 'existing_clinic_record', 'other')),
  verification_note          text check (length(verification_note) <= 500),
  verified_by                uuid references users (id),
  verified_at                timestamptz,
  rejected_reason            text check (length(rejected_reason) <= 500),
  revoked_by                 uuid references users (id),
  revoked_at                 timestamptz,
  revoked_reason             text check (length(revoked_reason) <= 500),
  valid_from                 date not null default clinic_today(),
  valid_until                date,
  created_at                 timestamptz not null default now(),
  updated_at                 timestamptz not null default now(),
  unique (patient_id, parent_profile_id),
  check (valid_until is null or valid_until >= valid_from),
  check (verification_status <> 'verified'
         or (verified_by is not null and verified_at is not null and verification_method is not null)),
  check (verification_status <> 'rejected' or rejected_reason is not null),
  check (verification_status <> 'revoked' or (revoked_by is not null and revoked_at is not null))
);
create unique index guardian_relationships_one_primary on guardian_relationships (patient_id)
  where is_primary and verification_status = 'verified';
create index guardian_relationships_parent_idx on guardian_relationships (parent_profile_id, verification_status);
create index guardian_relationships_pending_idx on guardian_relationships (created_at)
  where verification_status = 'pending';
create trigger guardian_relationships_set_updated_at before update on guardian_relationships
  for each row execute function set_updated_at();
create trigger guardian_relationships_no_delete before delete on guardian_relationships
  for each row execute function forbid_delete();

-- True when the user is an active parent with a verified, currently valid link to the patient
-- that grants the capability (book, view_clinical_reports, message, manage_billing; null = any).
-- An unknown capability returns false.
create function is_verified_guardian(p_user_id uuid, p_patient_id uuid, p_capability text default null)
returns boolean
language sql stable as $$
  select exists (
    select 1
    from guardian_relationships gr
    join parent_profiles pp on pp.id = gr.parent_profile_id
    join users u on u.id = pp.user_id
    where pp.user_id = p_user_id
      and gr.patient_id = p_patient_id
      and gr.verification_status = 'verified'
      and gr.valid_from <= clinic_today()
      and (gr.valid_until is null or gr.valid_until >= clinic_today())
      and u.status = 'active'
      and case
            when p_capability is null then true
            when p_capability = 'book' then gr.can_book
            when p_capability = 'view_clinical_reports' then gr.can_view_clinical_reports
            when p_capability = 'message' then gr.can_message
            when p_capability = 'manage_billing' then gr.can_manage_billing
            else false
          end
  )
$$;

-- PRD §7.5. Links start as pending; rejected and revoked are final.
create function check_guardian_relationship() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.verified_by, array['admin'], 'guardian verification');
  perform assert_account_type(new.revoked_by, array['admin'], 'guardian revocation');
  if tg_op = 'INSERT' then
    if new.verification_status <> 'pending' then
      raise exception 'guardian relationships start as pending' using errcode = 'CH004';
    end if;
  else
    perform assert_transition('guardian relationship', old.id, old.verification_status,
      new.verification_status, '{"pending": ["verified", "rejected"], "verified": ["revoked"]}');
  end if;
  return new;
end;
$$;
create trigger guardian_relationships_account_types before insert or update on guardian_relationships
  for each row execute function check_guardian_relationship();

-- ─── Employees ───────────────────────────────────────────────────────────
create table employee_profiles (
  id                      uuid primary key default gen_random_uuid(),
  user_id                 uuid unique references users (id) on delete restrict,  -- null until invited
  branch_id               uuid not null references clinic_branches (id),
  employee_code           text unique check (employee_code ~ '^[A-Z0-9-]{2,20}$'),
  full_name               text not null check (length(btrim(full_name)) between 1 and 120),
  designation             text not null check (length(btrim(designation)) between 2 and 120),
  directory_category      text not null check (directory_category in
                            ('clinical_psychologist', 'speech_language_pathologist', 'occupational_therapist',
                             'behavioral_therapist', 'special_educator', 'rehabilitation_psychologist',
                             'child_counsellor', 'training_professional', 'founding_leadership',
                             'administration', 'other')),
  is_clinical             boolean not null default false,
  employment_status       text not null default 'active' check (employment_status in ('active', 'on_leave', 'inactive')),
  -- Internal contact details: never returned by parent-facing endpoints.
  work_email              text check (work_email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  work_phone_e164         text check (work_phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  joined_on               date,
  left_on                 date,
  bio                     text check (length(bio) <= 2000),
  experience_years        smallint check (experience_years between 0 and 70),
  consultation_languages  text[] not null default '{en}'
                            check (cardinality(consultation_languages) > 0
                                   and array_to_string(consultation_languages, ',') ~ '^[a-z]{2,3}(,[a-z]{2,3})*$'),
  directory_visible       boolean not null default false,
  directory_approved_by   uuid references users (id),
  directory_approved_at   timestamptz,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  check (not directory_visible or directory_approved_at is not null),
  check (left_on is null or joined_on is null or left_on >= joined_on)
);
create index employee_profiles_directory_idx on employee_profiles (directory_category)
  where directory_visible and employment_status <> 'inactive';
create trigger employee_profiles_set_updated_at before update on employee_profiles
  for each row execute function set_updated_at();

create table employee_credentials (
  id                   uuid primary key default gen_random_uuid(),
  employee_profile_id  uuid not null references employee_profiles (id) on delete cascade,
  credential_type      text not null check (credential_type in ('degree', 'registration', 'certification', 'license', 'other')),
  title                text not null check (length(btrim(title)) between 2 and 200),
  issuing_body         text check (length(issuing_body) <= 200),
  credential_number    text check (length(credential_number) <= 80),
  valid_until          date,
  verification_status  text not null default 'unverified'
                         check (verification_status in ('unverified', 'verified', 'rejected', 'expired')),
  verified_by          uuid references users (id),
  verified_at          timestamptz,
  show_in_directory    boolean not null default false,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  check (verification_status <> 'verified' or (verified_by is not null and verified_at is not null)),
  check (not show_in_directory or verification_status = 'verified')
);
create trigger employee_credentials_set_updated_at before update on employee_credentials
  for each row execute function set_updated_at();

create function check_employee_credential() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.verified_by, array['admin'], 'credential verification');
  return new;
end;
$$;
create trigger employee_credentials_account_types before insert or update on employee_credentials
  for each row execute function check_employee_credential();

-- ─── Therapist profiles ──────────────────────────────────────────────────
-- Clinical access needs approval by an active clinical director other than the therapist
-- ("two-person rule"). The very first clinical director is approved by the bootstrap procedure.
create table therapist_profiles (
  id                               uuid primary key default gen_random_uuid(),
  employee_profile_id              uuid not null unique references employee_profiles (id) on delete restrict,
  specializations                  text[] not null default '{}',
  consultation_modes               text[] not null default '{in_person}'
                                     check (cardinality(consultation_modes) > 0
                                            and consultation_modes <@ array['in_person', 'online']::text[]),
  accepts_new_patients             boolean not null default true,
  is_supervisor                    boolean not null default false,
  requires_supervision             boolean not null default false,
  supervisor_therapist_id          uuid references therapist_profiles (id),
  clinical_access_approval_method  text check (clinical_access_approval_method in ('clinical_director', 'bootstrap')),
  clinical_access_approved_by      uuid references users (id),
  clinical_access_approved_at      timestamptz,
  clinical_access_revoked_at       timestamptz,
  created_at                       timestamptz not null default now(),
  updated_at                       timestamptz not null default now(),
  check (not requires_supervision or supervisor_therapist_id is not null),
  check (supervisor_therapist_id is null or supervisor_therapist_id <> id),
  check (
    (clinical_access_approved_at is null and clinical_access_approval_method is null and clinical_access_approved_by is null)
    or (clinical_access_approval_method = 'bootstrap' and clinical_access_approved_at is not null and clinical_access_approved_by is null)
    or (clinical_access_approval_method = 'clinical_director' and clinical_access_approved_at is not null and clinical_access_approved_by is not null)
  )
);
create trigger therapist_profiles_set_updated_at before update on therapist_profiles
  for each row execute function set_updated_at();

-- True when the user is an active therapist account holding the clinical_director role whose own
-- clinical access is approved and not revoked.
create function is_active_clinical_director(p_user_id uuid) returns boolean
language sql stable as $$
  select exists (
    select 1
    from users u
    join user_roles ur on ur.user_id = u.id
    join roles r on r.id = ur.role_id and r.key = 'clinical_director'
    join employee_profiles ep on ep.user_id = u.id
    join therapist_profiles tp on tp.employee_profile_id = ep.id
    where u.id = p_user_id
      and u.status = 'active'
      and u.account_type = 'therapist'
      and tp.clinical_access_approved_at is not null
      and tp.clinical_access_revoked_at is null
  )
$$;

create function check_therapist_profile() returns trigger
language plpgsql as $$
declare
  v_is_clinical  boolean;
  v_user_id      uuid;
begin
  select is_clinical, user_id into v_is_clinical, v_user_id
    from employee_profiles where id = new.employee_profile_id;
  if not v_is_clinical then
    raise exception 'therapist profile requires a clinical employee (employee %)', new.employee_profile_id
      using errcode = 'CH003';
  end if;
  perform assert_account_type(v_user_id, array['therapist'], 'therapist profile login');

  if new.clinical_access_approval_method = 'clinical_director'
     and (tg_op = 'INSERT'
          or new.clinical_access_approved_by is distinct from old.clinical_access_approved_by
          or new.clinical_access_approved_at is distinct from old.clinical_access_approved_at) then
    if new.clinical_access_approved_by = v_user_id then
      raise exception 'a therapist cannot approve their own clinical access' using errcode = 'CH005';
    end if;
    if not is_active_clinical_director(new.clinical_access_approved_by) then
      raise exception 'clinical access must be approved by an active clinical director' using errcode = 'CH005';
    end if;
  end if;

  if new.supervisor_therapist_id is not null
     and not exists (select 1 from therapist_profiles s where s.id = new.supervisor_therapist_id and s.is_supervisor) then
    raise exception 'supervisor % is not marked as a supervisor', new.supervisor_therapist_id using errcode = 'CH005';
  end if;
  return new;
end;
$$;
create trigger therapist_profiles_rules before insert or update on therapist_profiles
  for each row execute function check_therapist_profile();

create function check_employee_profile() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.user_id, array['therapist', 'admin'], 'employee_profiles.user_id');
  perform assert_account_type(new.directory_approved_by, array['admin'], 'directory approval');
  if tg_op = 'UPDATE' and exists (select 1 from therapist_profiles where employee_profile_id = new.id) then
    if not new.is_clinical then
      raise exception 'employee % has a therapist profile and must stay clinical', new.id using errcode = 'CH003';
    end if;
    perform assert_account_type(new.user_id, array['therapist'], 'employee with a therapist profile');
  end if;
  return new;
end;
$$;
create trigger employee_profiles_rules before insert or update on employee_profiles
  for each row execute function check_employee_profile();

-- ─── Staff invitations ───────────────────────────────────────────────────
-- Parents are never invited; they self-register. The token itself is never stored, only its hash.
create table invitations (
  id                   uuid primary key default gen_random_uuid(),
  email                text not null check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and length(email) <= 254),
  account_type         text not null check (account_type in ('therapist', 'admin')),
  role_id              uuid not null references roles (id),
  employee_profile_id  uuid not null references employee_profiles (id),
  token_hash           bytea not null unique check (octet_length(token_hash) = 32),
  expires_at           timestamptz not null,
  invited_by           uuid not null references users (id),
  accepted_at          timestamptz,
  accepted_user_id     uuid references users (id),
  revoked_at           timestamptz,
  created_at           timestamptz not null default now(),
  check (expires_at > created_at and expires_at <= created_at + interval '168 hours'),
  check ((accepted_at is null) = (accepted_user_id is null)),
  check (accepted_at is null or revoked_at is null)
);
create unique index invitations_one_open_per_employee on invitations (employee_profile_id)
  where accepted_at is null and revoked_at is null;

create function check_invitation() returns trigger
language plpgsql as $$
declare
  v_role_type          text;
  v_requires_director  boolean;
begin
  select account_type, grant_requires_clinical_director into v_role_type, v_requires_director
    from roles where id = new.role_id;
  if v_role_type <> new.account_type then
    raise exception 'invitation role is for % accounts, invitation is for %', v_role_type, new.account_type
      using errcode = 'CH003';
  end if;
  if v_requires_director then
    raise exception 'elevated clinical roles are granted by a clinical director after acceptance, not by invitation'
      using errcode = 'CH005';
  end if;
  perform assert_account_type(new.invited_by, array['admin'], 'invitations.invited_by');
  perform assert_account_type(new.accepted_user_id, array[new.account_type], 'invitation acceptance');
  return new;
end;
$$;
create trigger invitations_rules before insert or update on invitations
  for each row execute function check_invitation();
