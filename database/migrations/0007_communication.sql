-- 0007 · Communication: conversations, messages, escalations, announcements, notifications,
--        devices and notification preferences
--
-- Messaging is not an emergency service and is answered during clinic hours (D12); every
-- messaging screen says so. Parents message only assigned therapists and clinic support.

-- ─── Conversations ───────────────────────────────────────────────────────
create table conversations (
  id               uuid primary key default gen_random_uuid(),
  kind             text not null check (kind in ('guardian_therapist', 'guardian_support', 'care_team')),
  patient_id       uuid references patient_profiles (id),  -- optional only for general support questions
  subject          text check (length(subject) <= 200),
  status           text not null default 'open' check (status in ('open', 'closed')),
  created_by       uuid not null references users (id),
  closed_at        timestamptz,
  last_message_at  timestamptz,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  check (kind = 'guardian_support' or patient_id is not null),
  check ((status = 'closed') = (closed_at is not null))
);
create index conversations_patient_idx on conversations (patient_id) where patient_id is not null;
create trigger conversations_set_updated_at before update on conversations
  for each row execute function set_updated_at();
create trigger conversations_no_delete before delete on conversations
  for each row execute function forbid_delete();

create table conversation_participants (
  conversation_id  uuid not null references conversations (id),
  user_id          uuid not null references users (id),
  role             text not null check (role in ('guardian', 'therapist', 'support')),
  joined_at        timestamptz not null default now(),
  left_at          timestamptz,
  last_read_at     timestamptz,
  muted            boolean not null default false,
  primary key (conversation_id, user_id),
  check (left_at is null or left_at >= joined_at)
);
create index conversation_participants_user_idx on conversation_participants (user_id) where left_at is null;

-- Who may take part (checked when a participant is added):
--   guardian_therapist  verified guardians with can_message + therapists assigned to the patient
--   guardian_support    the parent (a verified guardian with can_message when a patient is set) + admin support staff
--   care_team           assigned therapists only (clinical discussion: never parents or admin accounts)
create function check_conversation_participant() returns trigger
language plpgsql as $$
declare
  v_kind        text;
  v_patient_id  uuid;
begin
  if tg_op = 'UPDATE' and (new.conversation_id, new.user_id, new.role, new.joined_at)
                          is distinct from (old.conversation_id, old.user_id, old.role, old.joined_at) then
    raise exception 'participants can only change read state, mute or leave' using errcode = 'CH002';
  end if;
  if tg_op = 'UPDATE' then
    return new;
  end if;

  select kind, patient_id into v_kind, v_patient_id from conversations where id = new.conversation_id;
  perform assert_account_type(new.user_id,
    case new.role when 'guardian' then array['parent'] when 'therapist' then array['therapist'] else array['admin'] end,
    format('conversation role %s', new.role));

  if new.role = 'guardian' then
    if v_kind = 'care_team' then
      raise exception 'parents cannot join care-team conversations' using errcode = 'CH006';
    end if;
    if v_patient_id is not null and not is_verified_guardian(new.user_id, v_patient_id, 'message') then
      raise exception 'guardian may not message about patient %', v_patient_id using errcode = 'CH006';
    end if;
  elsif new.role = 'therapist' then
    if v_kind = 'guardian_support' then
      raise exception 'support conversations are staffed by clinic support' using errcode = 'CH006';
    end if;
    if not has_active_assignment(new.user_id, v_patient_id) then
      raise exception 'therapist is not assigned to patient %', v_patient_id using errcode = 'CH006';
    end if;
  elsif v_kind <> 'guardian_support' then
    raise exception 'support staff take part only in support conversations' using errcode = 'CH006';
  end if;
  return new;
end;
$$;
create trigger conversation_participants_rules before insert or update on conversation_participants
  for each row execute function check_conversation_participant();
create trigger conversation_participants_no_delete before delete on conversation_participants
  for each row execute function forbid_delete();

-- ─── Messages ────────────────────────────────────────────────────────────
-- Never edited or deleted. A moderator may hide a message; the content is kept for the record.
create table messages (
  id               uuid primary key default gen_random_uuid(),
  conversation_id  uuid not null references conversations (id),
  sender_user_id   uuid references users (id),  -- null for system messages
  kind             text not null default 'text' check (kind in ('text', 'system')),
  body             text check (length(body) <= 4000),
  hidden_at        timestamptz,
  hidden_by        uuid references users (id),
  hidden_reason    text check (length(hidden_reason) <= 500),
  created_at       timestamptz not null default now(),
  check ((kind = 'system') = (sender_user_id is null)),
  check (kind <> 'system' or body is not null),
  check (num_nonnulls(hidden_at, hidden_by, hidden_reason) in (0, 3))
);
create index messages_conversation_idx on messages (conversation_id, created_at, id);

-- A sender must still qualify when the message is sent, not only when they joined: a guardian
-- whose link was revoked (or whose messaging permission was removed), or a therapist whose
-- assignment ended, can no longer post about the patient.
create function check_message() returns trigger
language plpgsql as $$
declare
  v_role        text;
  v_patient_id  uuid;
begin
  if tg_op = 'INSERT' then
    if new.hidden_at is not null then
      raise exception 'messages cannot be created hidden' using errcode = 'CH004';
    end if;
    if new.sender_user_id is not null then
      select p.role, c.patient_id into v_role, v_patient_id
      from conversation_participants p
      join conversations c on c.id = p.conversation_id
      where p.conversation_id = new.conversation_id and p.user_id = new.sender_user_id
        and p.left_at is null and c.status = 'open';
      if not found then
        raise exception 'sender is not an active participant of open conversation %', new.conversation_id
          using errcode = 'CH006';
      end if;
      if v_patient_id is not null
         and ((v_role = 'guardian' and not is_verified_guardian(new.sender_user_id, v_patient_id, 'message'))
              or (v_role = 'therapist' and not has_active_assignment(new.sender_user_id, v_patient_id))) then
        raise exception 'sender % no longer has a qualifying link to patient %', new.sender_user_id, v_patient_id
          using errcode = 'CH006';
      end if;
    end if;
    return new;
  end if;
  if old.hidden_at is not null
     or (to_jsonb(new) - array['hidden_at', 'hidden_by', 'hidden_reason'])
        is distinct from (to_jsonb(old) - array['hidden_at', 'hidden_by', 'hidden_reason']) then
    raise exception 'message % cannot be edited; it can only be hidden, once', old.id using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger messages_rules before insert or update on messages
  for each row execute function check_message();
create trigger messages_no_delete before delete on messages
  for each row execute function forbid_update_delete();
create trigger messages_no_truncate before truncate on messages
  for each statement execute function forbid_update_delete();

create table message_attachments (
  message_id     uuid not null references messages (id),
  attachment_id  uuid not null unique references attachments (id),
  primary key (message_id, attachment_id)
);
create trigger message_attachments_append_only before update or delete on message_attachments
  for each row execute function forbid_update_delete();

create function check_message_attachment() returns trigger
language plpgsql as $$
begin
  if not exists (
    select 1
    from messages m
    join conversations c on c.id = m.conversation_id
    join attachments a on a.id = new.attachment_id
    where m.id = new.message_id
      and a.purpose = 'message'
      and a.status = 'available'
      and a.uploaded_by = m.sender_user_id
      and a.patient_id is not distinct from c.patient_id
  ) then
    raise exception 'attachment % cannot be linked to message %', new.attachment_id, new.message_id
      using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger message_attachments_rules before insert on message_attachments
  for each row execute function check_message_attachment();

-- ─── Escalations ─────────────────────────────────────────────────────────
-- Staff raise an escalation from a message or a patient record. Clinical and safeguarding
-- escalations are handled by the clinical director; others by clinic administration.
create table escalations (
  id               uuid primary key default gen_random_uuid(),
  kind             text not null check (kind in ('clinical', 'safeguarding', 'administrative', 'technical')),
  patient_id       uuid references patient_profiles (id),
  conversation_id  uuid references conversations (id),
  message_id       uuid references messages (id),
  raised_by        uuid not null references users (id),
  summary          text not null check (length(btrim(summary)) between 5 and 2000),
  priority         text not null default 'routine' check (priority in ('routine', 'priority')),
  status           text not null default 'open' check (status in ('open', 'acknowledged', 'resolved')),
  assigned_to      uuid references users (id),
  acknowledged_at  timestamptz,
  resolved_at      timestamptz,
  resolution_note  text check (length(resolution_note) <= 2000),
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  check (status = 'open' or acknowledged_at is not null),
  check ((status = 'resolved') = (resolved_at is not null and resolution_note is not null))
);
create index escalations_queue_idx on escalations (kind, status, created_at) where status <> 'resolved';
create trigger escalations_set_updated_at before update on escalations
  for each row execute function set_updated_at();
create trigger escalations_no_delete before delete on escalations
  for each row execute function forbid_delete();

create function check_escalation() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.raised_by, array['therapist', 'admin'], 'escalations.raised_by');
  if tg_op = 'INSERT' then
    if new.status <> 'open' then
      raise exception 'escalations start as open' using errcode = 'CH004';
    end if;
  else
    perform assert_transition('escalation', old.id, old.status, new.status,
      '{"open": ["acknowledged", "resolved"], "acknowledged": ["resolved"]}');
  end if;
  if new.assigned_to is not null then
    if new.kind in ('clinical', 'safeguarding') then
      if not is_active_clinical_director(new.assigned_to) then
        raise exception 'clinical escalations are handled by the clinical director' using errcode = 'CH005';
      end if;
    else
      perform assert_account_type(new.assigned_to, array['admin'], 'administrative escalation handler');
    end if;
  end if;
  return new;
end;
$$;
create trigger escalations_rules before insert or update on escalations
  for each row execute function check_escalation();

-- ─── Announcements ───────────────────────────────────────────────────────
-- Clinic-wide notices. Never contain patient information.
create table announcements (
  id            uuid primary key default gen_random_uuid(),
  branch_id     uuid references clinic_branches (id),  -- null = all branches
  audience      text not null check (audience in ('everyone', 'parents', 'staff', 'therapists', 'admins')),
  title         text not null check (length(btrim(title)) between 2 and 120),
  body          text not null check (length(btrim(body)) between 2 and 4000),
  status        text not null default 'draft' check (status in ('draft', 'published', 'expired', 'withdrawn')),
  publish_at    timestamptz,
  expires_at    timestamptz,
  created_by    uuid not null references users (id),
  published_by  uuid references users (id),
  published_at  timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  check (expires_at is null or publish_at is null or expires_at > publish_at),
  check (status not in ('published', 'expired') or (published_by is not null and published_at is not null))
);
create index announcements_live_idx on announcements (status, publish_at) where status = 'published';
create trigger announcements_set_updated_at before update on announcements
  for each row execute function set_updated_at();

create function check_announcement() returns trigger
language plpgsql as $$
begin
  perform assert_account_type(new.created_by, array['admin'], 'announcements.created_by');
  perform assert_account_type(new.published_by, array['admin'], 'announcements.published_by');
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      raise exception 'announcements start as draft' using errcode = 'CH004';
    end if;
  else
    perform assert_transition('announcement', old.id, old.status, new.status,
      '{"draft": ["published", "withdrawn"], "published": ["expired", "withdrawn"]}');
  end if;
  return new;
end;
$$;
create trigger announcements_rules before insert or update on announcements
  for each row execute function check_announcement();

-- ─── Notifications ───────────────────────────────────────────────────────
-- title/body are shown only inside the app after sign-in. Push (and lock-screen) text is chosen
-- from a fixed list of generic phrases, so a push can never carry a name, service or task.
create table notifications (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null references users (id),
  category       text not null check (category in
                   ('task', 'task_feedback', 'appointment', 'report', 'message', 'announcement', 'account', 'security')),
  event_type     text not null check (event_type ~ '^[a-z_]+\.[a-z_]+$'),  -- e.g. appointment.confirmed
  title          text not null check (length(btrim(title)) between 1 and 200),
  body           text not null check (length(body) <= 1000),
  push_title     text not null default 'CIMHANS Care' check (push_title in ('CIMHANS Care')),
  push_body      text not null default 'You have a new update.' check (push_body in
                   ('You have a new update.', 'You have a new message.', 'You have a reminder.')),
  link_path      text check (link_path ~ '^/[A-Za-z0-9/_-]*$'),  -- in-app route containing ids only
  patient_id     uuid references patient_profiles (id),  -- in-app filtering only; never sent in a push
  read_at        timestamptz,
  push_status    text not null default 'pending' check (push_status in ('pending', 'sent', 'failed', 'skipped')),
  push_attempts  smallint not null default 0 check (push_attempts between 0 and 20),
  push_sent_at   timestamptz,
  email_status   text not null default 'skipped' check (email_status in ('pending', 'sent', 'failed', 'skipped')),
  created_at     timestamptz not null default now(),
  check (push_status <> 'sent' or push_sent_at is not null)
);
create index notifications_user_idx on notifications (user_id, created_at desc);
create index notifications_unread_idx on notifications (user_id) where read_at is null;
create index notifications_push_queue_idx on notifications (created_at) where push_status = 'pending';

create table user_devices (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references users (id),
  platform      text not null check (platform in ('android', 'ios', 'web')),
  fcm_token     text not null unique check (length(fcm_token) between 20 and 4096),
  app_version   text check (length(app_version) <= 40),
  locale        text check (locale ~ '^[a-z]{2}(-[A-Z]{2})?$'),
  last_seen_at  timestamptz not null default now(),
  revoked_at    timestamptz,
  created_at    timestamptz not null default now()
);
create index user_devices_user_idx on user_devices (user_id) where revoked_at is null;

-- No row = the category default (push on, email off). Account and security notices are always
-- sent by push and email, whatever the stored preference; a row cannot switch them off.
create table notification_preferences (
  user_id        uuid not null references users (id),
  category       text not null check (category in
                   ('task', 'task_feedback', 'appointment', 'report', 'message', 'announcement', 'account', 'security')),
  push_enabled   boolean not null default true,
  email_enabled  boolean not null default false,
  updated_at     timestamptz not null default now(),
  primary key (user_id, category),
  check (category not in ('account', 'security') or (push_enabled and email_enabled))
);
create trigger notification_preferences_set_updated_at before update on notification_preferences
  for each row execute function set_updated_at();
