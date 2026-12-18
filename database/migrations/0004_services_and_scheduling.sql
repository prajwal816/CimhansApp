-- 0004 · Services, enrolments, therapist allocation, availability and appointments

-- ─── Service catalogue ───────────────────────────────────────────────────
-- Durations and fees are configured by CIMHANS. A service cannot be offered for booking until
-- its duration is set.
create table services (
  id                        uuid primary key default gen_random_uuid(),
  code                      text not null unique check (code ~ '^[a-z0-9_]{2,60}$'),
  division                  text not null check (division in
                              ('child_development_centre', 'psychology_memory_clinic',
                               'training_internships', 'research_csr')),
  name                      text not null check (length(btrim(name)) between 2 and 120),
  description               text check (length(description) <= 2000),
  is_clinical               boolean not null default true,
  bookable_by_parent        boolean not null default false,
  bookable_for_prospective  boolean not null default false,
  default_duration_minutes  integer check (default_duration_minutes between 5 and 480),
  consultation_modes        text[] not null default '{in_person}'
                              check (cardinality(consultation_modes) > 0
                                     and consultation_modes <@ array['in_person', 'online']::text[]),
  fee_paise                 integer check (fee_paise >= 0),  -- null = not published; clinic confirms
  is_active                 boolean not null default true,
  sort_order                integer not null default 0,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  check (not bookable_by_parent or (default_duration_minutes is not null and is_clinical)),
  check (not bookable_for_prospective or bookable_by_parent)
);
create trigger services_set_updated_at before update on services
  for each row execute function set_updated_at();

create table employee_services (
  employee_profile_id  uuid not null references employee_profiles (id) on delete cascade,
  service_id           uuid not null references services (id) on delete cascade,
  duration_minutes     integer check (duration_minutes between 5 and 480),  -- overrides the service default
  fee_paise            integer check (fee_paise >= 0),                      -- overrides the service fee
  is_active            boolean not null default true,
  created_at           timestamptz not null default now(),
  primary key (employee_profile_id, service_id)
);
create index employee_services_service_idx on employee_services (service_id) where is_active;

create table patient_service_enrollments (
  id           uuid primary key default gen_random_uuid(),
  patient_id   uuid not null references patient_profiles (id),
  service_id   uuid not null references services (id),
  status       text not null default 'active' check (status in ('active', 'paused', 'completed', 'withdrawn')),
  enrolled_on  date not null,
  ended_on     date,
  enrolled_by  uuid not null references users (id),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  check (ended_on is null or ended_on >= enrolled_on),
  check (status in ('active', 'paused') or ended_on is not null)
);
create unique index patient_service_enrollments_one_open on patient_service_enrollments (patient_id, service_id)
  where status in ('active', 'paused');
create trigger patient_service_enrollments_set_updated_at before update on patient_service_enrollments
  for each row execute function set_updated_at();

-- ─── Therapist allocation ────────────────────────────────────────────────
-- A patient may have several therapists (e.g. speech, occupational, behavioural). An active
-- assignment is what gives a therapist access to the patient's clinical records.
create table therapist_assignments (
  id                    uuid primary key default gen_random_uuid(),
  patient_id            uuid not null references patient_profiles (id),
  therapist_profile_id  uuid not null references therapist_profiles (id),
  service_id            uuid references services (id),
  assignment_role       text not null default 'primary' check (assignment_role in ('primary', 'secondary', 'assessor')),
  status                text not null default 'active' check (status in ('active', 'ended')),
  starts_on             date not null,
  ends_on               date,
  assigned_by           uuid not null references users (id),
  ended_by              uuid references users (id),
  end_reason            text check (length(end_reason) <= 500),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  check (ends_on is null or ends_on >= starts_on),
  check (status <> 'ended' or (ends_on is not null and ended_by is not null))
);
create unique index therapist_assignments_one_active
  on therapist_assignments (patient_id, therapist_profile_id, service_id) nulls not distinct
  where status = 'active';
create index therapist_assignments_therapist_idx on therapist_assignments (therapist_profile_id) where status = 'active';
create index therapist_assignments_patient_idx on therapist_assignments (patient_id) where status = 'active';
create trigger therapist_assignments_set_updated_at before update on therapist_assignments
  for each row execute function set_updated_at();

create function check_therapist_assignment() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.assigned_by, array['admin'], 'therapist_assignments.assigned_by');
  perform assert_account_type(new.ended_by, array['admin'], 'therapist_assignments.ended_by');
  return new;
end;
$$;
create trigger therapist_assignments_account_types before insert or update on therapist_assignments
  for each row execute function check_therapist_assignment();
create trigger therapist_assignments_no_delete before delete on therapist_assignments
  for each row execute function forbid_delete();

-- True when the user is an active therapist with approved clinical access and a current,
-- active assignment to the patient.
create function has_active_assignment(p_user_id uuid, p_patient_id uuid) returns boolean
language sql stable as $$
  select exists (
    select 1
    from therapist_assignments ta
    join therapist_profiles tp on tp.id = ta.therapist_profile_id
    join employee_profiles ep on ep.id = tp.employee_profile_id
    join users u on u.id = ep.user_id
    where u.id = p_user_id
      and ta.patient_id = p_patient_id
      and ta.status = 'active'
      and ta.starts_on <= clinic_today()
      and (ta.ends_on is null or ta.ends_on >= clinic_today())
      and u.status = 'active'
      and tp.clinical_access_approved_at is not null
      and tp.clinical_access_revoked_at is null
  )
$$;

-- ─── Availability ────────────────────────────────────────────────────────
-- Weekly rules in clinic local time (Asia/Kolkata). weekday: ISO 8601, 1 = Monday.
-- Overlapping rules for the same therapist, weekday and date range are rejected.
create table availability (
  id                    uuid primary key default gen_random_uuid(),
  therapist_profile_id  uuid not null references therapist_profiles (id) on delete cascade,
  branch_id             uuid not null references clinic_branches (id),
  weekday               smallint not null check (weekday between 1 and 7),
  start_time            time not null,
  end_time              time not null,
  consultation_modes    text[] not null default '{in_person}'
                          check (cardinality(consultation_modes) > 0
                                 and consultation_modes <@ array['in_person', 'online']::text[]),
  effective_from        date not null,
  effective_until       date,
  created_by            uuid references users (id),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  check (start_time < end_time),
  check (effective_until is null or effective_until >= effective_from),
  constraint availability_no_overlap exclude using gist (
    therapist_profile_id with =,
    weekday with =,
    timerange(start_time, end_time) with &&,
    daterange(effective_from, effective_until, '[]') with &&
  )
);
create trigger availability_set_updated_at before update on availability
  for each row execute function set_updated_at();

-- Leave, blocked time, or extra one-off availability. reason is internal (never shown to parents).
create table availability_exceptions (
  id                    uuid primary key default gen_random_uuid(),
  therapist_profile_id  uuid not null references therapist_profiles (id) on delete cascade,
  kind                  text not null check (kind in ('leave', 'blocked', 'extra_availability')),
  starts_at             timestamptz not null,
  ends_at               timestamptz not null,
  consultation_modes    text[] check (consultation_modes <@ array['in_person', 'online']::text[]),
  reason                text check (length(reason) <= 300),
  status                text not null default 'approved' check (status in ('requested', 'approved', 'rejected', 'cancelled')),
  created_by            uuid not null references users (id),
  approved_by           uuid references users (id),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  check (starts_at < ends_at),
  check (kind <> 'extra_availability' or consultation_modes is not null)
);
create index availability_exceptions_range_idx on availability_exceptions
  using gist (therapist_profile_id, tstzrange(starts_at, ends_at));
create trigger availability_exceptions_set_updated_at before update on availability_exceptions
  for each row execute function set_updated_at();

-- ─── Appointment series (recurring sessions booked by staff) ─────────────
create table appointment_series (
  id                    uuid primary key default gen_random_uuid(),
  patient_id            uuid not null references patient_profiles (id),
  service_id            uuid not null references services (id),
  therapist_profile_id  uuid not null references therapist_profiles (id),
  recurrence_rule       text not null check (recurrence_rule ~ '^FREQ=(DAILY|WEEKLY)(;[A-Z]+=[A-Z0-9,+-]+)*$'),
  mode                  text not null check (mode in ('in_person', 'online')),
  starts_on             date not null,
  ends_on               date not null,
  status                text not null default 'active' check (status in ('active', 'ended', 'cancelled')),
  created_by            uuid not null references users (id),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  check (ends_on >= starts_on and ends_on - starts_on <= 366)
);
create trigger appointment_series_set_updated_at before update on appointment_series
  for each row execute function set_updated_at();

-- ─── Appointments ────────────────────────────────────────────────────────
-- Active statuses (pending, confirmed, checked_in, in_progress) block the time slot: the two
-- exclusion constraints make overlapping bookings for a therapist or a patient impossible,
-- even under concurrent requests. A pending request is a "hold" that expires at hold_expires_at.
create table appointments (
  id                        uuid primary key default gen_random_uuid(),
  branch_id                 uuid not null references clinic_branches (id),
  patient_id                uuid not null references patient_profiles (id),
  service_id                uuid not null references services (id),
  therapist_profile_id      uuid not null references therapist_profiles (id),
  series_id                 uuid references appointment_series (id),
  mode                      text not null check (mode in ('in_person', 'online')),
  starts_at                 timestamptz not null,
  ends_at                   timestamptz not null,
  status                    text not null default 'pending' check (status in
                              ('pending', 'confirmed', 'checked_in', 'in_progress', 'completed',
                               'rescheduled', 'cancelled', 'no_show')),
  booked_via                text not null check (booked_via in ('parent_app', 'therapist_app', 'front_desk')),
  requested_by_user_id      uuid not null references users (id),
  fee_quote_paise           integer check (fee_quote_paise >= 0),  -- snapshot shown at booking time
  parent_note               text check (length(parent_note) <= 1000),
  online_meeting_url        text check (online_meeting_url ~ '^https://[^\s]+$'),
  hold_expires_at           timestamptz,
  confirmed_at              timestamptz,
  confirmed_by              uuid references users (id),
  checked_in_at             timestamptz,
  started_at                timestamptz,
  completed_at              timestamptz,
  cancelled_at              timestamptz,
  cancelled_by              uuid references users (id),
  cancellation_reason_code  text check (cancellation_reason_code in
                              ('parent_request', 'clinic_request', 'therapist_unavailable', 'hold_expired',
                               'patient_unwell', 'other')),
  cancellation_note         text check (length(cancellation_note) <= 500),
  -- Deferred: rescheduling first marks this row 'rescheduled' (freeing its slot) pointing at a
  -- new id generated by the API, then inserts the replacement in the same transaction.
  rescheduled_to_id         uuid references appointments (id) deferrable initially deferred,
  version                   integer not null default 1 check (version >= 1),
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  check (ends_at > starts_at and ends_at - starts_at <= interval '8 hours'),
  check (mode = 'online' or online_meeting_url is null),
  check (status <> 'pending' or hold_expires_at is not null),
  check (status not in ('confirmed', 'checked_in', 'in_progress', 'completed', 'no_show') or confirmed_at is not null),
  check (status not in ('checked_in', 'in_progress', 'completed') or checked_in_at is not null),
  check (status not in ('in_progress', 'completed') or started_at is not null),
  check (status <> 'completed' or completed_at is not null),
  check (status <> 'cancelled' or (cancelled_at is not null and cancellation_reason_code is not null)),
  check (status <> 'rescheduled' or rescheduled_to_id is not null),
  check (rescheduled_to_id is null or rescheduled_to_id <> id),
  constraint appointments_no_therapist_overlap exclude using gist (
    therapist_profile_id with =,
    tstzrange(starts_at, ends_at, '[)') with &&
  ) where (status in ('pending', 'confirmed', 'checked_in', 'in_progress')),
  constraint appointments_no_patient_overlap exclude using gist (
    patient_id with =,
    tstzrange(starts_at, ends_at, '[)') with &&
  ) where (status in ('pending', 'confirmed', 'checked_in', 'in_progress'))
);
create index appointments_patient_time_idx on appointments (patient_id, starts_at);
create index appointments_therapist_time_idx on appointments (therapist_profile_id, starts_at);
create index appointments_branch_time_idx on appointments (branch_id, starts_at);
create index appointments_pending_holds_idx on appointments (hold_expires_at) where status = 'pending';
create trigger appointments_set_updated_at before update on appointments
  for each row execute function set_updated_at();
create trigger appointments_bump_version before update on appointments
  for each row execute function bump_version();
create trigger appointments_no_delete before delete on appointments
  for each row execute function forbid_delete();

-- New appointments start as pending (a request) or confirmed (booked by staff), with a
-- therapist whose clinical access is approved, for a clinical service, for a patient in care,
-- requested by someone entitled to book for this patient through the channel used.
create function check_appointment_insert() returns trigger
language plpgsql as $$
declare
  v_service          services%rowtype;
  v_patient_status   text;
begin
  if new.status not in ('pending', 'confirmed') then
    raise exception 'new appointments must be pending or confirmed, not %', new.status using errcode = 'CH004';
  end if;

  perform assert_account_type(
    new.requested_by_user_id,
    case new.booked_via
      when 'parent_app' then array['parent']
      when 'therapist_app' then array['therapist']
      else array['admin']
    end,
    format('appointment booked via %s', new.booked_via));

  select * into v_service from services where id = new.service_id;
  select status into v_patient_status from patient_profiles where id = new.patient_id;

  if new.booked_via = 'parent_app' then
    if new.status <> 'pending' then
      raise exception 'parent bookings start as pending requests' using errcode = 'CH004';
    end if;
    if not is_verified_guardian(new.requested_by_user_id, new.patient_id, 'book') then
      raise exception 'requester may not book for patient %', new.patient_id using errcode = 'CH006';
    end if;
    if not v_service.bookable_by_parent
       or (v_patient_status = 'prospective' and not v_service.bookable_for_prospective) then
      raise exception 'service % cannot be booked by parents for this patient', v_service.code
        using errcode = 'CH006';
    end if;
  elsif new.booked_via = 'therapist_app' then
    if not has_active_assignment(new.requested_by_user_id, new.patient_id) then
      raise exception 'therapist is not assigned to patient %', new.patient_id using errcode = 'CH006';
    end if;
  end if;
  if not exists (
    select 1 from therapist_profiles
    where id = new.therapist_profile_id
      and clinical_access_approved_at is not null
      and clinical_access_revoked_at is null
  ) then
    raise exception 'therapist % has no approved clinical access', new.therapist_profile_id using errcode = 'CH005';
  end if;
  if not exists (select 1 from services where id = new.service_id and is_clinical and is_active) then
    raise exception 'service % is not an active clinical service', new.service_id using errcode = 'CH003';
  end if;
  if not exists (
    select 1
    from employee_services es
    join therapist_profiles tp on tp.employee_profile_id = es.employee_profile_id
    where tp.id = new.therapist_profile_id and es.service_id = new.service_id and es.is_active
  ) then
    raise exception 'therapist % does not offer service %', new.therapist_profile_id, new.service_id
      using errcode = 'CH003';
  end if;
  if exists (select 1 from patient_profiles where id = new.patient_id and status in ('discharged', 'archived')) then
    raise exception 'patient % is not in care', new.patient_id using errcode = 'CH004';
  end if;
  return new;
end;
$$;
create trigger appointments_insert_rules before insert on appointments
  for each row execute function check_appointment_insert();

-- PRD §7.1. completed, cancelled, rescheduled and no_show are final.
create function enforce_appointment_transition() returns trigger
language plpgsql as $$
begin
  perform assert_transition('appointment', old.id, old.status, new.status, '{
    "pending":     ["confirmed", "cancelled", "rescheduled"],
    "confirmed":   ["checked_in", "cancelled", "rescheduled", "no_show"],
    "checked_in":  ["in_progress", "cancelled"],
    "in_progress": ["completed"]
  }');
  return new;
end;
$$;
create trigger appointments_status_transition before update of status on appointments
  for each row execute function enforce_appointment_transition();

-- Every status (including the initial one) is recorded automatically, with the acting user.
create table appointment_history (
  id              bigint generated always as identity primary key,
  appointment_id  uuid not null references appointments (id),
  from_status     text,
  to_status       text not null,
  changed_by      uuid references users (id),
  reason          text,
  changed_at      timestamptz not null default now()
);
create index appointment_history_appointment_idx on appointment_history (appointment_id, changed_at);
create trigger appointment_history_append_only before update or delete on appointment_history
  for each row execute function forbid_update_delete();
create trigger appointment_history_no_truncate before truncate on appointment_history
  for each statement execute function forbid_update_delete();

create function record_appointment_status() returns trigger
language plpgsql as $$
begin
  if tg_op = 'INSERT' or new.status is distinct from old.status then
    insert into appointment_history (appointment_id, from_status, to_status, changed_by, reason)
    values (
      new.id,
      case when tg_op = 'UPDATE' then old.status end,
      new.status,
      current_actor_id(),
      nullif(current_setting('app.change_reason', true), '')
    );
  end if;
  return null;
end;
$$;
create trigger appointments_record_status after insert or update of status on appointments
  for each row execute function record_appointment_status();

-- ─── Waiting list ────────────────────────────────────────────────────────
create table waitlist_entries (
  id                      uuid primary key default gen_random_uuid(),
  patient_id              uuid not null references patient_profiles (id),
  service_id              uuid not null references services (id),
  therapist_profile_id    uuid references therapist_profiles (id),  -- null = any suitable therapist
  mode                    text check (mode in ('in_person', 'online')),
  preferred_weekdays      smallint[] check (preferred_weekdays <@ array[1, 2, 3, 4, 5, 6, 7]::smallint[]),
  preferred_time_of_day   text check (preferred_time_of_day in ('morning', 'afternoon', 'evening', 'any')),
  status                  text not null default 'waiting' check (status in ('waiting', 'offered', 'booked', 'withdrawn', 'expired')),
  offered_appointment_id  uuid references appointments (id),
  created_by              uuid not null references users (id),
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  check (status not in ('offered', 'booked') or offered_appointment_id is not null)
);
create unique index waitlist_entries_one_open
  on waitlist_entries (patient_id, service_id, therapist_profile_id) nulls not distinct
  where status in ('waiting', 'offered');
create trigger waitlist_entries_set_updated_at before update on waitlist_entries
  for each row execute function set_updated_at();
