-- 0001 · Extensions, shared types and helper functions
--
-- Custom error codes raised by triggers (mapped to HTTP errors by the API):
--   CH001  append-only table: update/delete/truncate refused
--   CH002  immutable value: field or record can no longer change
--   CH003  account-type mismatch: role, permission or profile does not fit the account type
--   CH004  invalid status transition
--   CH005  approval rule violated (supervision / two-person rule)
--   CH006  relationship rule violated: the user has no qualifying link to the patient
--          (verified guardian with the needed permission, or active therapist assignment)
--
-- These checks are defence in depth. The API authorises every request first (AccessPolicy) and
-- answers before the database would refuse; a CH0xx error reaching the API indicates a bug.

-- btree_gist lets exclusion constraints combine "=" on ids with "&&" (overlap) on time ranges.
create extension if not exists btree_gist;

-- A range of times of day, used for weekly availability rules.
create type timerange as range (subtype = time);

-- Keeps updated_at current on every UPDATE.
create function set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- Optimistic concurrency: every UPDATE increments version. The API updates with
--   ... where id = $1 and version = $expected
-- and answers 409 when no row matches.
create function bump_version() returns trigger
language plpgsql as $$
begin
  new.version := old.version + 1;
  return new;
end;
$$;

-- Makes a table append-only: rows may be inserted, never changed, deleted or truncated.
create function forbid_update_delete() returns trigger
language plpgsql as $$
begin
  raise exception '% is append-only: % is not allowed', tg_table_name, lower(tg_op)
    using errcode = 'CH001';
end;
$$;

-- State machines: fails with CH004 unless p_to is listed for p_from in p_allowed, a JSON object
-- such as {"pending": ["confirmed", "cancelled"], "confirmed": ["completed"]}. Statuses with no
-- entry are final. Unchanged status always passes.
create function assert_transition(p_entity text, p_id uuid, p_from text, p_to text, p_allowed jsonb)
returns void
language plpgsql as $$
begin
  if p_from is distinct from p_to and not coalesce((p_allowed -> p_from) ? p_to, false) then
    raise exception '% % cannot move from % to %', p_entity, p_id, p_from, p_to using errcode = 'CH004';
  end if;
end;
$$;

-- Records that are closed or archived instead of deleted.
create function forbid_delete() returns trigger
language plpgsql as $$
begin
  raise exception '% rows cannot be deleted: change their status instead', tg_table_name
    using errcode = 'CH002';
end;
$$;

-- Today's date at the clinic (all branches are in India: UTC+05:30, no daylight saving).
-- Database sessions run in UTC, so current_date would be wrong between 00:00 and 05:30 IST.
create function clinic_today() returns date
language sql stable as $$
  select (now() at time zone 'Asia/Kolkata')::date
$$;

-- The user performing the current transaction, set by the API with
--   select set_config('app.actor_user_id', '<uuid>', true);
-- Returns null for system jobs or when unset.
create function current_actor_id() returns uuid
language sql stable as $$
  select nullif(current_setting('app.actor_user_id', true), '')::uuid
$$;

-- Fails with CH003 unless the user exists and has one of the expected account types.
create function assert_account_type(p_user_id uuid, p_expected text[], p_context text) returns void
language plpgsql as $$
declare
  v_type text;
begin
  if p_user_id is null then
    return;
  end if;
  select account_type into v_type from users where id = p_user_id;
  if v_type is null then
    raise exception '%: user % does not exist', p_context, p_user_id using errcode = 'CH003';
  end if;
  if not (v_type = any (p_expected)) then
    raise exception '%: user % has account type %, expected one of %',
      p_context, p_user_id, v_type, p_expected using errcode = 'CH003';
  end if;
end;
$$;
