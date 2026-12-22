-- 0008 · Compliance and audit: consent documents and records, privacy requests, legal holds,
--        audit log, idempotency keys
--
-- Consent texts are placeholders until the clinic's legal advisers approve them (decision D9);
-- placeholder documents are flagged and the API refuses to publish them in production.

-- ─── Consent ─────────────────────────────────────────────────────────────
create table consent_documents (
  id              uuid primary key default gen_random_uuid(),
  kind            text not null check (kind in
                    ('terms_of_use', 'privacy_notice', 'treatment_consent', 'telehealth_consent',
                     'media_consent', 'data_sharing_consent')),
  version         integer not null check (version >= 1),
  language        text not null default 'en' check (language in ('en', 'te', 'hi')),
  title           text not null check (length(btrim(title)) between 2 and 200),
  body            text not null check (length(btrim(body)) >= 2),
  is_placeholder  boolean not null default true,
  status          text not null default 'draft' check (status in ('draft', 'published', 'retired')),
  published_by    uuid references users (id),
  published_at    timestamptz,
  retired_at      timestamptz,
  created_at      timestamptz not null default now(),
  unique (kind, version, language),
  check (status = 'draft' or (published_at is not null)),
  check ((status = 'retired') = (retired_at is not null))
);
create unique index consent_documents_one_published on consent_documents (kind, language) where status = 'published';

-- Published texts never change; a new version is published instead.
create function check_consent_document() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.published_by, array['admin'], 'consent_documents.published_by');
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      raise exception 'consent documents start as draft' using errcode = 'CH004';
    end if;
    return new;
  end if;
  perform assert_transition('consent document', old.id, old.status, new.status,
    '{"draft": ["published"], "published": ["retired"]}');
  if old.status <> 'draft'
     and (to_jsonb(new) - array['status', 'retired_at']) is distinct from (to_jsonb(old) - array['status', 'retired_at']) then
    raise exception 'published consent document % cannot change; publish a new version', old.id
      using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger consent_documents_rules before insert or update on consent_documents
  for each row execute function check_consent_document();
create trigger consent_documents_no_delete before delete on consent_documents
  for each row execute function forbid_delete();

-- Every grant or withdrawal is a new row; the current state is the latest row per
-- (user, patient, document kind).
create table consent_records (
  id                   uuid primary key default gen_random_uuid(),
  user_id              uuid not null references users (id),
  patient_id           uuid references patient_profiles (id),  -- consent given on behalf of a child
  consent_document_id  uuid not null references consent_documents (id),
  decision             text not null check (decision in ('granted', 'withdrawn')),
  method               text not null check (method in ('in_app', 'paper_recorded_by_staff')),
  recorded_by          uuid references users (id),
  created_at           timestamptz not null default now(),
  check ((method = 'paper_recorded_by_staff') = (recorded_by is not null))
);
create index consent_records_lookup_idx on consent_records (user_id, patient_id, created_at desc);
create trigger consent_records_append_only before update or delete on consent_records
  for each row execute function forbid_update_delete();
create trigger consent_records_no_truncate before truncate on consent_records
  for each statement execute function forbid_update_delete();

create function check_consent_record() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.recorded_by, array['admin'], 'consent_records.recorded_by');
  if new.decision = 'granted'
     and not exists (select 1 from consent_documents where id = new.consent_document_id and status = 'published') then
    raise exception 'consent can only be granted to a published document' using errcode = 'CH004';
  end if;
  if new.patient_id is not null and not exists (
    select 1
    from guardian_relationships gr
    join parent_profiles pp on pp.id = gr.parent_profile_id
    where pp.user_id = new.user_id and gr.patient_id = new.patient_id
      and gr.verification_status in ('pending', 'verified')
  ) then
    raise exception 'consent for patient % must come from a guardian', new.patient_id using errcode = 'CH006';
  end if;
  return new;
end;
$$;
create trigger consent_records_rules before insert on consent_records
  for each row execute function check_consent_record();

-- ─── Privacy requests (access, correction, erasure, grievance, …) ────────
create table privacy_requests (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references users (id),
  patient_id       uuid references patient_profiles (id),
  kind             text not null check (kind in
                     ('access', 'correction', 'erasure', 'account_deletion', 'consent_withdrawal',
                      'grievance', 'nomination')),
  details          text check (length(details) <= 4000),
  status           text not null default 'submitted' check (status in
                     ('submitted', 'in_review', 'completed', 'rejected', 'withdrawn')),
  due_at           timestamptz not null,  -- from the clinic's response-time policy (D10)
  handled_by       uuid references users (id),
  resolution_note  text check (length(resolution_note) <= 4000),
  closed_at        timestamptz,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  check (due_at > created_at),
  check ((status in ('completed', 'rejected', 'withdrawn')) = (closed_at is not null)),
  check (status not in ('completed', 'rejected') or (resolution_note is not null and handled_by is not null))
);
create index privacy_requests_queue_idx on privacy_requests (status, due_at) where closed_at is null;
create trigger privacy_requests_set_updated_at before update on privacy_requests
  for each row execute function set_updated_at();
create trigger privacy_requests_no_delete before delete on privacy_requests
  for each row execute function forbid_delete();

create function check_privacy_request() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.handled_by, array['admin'], 'privacy_requests.handled_by');
  if tg_op = 'INSERT' then
    if new.status <> 'submitted' then
      raise exception 'privacy requests start as submitted' using errcode = 'CH004';
    end if;
  else
    perform assert_transition('privacy request', old.id, old.status, new.status, '{
      "submitted": ["in_review", "rejected", "withdrawn"],
      "in_review": ["completed", "rejected", "withdrawn"]
    }');
  end if;
  return new;
end;
$$;
create trigger privacy_requests_rules before insert or update on privacy_requests
  for each row execute function check_privacy_request();

-- ─── Legal holds ─────────────────────────────────────────────────────────
-- While a hold is active, retention and erasure procedures must skip the patient's records.
create table legal_holds (
  id           uuid primary key default gen_random_uuid(),
  patient_id   uuid not null references patient_profiles (id),
  reason       text not null check (length(btrim(reason)) between 5 and 1000),
  placed_by    uuid not null references users (id),
  placed_at    timestamptz not null default now(),
  released_by  uuid references users (id),
  released_at  timestamptz,
  check ((released_by is null) = (released_at is null))
);
create index legal_holds_active_idx on legal_holds (patient_id) where released_at is null;

create function check_legal_hold() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.placed_by, array['admin'], 'legal_holds.placed_by');
  perform assert_account_type(new.released_by, array['admin'], 'legal_holds.released_by');
  if tg_op = 'UPDATE'
     and (old.released_at is not null
          or (new.patient_id, new.reason, new.placed_by, new.placed_at)
             is distinct from (old.patient_id, old.reason, old.placed_by, old.placed_at)) then
    raise exception 'legal hold % can only be released, once', old.id using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger legal_holds_rules before insert or update on legal_holds
  for each row execute function check_legal_hold();
create trigger legal_holds_no_delete before delete on legal_holds
  for each row execute function forbid_delete();

-- ─── Audit log ───────────────────────────────────────────────────────────
-- Append-only (update, delete and truncate are refused). Records all writes, every read of
-- clinical-restricted data, every denied patient-scoped request, and views of the audit log
-- itself. details never contains clinical content, tokens or passwords.
-- entity_id and patient_id carry no foreign keys: denied requests may name ids that do not exist.
create table audit_logs (
  id                  bigint generated always as identity primary key,
  occurred_at         timestamptz not null default now(),
  actor_user_id       uuid references users (id),  -- null for system jobs and unauthenticated requests
  actor_account_type  text check (actor_account_type in ('parent', 'therapist', 'admin')),
  action              text not null check (action ~ '^[a-z_]+\.[a-z_]+$'),  -- e.g. patient.read, appointment.cancel
  outcome             text not null check (outcome in ('success', 'denied', 'error')),
  entity_type         text check (entity_type ~ '^[a-z_]+$'),
  entity_id           uuid,
  patient_id          uuid,
  break_glass_session_id  uuid references break_glass_sessions (id),
  request_id          text check (length(request_id) <= 100),
  ip_address          inet,
  details             jsonb not null default '{}'::jsonb check (jsonb_typeof(details) = 'object')
);
create index audit_logs_actor_idx on audit_logs (actor_user_id, occurred_at desc);
create index audit_logs_patient_idx on audit_logs (patient_id, occurred_at desc) where patient_id is not null;
create index audit_logs_entity_idx on audit_logs (entity_type, entity_id);
create index audit_logs_time_brin on audit_logs using brin (occurred_at);
create trigger audit_logs_append_only before update or delete on audit_logs
  for each row execute function forbid_update_delete();
create trigger audit_logs_no_truncate before truncate on audit_logs
  for each statement execute function forbid_update_delete();

-- ─── Idempotency keys ────────────────────────────────────────────────────
-- A retried POST with the same key and the same body returns the stored response for 24 hours;
-- the same key with a different body is rejected (422).
create table idempotency_keys (
  user_id          uuid not null references users (id),
  key              text not null check (key ~ '^[A-Za-z0-9_-]{16,128}$'),
  request_method   text not null check (request_method in ('POST', 'PUT', 'PATCH', 'DELETE')),
  request_path     text not null check (length(request_path) <= 500),
  request_hash     bytea not null check (octet_length(request_hash) = 32),
  status           text not null default 'in_progress' check (status in ('in_progress', 'completed')),
  response_status  smallint check (response_status between 100 and 599),
  response_body    jsonb,
  created_at       timestamptz not null default now(),
  expires_at       timestamptz not null default now() + interval '24 hours',
  primary key (user_id, key),
  check (expires_at > created_at),
  check ((status = 'completed') = (response_status is not null))
);
create index idempotency_keys_expires_idx on idempotency_keys (expires_at);
