-- 0006 · Clinical care: break-glass access, therapy plans (goals, revisions), home activities
--        (tasks, occurrences, submissions, feedback), clinical notes and progress reports.
--
-- Data classes (docs/02-architecture.md §7):
--   clinical-shared      plan parent_summary, parent-visible goals, tasks, submissions, feedback,
--                        released reports — verified guardians (with the needed flag) and the care team
--   clinical-restricted  internal observations, clinical notes, draft and approved reports — care team only
-- Admin accounts can never hold a permission that reads either class (enforced by 0009 + 0002).

-- ─── Break-glass access ──────────────────────────────────────────────────
-- Time-boxed access to an unassigned patient for an active clinical director, with a recorded
-- reason. Every read during the session is audited by the API.
create table break_glass_sessions (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references users (id),
  patient_id  uuid not null references patient_profiles (id),
  reason      text not null check (length(btrim(reason)) between 20 and 1000),
  started_at  timestamptz not null default now(),
  expires_at  timestamptz not null,
  ended_at    timestamptz,
  check (expires_at > started_at and expires_at <= started_at + interval '4 hours'),
  check (ended_at is null or ended_at >= started_at)
);
create index break_glass_sessions_lookup_idx on break_glass_sessions (user_id, patient_id, expires_at);

create function check_break_glass_session() returns trigger
language plpgsql as $$
begin
  if tg_op = 'INSERT' then
    if not is_active_clinical_director(new.user_id) then
      raise exception 'break-glass access is limited to active clinical directors' using errcode = 'CH005';
    end if;
    return new;
  end if;
  if old.ended_at is not null
     or (new.user_id, new.patient_id, new.reason, new.started_at, new.expires_at)
        is distinct from (old.user_id, old.patient_id, old.reason, old.started_at, old.expires_at) then
    raise exception 'break-glass session % can only be ended, once', old.id using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger break_glass_sessions_rules before insert or update on break_glass_sessions
  for each row execute function check_break_glass_session();
create trigger break_glass_sessions_no_delete before delete on break_glass_sessions
  for each row execute function forbid_update_delete();
create trigger break_glass_sessions_no_truncate before truncate on break_glass_sessions
  for each statement execute function forbid_update_delete();

-- True when the user may read and write clinical records of the patient: an assigned therapist
-- (see has_active_assignment) or a clinical director inside an open break-glass session.
create function has_clinical_access(p_user_id uuid, p_patient_id uuid) returns boolean
language sql stable as $$
  select has_active_assignment(p_user_id, p_patient_id)
      or (exists (select 1 from break_glass_sessions b
                  where b.user_id = p_user_id and b.patient_id = p_patient_id
                    and b.ended_at is null and now() < b.expires_at)
          and is_active_clinical_director(p_user_id))
$$;

-- The user account behind a therapist profile.
create function therapist_user_id(p_therapist_profile_id uuid) returns uuid
language sql stable as $$
  select ep.user_id
  from therapist_profiles tp
  join employee_profiles ep on ep.id = tp.employee_profile_id
  where tp.id = p_therapist_profile_id
$$;

-- Approval of a therapist's plan or report (CH005):
--   * a therapist who requires supervision never approves their own work;
--   * the author's supervisor (active, approved clinical access) or an active clinical director may;
--   * a therapist who does not require supervision may approve their own work.
create function assert_clinical_approval(p_author_therapist_id uuid, p_approver uuid, p_context text)
returns void
language plpgsql as $$
declare
  v_author_user           uuid;
  v_requires_supervision  boolean;
  v_supervisor_user       uuid;
begin
  if p_approver is null then
    return;
  end if;
  select ep.user_id, tp.requires_supervision, su.id
    into v_author_user, v_requires_supervision, v_supervisor_user
  from therapist_profiles tp
  join employee_profiles ep on ep.id = tp.employee_profile_id
  left join therapist_profiles stp on stp.id = tp.supervisor_therapist_id
                                  and stp.clinical_access_approved_at is not null
                                  and stp.clinical_access_revoked_at is null
  left join employee_profiles sep on sep.id = stp.employee_profile_id
  left join users su on su.id = sep.user_id and su.status = 'active'
  where tp.id = p_author_therapist_id;

  if p_approver = v_author_user then
    if v_requires_supervision then
      raise exception '%: a supervised therapist cannot approve their own work', p_context
        using errcode = 'CH005';
    end if;
    return;
  end if;
  if p_approver = v_supervisor_user or is_active_clinical_director(p_approver) then
    return;
  end if;
  raise exception '%: approval must come from the author''s supervisor or a clinical director', p_context
    using errcode = 'CH005';
end;
$$;

-- ─── Therapy plans ───────────────────────────────────────────────────────
create table therapy_plans (
  id                     uuid primary key default gen_random_uuid(),
  patient_id             uuid not null references patient_profiles (id),
  therapist_profile_id   uuid not null references therapist_profiles (id),  -- responsible therapist
  service_id             uuid references services (id),
  title                  text not null check (length(btrim(title)) between 2 and 200),
  parent_summary         text check (length(parent_summary) <= 4000),          -- clinical-shared
  internal_observations  text check (length(internal_observations) <= 20000),  -- clinical-restricted
  status                 text not null default 'draft' check (status in
                           ('draft', 'active', 'under_review', 'paused', 'completed', 'archived')),
  starts_on              date,
  review_on              date,
  ends_on                date,
  approved_by            uuid references users (id),
  approved_at            timestamptz,
  version                integer not null default 1 check (version >= 1),
  created_by             uuid not null references users (id),
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  check ((approved_by is null) = (approved_at is null)),
  check (status in ('draft', 'archived') or (approved_at is not null and starts_on is not null)),
  check (review_on is null or starts_on is null or review_on >= starts_on),
  check (ends_on is null or starts_on is null or ends_on >= starts_on)
);
create index therapy_plans_patient_idx on therapy_plans (patient_id, status);
create index therapy_plans_therapist_idx on therapy_plans (therapist_profile_id, status);
create trigger therapy_plans_set_updated_at before update on therapy_plans
  for each row execute function set_updated_at();
create trigger therapy_plans_bump_version before update on therapy_plans
  for each row execute function bump_version();
create trigger therapy_plans_no_delete before delete on therapy_plans
  for each row execute function forbid_delete();

-- PRD §7.3 (plus: a draft can be discarded to archived; paused or under-review plans can complete).
create function check_therapy_plan() returns trigger
language plpgsql as $$
declare
  v_fixed constant text[] := array['status', 'updated_at', 'version'];
begin
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      raise exception 'therapy plans start as draft' using errcode = 'CH004';
    end if;
    if new.created_by is distinct from therapist_user_id(new.therapist_profile_id) then
      raise exception 'a therapy plan is created by its responsible therapist' using errcode = 'CH006';
    end if;
    if not has_active_assignment(new.created_by, new.patient_id) then
      raise exception 'therapist is not assigned to patient %', new.patient_id using errcode = 'CH006';
    end if;
  else
    perform assert_transition('therapy plan', old.id, old.status, new.status, '{
      "draft":        ["active", "archived"],
      "active":       ["under_review", "paused", "completed"],
      "under_review": ["active", "completed"],
      "paused":       ["active", "completed"],
      "completed":    ["archived"]
    }');
    if new.patient_id is distinct from old.patient_id or new.created_by is distinct from old.created_by then
      raise exception 'therapy plan % cannot move to another patient or author', old.id using errcode = 'CH002';
    end if;
    if old.status in ('completed', 'archived')
       and (to_jsonb(new) - v_fixed) is distinct from (to_jsonb(old) - v_fixed) then
      raise exception 'therapy plan % is % and can no longer be edited', old.id, old.status using errcode = 'CH002';
    end if;
    if new.therapist_profile_id is distinct from old.therapist_profile_id
       and not has_active_assignment(therapist_user_id(new.therapist_profile_id), new.patient_id) then
      raise exception 'new responsible therapist is not assigned to patient %', new.patient_id using errcode = 'CH006';
    end if;
  end if;
  if new.approved_by is not null
     and (tg_op = 'INSERT' or new.approved_by is distinct from old.approved_by
          or new.approved_at is distinct from old.approved_at) then
    perform assert_clinical_approval(new.therapist_profile_id, new.approved_by, 'therapy plan');
  end if;
  return new;
end;
$$;
create trigger therapy_plans_rules before insert or update on therapy_plans
  for each row execute function check_therapy_plan();

create table therapy_plan_goals (
  id                  uuid primary key default gen_random_uuid(),
  plan_id             uuid not null references therapy_plans (id),
  description         text not null check (length(btrim(description)) between 2 and 2000),  -- clinical wording
  parent_visible      boolean not null default false,
  parent_description  text check (length(parent_description) <= 1000),  -- plain language for guardians
  status              text not null default 'active' check (status in ('active', 'achieved', 'revised', 'discontinued')),
  target_date         date,
  sort_order          integer not null default 0,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  check (not parent_visible or parent_description is not null)
);
create index therapy_plan_goals_plan_idx on therapy_plan_goals (plan_id, sort_order);
create trigger therapy_plan_goals_set_updated_at before update on therapy_plan_goals
  for each row execute function set_updated_at();

-- Goals change only while their plan is open; they are deleted only from draft plans.
create function check_therapy_plan_goal() returns trigger
language plpgsql as $$
declare
  v_plan_status text;
begin
  select status into v_plan_status from therapy_plans
   where id = case when tg_op = 'DELETE' then old.plan_id else new.plan_id end;
  if tg_op = 'DELETE' then
    if v_plan_status <> 'draft' then
      raise exception 'goals of a % plan are discontinued, not deleted', v_plan_status using errcode = 'CH002';
    end if;
    return old;
  end if;
  if v_plan_status in ('completed', 'archived') then
    raise exception 'goals of a % plan can no longer change', v_plan_status using errcode = 'CH002';
  end if;
  if tg_op = 'UPDATE' and new.plan_id is distinct from old.plan_id then
    raise exception 'a goal cannot move to another plan' using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger therapy_plan_goals_rules before insert or update or delete on therapy_plan_goals
  for each row execute function check_therapy_plan_goal();

-- Every change to a plan or its goals stores a full snapshot. Rows written by one transaction
-- share transaction_id, so a history view can show one entry per save.
create table therapy_plan_revisions (
  id              bigint generated always as identity primary key,
  plan_id         uuid not null references therapy_plans (id),
  snapshot        jsonb not null,
  changed_by      uuid references users (id),
  reason          text,
  transaction_id  xid8 not null default pg_current_xact_id(),
  created_at      timestamptz not null default now()
);
create index therapy_plan_revisions_plan_idx on therapy_plan_revisions (plan_id, id);
create trigger therapy_plan_revisions_append_only before update or delete on therapy_plan_revisions
  for each row execute function forbid_update_delete();
create trigger therapy_plan_revisions_no_truncate before truncate on therapy_plan_revisions
  for each statement execute function forbid_update_delete();

create function snapshot_therapy_plan(p_plan_id uuid) returns jsonb
language sql stable as $$
  select jsonb_build_object(
    'plan', to_jsonb(p),
    'goals', coalesce((select jsonb_agg(to_jsonb(g) order by g.sort_order, g.created_at, g.id)
                       from therapy_plan_goals g where g.plan_id = p.id), '[]'::jsonb))
  from therapy_plans p
  where p.id = p_plan_id
$$;

create function record_therapy_plan_revision() returns trigger
language plpgsql as $$
declare
  v_plan_id uuid;
begin
  if tg_table_name = 'therapy_plans' then
    v_plan_id := new.id;
  elsif tg_op = 'DELETE' then
    v_plan_id := old.plan_id;
  else
    v_plan_id := new.plan_id;
  end if;
  insert into therapy_plan_revisions (plan_id, snapshot, changed_by, reason)
  values (v_plan_id, snapshot_therapy_plan(v_plan_id), current_actor_id(),
          nullif(current_setting('app.change_reason', true), ''));
  return null;
end;
$$;
create trigger therapy_plans_record_revision after insert or update on therapy_plans
  for each row execute function record_therapy_plan_revision();
create trigger therapy_plan_goals_record_revision after insert or update or delete on therapy_plan_goals
  for each row execute function record_therapy_plan_revision();

-- ─── Home activities (therapy tasks) ─────────────────────────────────────
create table therapy_tasks (
  id                    uuid primary key default gen_random_uuid(),
  patient_id            uuid not null references patient_profiles (id),
  plan_id               uuid references therapy_plans (id),
  goal_id               uuid references therapy_plan_goals (id),
  therapist_profile_id  uuid not null references therapist_profiles (id),  -- author
  title                 text not null check (length(btrim(title)) between 2 and 200),
  category              text not null check (category in
                          ('speech_language', 'motor_skills', 'sensory', 'behaviour', 'social_communication',
                           'learning', 'daily_living', 'emotional_wellbeing', 'other')),
  instructions          text not null check (length(btrim(instructions)) between 2 and 5000),
  assignee              text not null default 'guardian' check (assignee in ('guardian', 'child_with_guardian')),
  frequency             text not null check (frequency in ('once', 'daily', 'weekly', 'custom')),
  recurrence_rule       text check (recurrence_rule ~ '^FREQ=(DAILY|WEEKLY)(;[A-Z]+=[A-Z0-9,+-]+)*$'),
  starts_on             date not null,
  ends_on               date not null,  -- due date for 'once'; last day of the series otherwise
  due_time              time not null default '20:00',  -- each occurrence is due at this clinic-local time
  priority              text not null default 'normal' check (priority in ('normal', 'high')),
  report_required       boolean not null default true,
  review_required       boolean not null default true,
  status                text not null default 'draft' check (status in
                          ('draft', 'assigned', 'in_progress', 'completed', 'cancelled')),
  assigned_at           timestamptz,
  completed_at          timestamptz,
  cancelled_at          timestamptz,
  cancellation_reason   text check (length(cancellation_reason) <= 500),
  version               integer not null default 1 check (version >= 1),
  created_by            uuid not null references users (id),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  check (ends_on >= starts_on and ends_on - starts_on <= 366),
  check ((frequency = 'custom') = (recurrence_rule is not null)),
  check (goal_id is null or plan_id is not null),
  check (status in ('draft', 'cancelled') or assigned_at is not null),
  check (status <> 'completed' or completed_at is not null),
  check (status <> 'cancelled' or cancelled_at is not null)
);
create index therapy_tasks_patient_idx on therapy_tasks (patient_id, status);
create index therapy_tasks_therapist_idx on therapy_tasks (therapist_profile_id, status);
create trigger therapy_tasks_set_updated_at before update on therapy_tasks
  for each row execute function set_updated_at();
create trigger therapy_tasks_bump_version before update on therapy_tasks
  for each row execute function bump_version();

-- PRD §7.2: draft → assigned → in_progress → completed; cancelled from any non-final status.
create function check_therapy_task() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if old.status <> 'draft' then
      raise exception 'task % was assigned and can only be cancelled', old.id using errcode = 'CH002';
    end if;
    return old;
  end if;
  if tg_op = 'INSERT' then
    if new.status not in ('draft', 'assigned') then
      raise exception 'tasks start as draft or assigned' using errcode = 'CH004';
    end if;
    if new.created_by is distinct from therapist_user_id(new.therapist_profile_id) then
      raise exception 'a task is created by its authoring therapist' using errcode = 'CH006';
    end if;
    if not has_active_assignment(new.created_by, new.patient_id) then
      raise exception 'therapist is not assigned to patient %', new.patient_id using errcode = 'CH006';
    end if;
  else
    perform assert_transition('task', old.id, old.status, new.status, '{
      "draft":       ["assigned", "cancelled"],
      "assigned":    ["in_progress", "completed", "cancelled"],
      "in_progress": ["completed", "cancelled"]
    }');
    if new.patient_id is distinct from old.patient_id or new.created_by is distinct from old.created_by then
      raise exception 'task % cannot move to another patient or author', old.id using errcode = 'CH002';
    end if;
  end if;
  if new.plan_id is not null
     and not exists (select 1 from therapy_plans where id = new.plan_id and patient_id = new.patient_id) then
    raise exception 'plan % does not belong to patient %', new.plan_id, new.patient_id using errcode = 'CH003';
  end if;
  if new.goal_id is not null
     and not exists (select 1 from therapy_plan_goals where id = new.goal_id and plan_id = new.plan_id) then
    raise exception 'goal % does not belong to plan %', new.goal_id, new.plan_id using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger therapy_tasks_rules before insert or update or delete on therapy_tasks
  for each row execute function check_therapy_task();

create table task_resources (
  task_id      uuid not null references therapy_tasks (id) on delete cascade,
  resource_id  uuid not null references resources (id),
  added_at     timestamptz not null default now(),
  primary key (task_id, resource_id)
);

create function check_task_resource() returns trigger
language plpgsql as $$
begin
  if not exists (select 1 from resources where id = new.resource_id and status = 'approved') then
    raise exception 'resource % is not approved', new.resource_id using errcode = 'CH005';
  end if;
  return new;
end;
$$;
create trigger task_resources_approved_only before insert or update on task_resources
  for each row execute function check_task_resource();

-- One row per scheduled repetition. Each has its own status, submissions and feedback.
create table task_occurrences (
  id                uuid primary key default gen_random_uuid(),
  task_id           uuid not null references therapy_tasks (id),
  sequence          integer not null check (sequence >= 1),
  due_at            timestamptz not null,
  status            text not null default 'assigned' check (status in
                      ('assigned', 'submitted', 'reviewed', 'needs_revision', 'completed', 'overdue', 'cancelled')),
  completed_at      timestamptz,
  overdue_at        timestamptz,
  reminder_sent_at  timestamptz,
  cancelled_at      timestamptz,
  version           integer not null default 1 check (version >= 1),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  unique (task_id, sequence),
  unique (task_id, due_at),
  check (status <> 'completed' or completed_at is not null),
  check (status <> 'overdue' or overdue_at is not null),
  check (status <> 'cancelled' or cancelled_at is not null)
);
create index task_occurrences_open_due_idx on task_occurrences (due_at) where status = 'assigned';
create trigger task_occurrences_set_updated_at before update on task_occurrences
  for each row execute function set_updated_at();
create trigger task_occurrences_bump_version before update on task_occurrences
  for each row execute function bump_version();
create trigger task_occurrences_no_delete before delete on task_occurrences
  for each row execute function forbid_delete();

-- PRD §7.2 occurrence table. reviewed, completed and cancelled are final.
create function check_task_occurrence() returns trigger
language plpgsql as $$
begin
  if tg_op = 'INSERT' then
    if new.status <> 'assigned' then
      raise exception 'occurrences start as assigned' using errcode = 'CH004';
    end if;
    if not exists (select 1 from therapy_tasks where id = new.task_id and status in ('assigned', 'in_progress')) then
      raise exception 'occurrences are created only for assigned tasks' using errcode = 'CH004';
    end if;
    return new;
  end if;
  perform assert_transition('task occurrence', old.id, old.status, new.status, '{
    "assigned":       ["submitted", "completed", "overdue", "cancelled"],
    "overdue":        ["submitted", "completed", "cancelled"],
    "submitted":      ["reviewed", "needs_revision", "cancelled"],
    "needs_revision": ["submitted", "completed", "cancelled"]
  }');
  if new.task_id is distinct from old.task_id then
    raise exception 'an occurrence cannot move to another task' using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger task_occurrences_rules before insert or update on task_occurrences
  for each row execute function check_task_occurrence();

-- What a guardian reports. Never edited: a correction is a new submission.
create table task_submissions (
  id                      uuid primary key default gen_random_uuid(),
  occurrence_id           uuid not null references task_occurrences (id),
  submitted_by            uuid not null references users (id),
  completion_status       text not null check (completion_status in ('done', 'partly_done', 'not_done')),
  completed_on            date,
  observations            text check (length(observations) <= 4000),
  feedback                text check (length(feedback) <= 4000),
  questions               text check (length(questions) <= 2000),
  corrects_submission_id  uuid references task_submissions (id),
  created_at              timestamptz not null default now(),
  check (completion_status = 'not_done' or completed_on is not null)
);
create index task_submissions_occurrence_idx on task_submissions (occurrence_id, created_at);
create trigger task_submissions_append_only before update or delete on task_submissions
  for each row execute function forbid_update_delete();
create trigger task_submissions_no_truncate before truncate on task_submissions
  for each statement execute function forbid_update_delete();

create function check_task_submission() returns trigger
language plpgsql as $$
declare
  v_patient_id  uuid;
  v_status      text;
begin
  select t.patient_id, o.status into v_patient_id, v_status
    from task_occurrences o join therapy_tasks t on t.id = o.task_id
   where o.id = new.occurrence_id;
  if not is_verified_guardian(new.submitted_by, v_patient_id) then
    raise exception 'submitter is not a verified guardian of patient %', v_patient_id using errcode = 'CH006';
  end if;
  if v_status in ('reviewed', 'cancelled') then
    raise exception 'occurrence % is % and closed for submissions', new.occurrence_id, v_status
      using errcode = 'CH004';
  end if;
  if new.corrects_submission_id is not null
     and not exists (select 1 from task_submissions
                     where id = new.corrects_submission_id and occurrence_id = new.occurrence_id) then
    raise exception 'a correction must refer to a submission of the same occurrence' using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger task_submissions_rules before insert on task_submissions
  for each row execute function check_task_submission();

create table task_submission_attachments (
  submission_id  uuid not null references task_submissions (id),
  attachment_id  uuid not null unique references attachments (id),
  primary key (submission_id, attachment_id)
);
create trigger task_submission_attachments_append_only before update or delete on task_submission_attachments
  for each row execute function forbid_update_delete();

create function check_task_submission_attachment() returns trigger
language plpgsql as $$
begin
  if not exists (
    select 1
    from task_submissions s
    join task_occurrences o on o.id = s.occurrence_id
    join therapy_tasks t on t.id = o.task_id
    join attachments a on a.id = new.attachment_id
    where s.id = new.submission_id
      and a.purpose = 'task_submission'
      and a.status = 'available'
      and a.uploaded_by = s.submitted_by
      and a.patient_id = t.patient_id
  ) then
    raise exception 'attachment % cannot be linked to submission %', new.attachment_id, new.submission_id
      using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger task_submission_attachments_rules before insert on task_submission_attachments
  for each row execute function check_task_submission_attachment();

-- Therapist responses. Never edited.
create table task_feedback (
  id              uuid primary key default gen_random_uuid(),
  occurrence_id   uuid not null references task_occurrences (id),
  submission_id   uuid references task_submissions (id),
  author_user_id  uuid not null references users (id),
  kind            text not null check (kind in
                    ('acknowledgement', 'revision_request', 'clarification_request', 'comment')),
  body            text check (length(body) <= 4000),
  created_at      timestamptz not null default now(),
  check (kind = 'acknowledgement' or body is not null)
);
create index task_feedback_occurrence_idx on task_feedback (occurrence_id, created_at);
create trigger task_feedback_append_only before update or delete on task_feedback
  for each row execute function forbid_update_delete();
create trigger task_feedback_no_truncate before truncate on task_feedback
  for each statement execute function forbid_update_delete();

create function check_task_feedback() returns trigger
language plpgsql as $$
declare
  v_patient_id uuid;
begin
  select t.patient_id into v_patient_id
    from task_occurrences o join therapy_tasks t on t.id = o.task_id
   where o.id = new.occurrence_id;
  if not has_active_assignment(new.author_user_id, v_patient_id) then
    raise exception 'feedback author is not assigned to patient %', v_patient_id using errcode = 'CH006';
  end if;
  if new.submission_id is not null
     and not exists (select 1 from task_submissions
                     where id = new.submission_id and occurrence_id = new.occurrence_id) then
    raise exception 'submission % does not belong to occurrence %', new.submission_id, new.occurrence_id
      using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger task_feedback_rules before insert on task_feedback
  for each row execute function check_task_feedback();

-- ─── Clinical notes (clinical-restricted) ────────────────────────────────
-- Visible to the author only by default (D13); the author may share a note with the care team.
-- Signed notes never change; a correction is a new note that amends the original.
create table clinical_notes (
  id              uuid primary key default gen_random_uuid(),
  patient_id      uuid not null references patient_profiles (id),
  author_user_id  uuid not null references users (id),
  appointment_id  uuid references appointments (id),
  note_type       text not null check (note_type in ('session', 'assessment', 'observation', 'consultation', 'other')),
  visibility      text not null default 'author_only' check (visibility in ('author_only', 'care_team')),
  body            text not null check (length(btrim(body)) between 1 and 20000),
  status          text not null default 'draft' check (status in ('draft', 'signed')),
  signed_at       timestamptz,
  amends_note_id  uuid references clinical_notes (id),
  version         integer not null default 1 check (version >= 1),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  check ((status = 'signed') = (signed_at is not null)),
  check (amends_note_id is null or amends_note_id <> id)
);
create index clinical_notes_patient_idx on clinical_notes (patient_id, created_at desc);
create index clinical_notes_author_idx on clinical_notes (author_user_id, status);
create trigger clinical_notes_set_updated_at before update on clinical_notes
  for each row execute function set_updated_at();
create trigger clinical_notes_bump_version before update on clinical_notes
  for each row execute function bump_version();

create function check_clinical_note() returns trigger
language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if old.status = 'signed' then
      raise exception 'signed clinical note % cannot be deleted', old.id using errcode = 'CH002';
    end if;
    return old;
  end if;
  if tg_op = 'UPDATE' then
    if old.status = 'signed' then
      raise exception 'signed clinical note % cannot change; write an amending note', old.id using errcode = 'CH002';
    end if;
    perform assert_transition('clinical note', old.id, old.status, new.status, '{"draft": ["signed"]}');
    if new.patient_id is distinct from old.patient_id or new.author_user_id is distinct from old.author_user_id then
      raise exception 'clinical note % cannot move to another patient or author', old.id using errcode = 'CH002';
    end if;
  elsif not has_clinical_access(new.author_user_id, new.patient_id) then
    raise exception 'author has no clinical access to patient %', new.patient_id using errcode = 'CH006';
  end if;
  if new.amends_note_id is not null
     and not exists (select 1 from clinical_notes
                     where id = new.amends_note_id and patient_id = new.patient_id and status = 'signed') then
    raise exception 'an amendment must refer to a signed note of the same patient' using errcode = 'CH003';
  end if;
  if new.appointment_id is not null
     and not exists (select 1 from appointments where id = new.appointment_id and patient_id = new.patient_id) then
    raise exception 'appointment % does not belong to patient %', new.appointment_id, new.patient_id
      using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger clinical_notes_rules before insert or update or delete on clinical_notes
  for each row execute function check_clinical_note();

-- ─── Progress reports ────────────────────────────────────────────────────
-- PRD §7.4: draft → approved → released → withdrawn (plus approved → draft to reopen before
-- release). Content changes only in draft. Released reports are immutable except withdrawal;
-- a withdrawn report disappears from guardians' views but stays in the record.
create table progress_reports (
  id                    uuid primary key default gen_random_uuid(),
  patient_id            uuid not null references patient_profiles (id),
  therapist_profile_id  uuid not null references therapist_profiles (id),  -- author
  plan_id               uuid references therapy_plans (id),
  title                 text not null check (length(btrim(title)) between 2 and 200),
  period_start          date not null,
  period_end            date not null,
  body                  text check (length(body) <= 50000),
  attachment_id         uuid unique references attachments (id),
  status                text not null default 'draft' check (status in ('draft', 'approved', 'released', 'withdrawn')),
  approved_by           uuid references users (id),
  approved_at           timestamptz,
  released_by           uuid references users (id),
  released_at           timestamptz,
  withdrawn_by          uuid references users (id),
  withdrawn_at          timestamptz,
  withdrawal_reason     text check (length(withdrawal_reason) <= 500),
  version               integer not null default 1 check (version >= 1),
  created_by            uuid not null references users (id),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  check (period_end >= period_start),
  check (num_nonnulls(body, attachment_id) >= 1),
  check ((approved_by is null) = (approved_at is null)),
  check ((status = 'draft') = (approved_at is null)),
  check ((status in ('released', 'withdrawn')) = (released_at is not null and released_by is not null)),
  check ((status = 'withdrawn') = (withdrawn_at is not null and withdrawn_by is not null and withdrawal_reason is not null))
);
create index progress_reports_patient_idx on progress_reports (patient_id, status);
create trigger progress_reports_set_updated_at before update on progress_reports
  for each row execute function set_updated_at();
create trigger progress_reports_bump_version before update on progress_reports
  for each row execute function bump_version();

create function check_progress_report() returns trigger
language plpgsql as $$
declare
  v_workflow constant text[] := array['status', 'approved_by', 'approved_at', 'released_by', 'released_at',
                                      'withdrawn_by', 'withdrawn_at', 'withdrawal_reason', 'updated_at', 'version'];
begin
  if tg_op = 'DELETE' then
    if old.status <> 'draft' then
      raise exception 'progress report % is % and cannot be deleted', old.id, old.status using errcode = 'CH002';
    end if;
    return old;
  end if;
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      raise exception 'progress reports start as draft' using errcode = 'CH004';
    end if;
    if new.created_by is distinct from therapist_user_id(new.therapist_profile_id) then
      raise exception 'a progress report is created by its authoring therapist' using errcode = 'CH006';
    end if;
    if not has_active_assignment(new.created_by, new.patient_id) then
      raise exception 'therapist is not assigned to patient %', new.patient_id using errcode = 'CH006';
    end if;
  else
    perform assert_transition('progress report', old.id, old.status, new.status, '{
      "draft":    ["approved"],
      "approved": ["draft", "released"],
      "released": ["withdrawn"]
    }');
    if old.status <> 'draft' and (to_jsonb(new) - v_workflow) is distinct from (to_jsonb(old) - v_workflow) then
      raise exception 'progress report % is %: reopen it as a draft to change its content', old.id, old.status
        using errcode = 'CH002';
    end if;
    if old.status in ('released', 'withdrawn')
       and (new.approved_by, new.approved_at, new.released_by, new.released_at)
           is distinct from (old.approved_by, old.approved_at, old.released_by, old.released_at) then
      raise exception 'released progress report % cannot change' , old.id using errcode = 'CH002';
    end if;
    if new.status = 'released' and old.status <> 'released'
       and not has_active_assignment(new.released_by, new.patient_id) then
      raise exception 'reports are released by a therapist assigned to the patient' using errcode = 'CH006';
    end if;
    if new.status = 'withdrawn' and old.status <> 'withdrawn'
       and not (has_active_assignment(new.withdrawn_by, new.patient_id)
                or is_active_clinical_director(new.withdrawn_by)) then
      raise exception 'reports are withdrawn by an assigned therapist or a clinical director' using errcode = 'CH006';
    end if;
  end if;
  if new.approved_by is not null
     and (tg_op = 'INSERT' or new.approved_by is distinct from old.approved_by
          or new.approved_at is distinct from old.approved_at) then
    perform assert_clinical_approval(new.therapist_profile_id, new.approved_by, 'progress report');
  end if;
  if new.plan_id is not null
     and not exists (select 1 from therapy_plans where id = new.plan_id and patient_id = new.patient_id) then
    raise exception 'plan % does not belong to patient %', new.plan_id, new.patient_id using errcode = 'CH003';
  end if;
  if new.attachment_id is not null
     and not exists (select 1 from attachments where id = new.attachment_id
                     and purpose = 'progress_report' and patient_id = new.patient_id) then
    raise exception 'attachment % is not a report file of patient %', new.attachment_id, new.patient_id
      using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger progress_reports_rules before insert or update or delete on progress_reports
  for each row execute function check_progress_report();
