-- 0005 · Protected files (attachments) and the approved resource library

-- ─── Attachments ─────────────────────────────────────────────────────────
-- Metadata for objects in the private bucket. Files are never public: the API authorises access
-- through the record that owns the file, then issues a signed URL valid for at most 5 minutes.
-- The storage key is generated from a UUID and can never contain names or patient numbers.
create table attachments (
  id                   uuid primary key default gen_random_uuid(),
  purpose              text not null check (purpose in
                         ('task_submission', 'message', 'resource', 'progress_report', 'profile_photo')),
  patient_id           uuid references patient_profiles (id),  -- set for patient-related files
  uploaded_by          uuid not null references users (id),
  storage_key          text not null unique check (storage_key ~
                         '^[a-z_]+/[0-9]{4}/[0-9]{2}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'),
  content_type         text not null check (content_type in
                         ('image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf',
                          'audio/mpeg', 'audio/mp4', 'video/mp4')),
  -- Hard ceiling of 50 MiB; tighter per-purpose limits are clinic settings checked by the API.
  byte_size            bigint not null check (byte_size between 1 and 52428800),
  sha256               bytea check (octet_length(sha256) = 32),
  display_name         text check (length(display_name) <= 200),
  status               text not null default 'pending_upload' check (status in
                         ('pending_upload', 'scanning', 'available', 'rejected', 'deleted')),
  upload_completed_at  timestamptz,
  scanned_at           timestamptz,
  rejection_reason     text check (rejection_reason in ('malware', 'type_mismatch', 'too_large', 'unreadable', 'other')),
  deleted_at           timestamptz,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  check (status not in ('scanning', 'available', 'rejected') or upload_completed_at is not null),
  check (status <> 'available' or (scanned_at is not null and sha256 is not null)),
  check (status <> 'rejected' or (scanned_at is not null and rejection_reason is not null)),
  check (status <> 'deleted' or deleted_at is not null),
  check (purpose not in ('task_submission', 'progress_report') or patient_id is not null),
  check (purpose not in ('resource', 'profile_photo') or patient_id is null)
);
create index attachments_patient_idx on attachments (patient_id) where patient_id is not null;
create index attachments_pending_idx on attachments (created_at) where status = 'pending_upload';
create trigger attachments_set_updated_at before update on attachments
  for each row execute function set_updated_at();

create function check_attachment() returns trigger
language plpgsql as $$
begin
  if tg_op = 'INSERT' then
    if new.status <> 'pending_upload' then
      raise exception 'attachments start as pending_upload' using errcode = 'CH004';
    end if;
    return new;
  end if;
  perform assert_transition('attachment', old.id, old.status, new.status, '{
    "pending_upload": ["scanning", "deleted"],
    "scanning":       ["available", "rejected"],
    "available":      ["deleted"],
    "rejected":       ["deleted"]
  }');
  if new.storage_key is distinct from old.storage_key
     or new.uploaded_by is distinct from old.uploaded_by
     or new.purpose is distinct from old.purpose
     or new.patient_id is distinct from old.patient_id then
    raise exception 'attachment % ownership and location cannot change', old.id using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger attachments_rules before insert or update on attachments
  for each row execute function check_attachment();

-- ─── Approved resources ──────────────────────────────────────────────────
-- Material therapists may attach to home activities. Only approved resources can be linked to a
-- task; approval is given by a supervisor or the clinical director.
create table resources (
  id             uuid primary key default gen_random_uuid(),
  title          text not null check (length(btrim(title)) between 2 and 200),
  description    text check (length(description) <= 2000),
  kind           text not null check (kind in ('document', 'worksheet', 'video', 'audio', 'image', 'link')),
  attachment_id  uuid unique references attachments (id),
  external_url   text check (external_url ~ '^https://[^\s]+$'),
  language       text not null default 'en' check (language in ('en', 'te', 'hi')),
  service_id     uuid references services (id),
  status         text not null default 'draft' check (status in ('draft', 'approved', 'retired')),
  created_by     uuid not null references users (id),
  approved_by    uuid references users (id),
  approved_at    timestamptz,
  retired_at     timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  check (num_nonnulls(attachment_id, external_url) = 1),
  check ((kind = 'link') = (external_url is not null)),
  check (status = 'draft' or (approved_by is not null and approved_at is not null) or retired_at is not null),
  check (status <> 'approved' or (approved_by is not null and approved_at is not null)),
  check (status <> 'retired' or retired_at is not null)
);
create index resources_status_idx on resources (status, service_id);
create trigger resources_set_updated_at before update on resources
  for each row execute function set_updated_at();

-- True when the user may approve clinical material: an active therapist with approved clinical
-- access who is a supervisor or an active clinical director.
create function can_approve_clinical_material(p_user_id uuid) returns boolean
language sql stable as $$
  select exists (
    select 1
    from users u
    join employee_profiles ep on ep.user_id = u.id
    join therapist_profiles tp on tp.employee_profile_id = ep.id
    where u.id = p_user_id
      and u.status = 'active'
      and u.account_type = 'therapist'
      and tp.clinical_access_approved_at is not null
      and tp.clinical_access_revoked_at is null
      and tp.is_supervisor
  ) or is_active_clinical_director(p_user_id)
$$;

create function check_resource() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.created_by, array['therapist'], 'resources.created_by');
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      raise exception 'resources start as draft' using errcode = 'CH004';
    end if;
  else
    perform assert_transition('resource', old.id, old.status, new.status,
      '{"draft": ["approved", "retired"], "approved": ["retired"]}');
  end if;
  if new.approved_by is distinct from (case when tg_op = 'UPDATE' then old.approved_by end)
     and new.approved_by is not null
     and not can_approve_clinical_material(new.approved_by) then
    raise exception 'resources are approved by a supervisor or the clinical director' using errcode = 'CH005';
  end if;
  if new.attachment_id is not null
     and not exists (select 1 from attachments where id = new.attachment_id and purpose = 'resource') then
    raise exception 'attachment % is not a resource file', new.attachment_id using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger resources_rules before insert or update on resources
  for each row execute function check_resource();
