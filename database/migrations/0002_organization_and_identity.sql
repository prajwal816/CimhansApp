-- 0002 · Organisation (branches, hours, holidays, settings) and identity (users, roles, permissions)

-- ─── Branches ────────────────────────────────────────────────────────────
create table clinic_branches (
  id             uuid primary key default gen_random_uuid(),
  code           text not null unique check (code ~ '^[a-z0-9-]{2,32}$'),
  name           text not null check (length(btrim(name)) between 2 and 120),
  address_line1  text check (length(address_line1) <= 200),
  address_line2  text check (length(address_line2) <= 200),
  city           text check (length(city) <= 80),
  state          text check (length(state) <= 80),
  postal_code    text check (postal_code ~ '^[0-9]{6}$'),
  country_code   char(2) not null default 'IN',
  timezone       text not null default 'Asia/Kolkata',
  phone_e164     text check (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  email          text check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  is_active      boolean not null default true,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);
create trigger clinic_branches_set_updated_at before update on clinic_branches
  for each row execute function set_updated_at();

-- Opening hours. weekday follows ISO 8601: 1 = Monday … 7 = Sunday. No row = closed that day.
create table branch_hours (
  id         uuid primary key default gen_random_uuid(),
  branch_id  uuid not null references clinic_branches (id) on delete cascade,
  weekday    smallint not null check (weekday between 1 and 7),
  opens_at   time not null,
  closes_at  time not null,
  check (opens_at < closes_at),
  unique (branch_id, weekday)
);

-- ─── Users ───────────────────────────────────────────────────────────────
-- One row per login. account_type is chosen at creation and can never change (trigger below).
create table users (
  id                   uuid primary key default gen_random_uuid(),
  auth_provider        text not null default 'firebase' check (auth_provider in ('firebase')),
  auth_subject         text not null check (length(auth_subject) between 1 and 128),
  account_type         text not null check (account_type in ('parent', 'therapist', 'admin')),
  email                text not null check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and length(email) <= 254),
  email_verified_at    timestamptz,
  phone_e164           text check (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  phone_verified_at    timestamptz,
  full_name            text not null check (length(btrim(full_name)) between 1 and 120),
  preferred_language   text not null default 'en' check (preferred_language in ('en', 'te', 'hi')),
  status               text not null default 'pending_verification'
                         check (status in ('pending_verification', 'active', 'suspended', 'deactivated')),
  mfa_enrolled_at      timestamptz,
  -- Tokens issued before this instant are rejected ("sign out of all devices", deactivation).
  tokens_valid_after   timestamptz,
  last_seen_at         timestamptz,
  deactivated_at       timestamptz,
  deactivation_reason  text check (length(deactivation_reason) <= 500),
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  unique (auth_provider, auth_subject),
  check (status <> 'deactivated' or deactivated_at is not null),
  check (phone_verified_at is null or phone_e164 is not null)
);
create unique index users_email_lower_key on users (lower(email));
create index users_account_type_status_idx on users (account_type, status);
create trigger users_set_updated_at before update on users
  for each row execute function set_updated_at();

create function prevent_account_type_change() returns trigger
language plpgsql as $$
begin
  if new.account_type is distinct from old.account_type then
    raise exception 'users.account_type cannot change (user %): create a separate account instead', old.id
      using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger users_account_type_immutable before update of account_type on users
  for each row execute function prevent_account_type_change();
-- Accounts are deactivated (and anonymised by the privacy-request procedure), never deleted.
create trigger users_no_delete before delete on users
  for each row execute function forbid_delete();

-- PRD §7.7. deactivated is final.
create function enforce_user_status_transition() returns trigger
language plpgsql as $$
begin
  perform assert_transition('user', old.id, old.status, new.status, '{
    "pending_verification": ["active", "deactivated"],
    "active":               ["suspended", "deactivated"],
    "suspended":            ["active", "deactivated"]
  }');
  return new;
end;
$$;
create trigger users_status_transition before update of status on users
  for each row execute function enforce_user_status_transition();

-- ─── Holidays (needs users) ──────────────────────────────────────────────
create table clinic_holidays (
  id            uuid primary key default gen_random_uuid(),
  branch_id     uuid references clinic_branches (id) on delete cascade,  -- null = every branch
  holiday_date  date not null,
  name          text not null check (length(btrim(name)) between 2 and 120),
  created_by    uuid references users (id),
  created_at    timestamptz not null default now(),
  unique nulls not distinct (branch_id, holiday_date)
);

-- ─── Roles and permissions ───────────────────────────────────────────────
create table roles (
  id            uuid primary key default gen_random_uuid(),
  key           text not null unique check (key ~ '^[a-z][a-z_]{2,40}$'),
  name          text not null,
  description   text not null,
  account_type  text not null check (account_type in ('parent', 'therapist', 'admin')),
  -- Elevated clinical roles (supervisor, director) may only be granted by an active clinical
  -- director, never by an admin: an admin must not be able to manufacture clinical authority.
  grant_requires_clinical_director  boolean not null default false,
  is_system     boolean not null default true,
  created_at    timestamptz not null default now(),
  check (not grant_requires_clinical_director or account_type = 'therapist')
);

create table permissions (
  id                     uuid primary key default gen_random_uuid(),
  key                    text not null unique check (key ~ '^[a-z_]+\.[a-z_]+$'),
  description            text not null,
  -- Which account types may ever hold this permission. Clinical permissions list only 'therapist'.
  allowed_account_types  text[] not null
    check (cardinality(allowed_account_types) > 0
           and allowed_account_types <@ array['parent', 'therapist', 'admin']::text[]),
  created_at             timestamptz not null default now()
);

create table role_permissions (
  role_id        uuid not null references roles (id) on delete cascade,
  permission_id  uuid not null references permissions (id) on delete cascade,
  primary key (role_id, permission_id)
);

-- A role may only contain permissions allowed for its account type
-- (e.g. no clinical permission can ever be added to an admin role).
create function enforce_role_permission_account_type() returns trigger
language plpgsql as $$
declare
  v_role_type text;
  v_allowed   text[];
  v_perm_key  text;
  v_role_key  text;
begin
  select account_type, key into v_role_type, v_role_key from roles where id = new.role_id;
  select allowed_account_types, key into v_allowed, v_perm_key from permissions where id = new.permission_id;
  if not (v_role_type = any (v_allowed)) then
    raise exception 'permission % cannot be granted to % role % (allowed: %)',
      v_perm_key, v_role_type, v_role_key, v_allowed using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger role_permissions_account_type before insert or update on role_permissions
  for each row execute function enforce_role_permission_account_type();

create function prevent_role_account_type_change() returns trigger
language plpgsql as $$
begin
  if new.account_type is distinct from old.account_type then
    raise exception 'roles.account_type cannot change (role %)', old.key using errcode = 'CH002';
  end if;
  return new;
end;
$$;
create trigger roles_account_type_immutable before update of account_type on roles
  for each row execute function prevent_role_account_type_change();

-- Narrowing a permission's allowed account types must not invalidate existing grants.
create function check_permission_account_types() returns trigger
language plpgsql as $$
begin
  if exists (
    select 1
    from role_permissions rp
    join roles r on r.id = rp.role_id
    where rp.permission_id = new.id
      and not (r.account_type = any (new.allowed_account_types))
  ) then
    raise exception 'permission % is granted to a role whose account type is no longer allowed', new.key
      using errcode = 'CH003';
  end if;
  return new;
end;
$$;
create trigger permissions_account_types_consistent before update of allowed_account_types on permissions
  for each row execute function check_permission_account_types();

create table user_roles (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references users (id) on delete cascade,
  role_id     uuid not null references roles (id) on delete restrict,
  branch_id   uuid references clinic_branches (id) on delete cascade,  -- null = all branches
  granted_by  uuid references users (id),
  granted_at  timestamptz not null default now(),
  unique nulls not distinct (user_id, role_id, branch_id)
);
create index user_roles_user_idx on user_roles (user_id);

-- Rules for granting roles:
--   * users only receive roles of their own account type (a parent can never hold an admin role);
--   * nobody grants a role to themselves;
--   * ordinary roles are granted by an admin; elevated clinical roles only by an active clinical
--     director (is_active_clinical_director() is defined in 0003 once therapist tables exist);
--   * granted_by is null only for system actions (parent self-registration, one-time bootstrap).
create function enforce_user_role_rules() returns trigger
language plpgsql as $$
declare
  v_role_type          text;
  v_role_key           text;
  v_requires_director  boolean;
begin
  select account_type, key, grant_requires_clinical_director
    into v_role_type, v_role_key, v_requires_director
    from roles where id = new.role_id;
  perform assert_account_type(new.user_id, array[v_role_type], format('role %s', v_role_key));
  if new.granted_by is not null then
    if new.granted_by = new.user_id then
      raise exception 'role % cannot be granted to oneself', v_role_key using errcode = 'CH005';
    end if;
    if v_requires_director then
      if not is_active_clinical_director(new.granted_by) then
        raise exception 'role % can only be granted by an active clinical director', v_role_key
          using errcode = 'CH005';
      end if;
    else
      perform assert_account_type(new.granted_by, array['admin'], format('grant of role %s', v_role_key));
    end if;
  end if;
  return new;
end;
$$;
create trigger user_roles_rules before insert or update on user_roles
  for each row execute function enforce_user_role_rules();

-- ─── Settings ────────────────────────────────────────────────────────────
-- Clinic-configurable policy values (booking rules, timeouts, limits). branch_id null = default.
create table system_settings (
  id           uuid primary key default gen_random_uuid(),
  branch_id    uuid references clinic_branches (id) on delete cascade,
  key          text not null check (key ~ '^[a-z][a-z0-9_.]{2,80}$'),
  value        jsonb not null,
  description  text,
  updated_by   uuid references users (id),
  updated_at   timestamptz not null default now(),
  unique nulls not distinct (branch_id, key)
);
create trigger system_settings_set_updated_at before update on system_settings
  for each row execute function set_updated_at();
