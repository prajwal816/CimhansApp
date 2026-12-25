-- 0011 · Clinic management (M04): versions for administrative records edited with If-Match,
--        professional profile changes that wait for approval, the therapist assignment state
--        machine, patient status rules that depend on assignments, therapist profiles for
--        clinical employees, and an index for audit searches by action.

-- ─── Versions (optimistic concurrency, 04-api-spec.md §3) ────────────────
-- The API updates with "... where id = $1 and version = $expected" and answers 412 otherwise.
alter table employee_profiles add column version integer not null default 1 check (version >= 1);
create trigger employee_profiles_bump_version before update on employee_profiles
  for each row execute function bump_version();

alter table patient_profiles add column version integer not null default 1 check (version >= 1);
create trigger patient_profiles_bump_version before update on patient_profiles
  for each row execute function bump_version();

alter table services add column version integer not null default 1 check (version >= 1);
create trigger services_bump_version before update on services
  for each row execute function bump_version();

alter table clinic_branches add column version integer not null default 1 check (version >= 1);
create trigger clinic_branches_bump_version before update on clinic_branches
  for each row execute function bump_version();

alter table guardian_relationships add column version integer not null default 1 check (version >= 1);
create trigger guardian_relationships_bump_version before update on guardian_relationships
  for each row execute function bump_version();

-- ─── Professional profile changes (THR-12) ───────────────────────────────
-- True when every item is trimmed text of 2 to p_max_length characters (an empty list passes).
create function text_items_valid(p_items text[], p_max_length integer) returns boolean
language sql immutable as $$
  select coalesce(bool_and(item = btrim(item) and length(item) between 2 and p_max_length), true)
  from unnest(p_items) as item
$$;

-- A therapist proposes the parent-facing parts of their profile; nothing changes for families
-- until an admin approves it. The proposal is a full set of these fields, applied together.
create table employee_profile_changes (
  id                      uuid primary key default gen_random_uuid(),
  employee_profile_id     uuid not null references employee_profiles (id) on delete restrict,
  status                  text not null default 'pending'
                            check (status in ('pending', 'approved', 'rejected', 'withdrawn')),
  bio                     text check (length(bio) <= 2000),
  experience_years        smallint check (experience_years between 0 and 70),
  consultation_languages  text[] not null
                            check (cardinality(consultation_languages) between 1 and 10
                                   and array_to_string(consultation_languages, ',') ~ '^[a-z]{2,3}(,[a-z]{2,3})*$'),
  specializations         text[] not null default '{}'
                            check (cardinality(specializations) <= 12 and text_items_valid(specializations, 60)),
  submitted_by            uuid not null references users (id),
  submitted_at            timestamptz not null default now(),
  reviewed_by             uuid references users (id),
  reviewed_at             timestamptz,
  review_note             text check (length(btrim(review_note)) between 1 and 500),
  check ((status in ('approved', 'rejected')) = (reviewed_by is not null and reviewed_at is not null)),
  check (status <> 'rejected' or review_note is not null)
);
create unique index employee_profile_changes_one_pending on employee_profile_changes (employee_profile_id)
  where status = 'pending';
create index employee_profile_changes_queue_idx on employee_profile_changes (submitted_at)
  where status = 'pending';

-- Proposals come from the employee's own therapist account; only an admin decides them; a
-- decided or withdrawn proposal never changes again.
create function check_employee_profile_change() returns trigger
language plpgsql as $$
declare
  v_user_id  uuid;
begin
  if tg_op = 'INSERT' then
    if new.status <> 'pending' then
      raise exception 'profile changes start as pending' using errcode = 'CH004';
    end if;
    select user_id into v_user_id from employee_profiles where id = new.employee_profile_id;
    if v_user_id is distinct from new.submitted_by then
      raise exception 'a profile change is submitted by the employee it belongs to' using errcode = 'CH005';
    end if;
    perform assert_account_type(new.submitted_by, array['therapist'], 'employee_profile_changes.submitted_by');
    return new;
  end if;

  if old.status <> 'pending' then
    raise exception 'profile change % is closed and can no longer change', old.id using errcode = 'CH002';
  end if;
  if (new.employee_profile_id, new.bio, new.experience_years, new.consultation_languages, new.specializations,
      new.submitted_by, new.submitted_at)
     is distinct from (old.employee_profile_id, old.bio, old.experience_years, old.consultation_languages,
                       old.specializations, old.submitted_by, old.submitted_at) then
    raise exception 'profile change % cannot be edited: submit a new one', old.id using errcode = 'CH002';
  end if;
  perform assert_transition('profile change', old.id, old.status, new.status,
    '{"pending": ["approved", "rejected", "withdrawn"]}');
  perform assert_account_type(new.reviewed_by, array['admin'], 'profile change review');
  return new;
end;
$$;
create trigger employee_profile_changes_rules before insert or update on employee_profile_changes
  for each row execute function check_employee_profile_change();
create trigger employee_profile_changes_no_delete before delete on employee_profile_changes
  for each row execute function forbid_delete();

-- ─── Therapist assignments ───────────────────────────────────────────────
-- An assignment starts active, for a patient who is active or on hold, and can only end. Its
-- patient, therapist, service and start never change: a transfer ends it and creates a new one,
-- so the history stays complete.
create function enforce_therapist_assignment_lifecycle() returns trigger
language plpgsql as $$
begin
  if tg_op = 'INSERT' then
    if new.status <> 'active' then
      raise exception 'therapist assignments start as active' using errcode = 'CH004';
    end if;
    if not exists (select 1 from patient_profiles
                   where id = new.patient_id and status in ('active', 'on_hold')) then
      raise exception 'patient % is not active: therapists are assigned to active patients', new.patient_id
        using errcode = 'CH004';
    end if;
    return new;
  end if;

  if old.status = 'ended' then
    raise exception 'therapist assignment % has ended and can no longer change', old.id using errcode = 'CH002';
  end if;
  perform assert_transition('therapist assignment', old.id, old.status, new.status, '{"active": ["ended"]}');
  if (new.patient_id, new.therapist_profile_id, new.service_id, new.starts_on, new.assigned_by)
     is distinct from (old.patient_id, old.therapist_profile_id, old.service_id, old.starts_on, old.assigned_by) then
    raise exception 'therapist assignment % keeps its patient, therapist, service and start', old.id
      using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger therapist_assignments_lifecycle before insert or update on therapist_assignments
  for each row execute function enforce_therapist_assignment_lifecycle();

-- ─── Patients ────────────────────────────────────────────────────────────
-- A patient is discharged or archived only once no therapist assignment is active: ending the
-- assignments first makes the loss of access an explicit, audited step.
create function check_patient_assignments_closed() returns trigger
language plpgsql as $$
begin
  if new.status in ('discharged', 'archived') and new.status is distinct from old.status
     and exists (select 1 from therapist_assignments where patient_id = new.id and status = 'active') then
    raise exception 'patient % still has active therapist assignments', new.id using errcode = 'CH004';
  end if;
  return new;
end;
$$;
create trigger patient_profiles_assignments_closed before update of status on patient_profiles
  for each row execute function check_patient_assignments_closed();

-- ─── Therapist profiles for clinical employees ───────────────────────────
-- Accepting an invitation (M02) did not create one, so a therapist invited then could never be
-- approved. Clinical access stays unapproved: only the clinical director approves it.
insert into therapist_profiles (employee_profile_id)
select ep.id
from employee_profiles ep
left join users u on u.id = ep.user_id
where ep.is_clinical
  and (ep.user_id is null or u.account_type = 'therapist')
  and not exists (select 1 from therapist_profiles tp where tp.employee_profile_id = ep.id);

-- ─── Audit log searches by action (ADM-14) ───────────────────────────────
create index audit_logs_action_idx on audit_logs (action, id desc);
