-- 0009 · Access catalogue: roles, permissions and their mapping (docs/05-permissions.md)
--
-- The API checks permissions with @RequirePermissions('<key>'); keys here and in
-- backend/src/core/auth/permissions.ts must match (a test compares them).
-- Changing the catalogue later means a new migration, never an edit of this file.
--
-- Guarantees enforced by triggers from 0002:
--   * a permission is only ever granted to roles of the account types it allows, so no admin
--     role can contain a clinical permission;
--   * users only hold roles of their own account type;
--   * clinical_supervisor and clinical_director are granted only by an active clinical director.

insert into permissions (key, allowed_account_types, description) values
  -- Every account type
  ('profile.manage_own',          '{parent,therapist,admin}', 'View and edit own profile, language, notification preferences and security settings'),
  ('directory.view',              '{parent,therapist,admin}', 'View approved employee directory profiles'),
  ('messages.use',                '{parent,therapist,admin}', 'Take part in conversations the user belongs to'),
  ('notifications.view_own',      '{parent,therapist,admin}', 'View own notifications'),
  ('privacy.submit_own',          '{parent,therapist,admin}', 'Submit privacy requests about own data'),
  ('files.upload',                '{parent,therapist,admin}', 'Upload files for a permitted purpose (checked per purpose)'),
  -- Parents (each also needs a verified guardian link with the matching flag)
  ('children.register',           '{parent}', 'Register a child as a prospective patient'),
  ('children.view_own',           '{parent}', 'View linked children''s administrative details'),
  ('appointments.book_own',       '{parent}', 'Request appointments for linked children (needs can_book)'),
  ('appointments.view_own',       '{parent}', 'View linked children''s appointments'),
  ('appointments.cancel_own',     '{parent}', 'Cancel or ask to reschedule within the clinic''s policy'),
  ('tasks.view_own',              '{parent}', 'View home activities of linked children'),
  ('tasks.submit_own',            '{parent}', 'Submit activity completion, observations and questions'),
  ('reports.view_released_own',   '{parent}', 'View released progress reports (needs can_view_clinical_reports)'),
  ('billing.view_own',            '{parent}', 'View own invoices and receipts (needs can_manage_billing)'),
  -- Therapists (clinical; each also needs approved clinical access and an active assignment)
  ('patients.view_assigned',      '{therapist}', 'View records of assigned patients'),
  ('plans.manage',                '{therapist}', 'Create and edit therapy plans for assigned patients'),
  ('plans.approve',               '{therapist}', 'Approve therapy plans (own work only when not supervised)'),
  ('tasks.manage',                '{therapist}', 'Create, assign and cancel home activities'),
  ('tasks.review',                '{therapist}', 'Review activity submissions and give feedback'),
  ('notes.write',                 '{therapist}', 'Write and sign clinical notes'),
  ('notes.read_care_team',        '{therapist}', 'Read notes shared with the care team of assigned patients'),
  ('reports.manage',              '{therapist}', 'Draft progress reports'),
  ('reports.approve',             '{therapist}', 'Approve progress reports (own work only when not supervised)'),
  ('reports.release',             '{therapist}', 'Release approved reports to guardians and withdraw them'),
  ('availability.manage_own',     '{therapist}', 'Manage own weekly availability and request leave'),
  ('appointments.manage_assigned','{therapist}', 'Book and update appointments of assigned patients'),
  ('resources.create',            '{therapist}', 'Add resources to the library as drafts'),
  ('resources.approve',           '{therapist}', 'Approve resources for use in home activities'),
  ('supervision.review',          '{therapist}', 'Review and approve supervisees'' plans and reports'),
  ('clinical_access.approve',     '{therapist}', 'Approve or revoke therapists'' clinical access'),
  ('roles.grant_clinical',        '{therapist}', 'Grant or revoke the clinical supervisor and clinical director roles'),
  ('break_glass.use',             '{therapist}', 'Open time-limited, audited access to an unassigned patient'),
  ('escalations.handle_clinical', '{therapist}', 'Handle clinical and safeguarding escalations'),
  -- Staff
  ('escalations.raise',           '{therapist,admin}', 'Raise an escalation to the clinical director or clinic administration'),
  -- Administration (never clinical content)
  ('patients.view_admin',         '{admin}', 'View administrative details of all patients'),
  ('patients.manage',             '{admin}', 'Register, activate and update patients'' administrative details'),
  ('guardians.verify',            '{admin}', 'Verify, reject and revoke guardian links and set their permissions'),
  ('parents.manage',              '{admin}', 'Suspend, reactivate and deactivate parent accounts'),
  ('employees.manage',            '{admin}', 'Manage employee profiles, credentials, services and directory approval'),
  ('invitations.manage',          '{admin}', 'Invite staff and revoke invitations'),
  ('assignments.manage',          '{admin}', 'Allocate, transfer and end therapist assignments'),
  ('appointments.manage_all',     '{admin}', 'Manage all appointments, the waiting list and recurring series'),
  ('availability.manage_all',     '{admin}', 'Manage any therapist''s availability and approve leave'),
  ('services.manage',             '{admin}', 'Manage the service catalogue, durations, fees and booking flags'),
  ('settings.manage',             '{admin}', 'Manage branches, hours, holidays and policy settings'),
  ('announcements.manage',        '{admin}', 'Draft, publish and withdraw announcements'),
  ('analytics.view',              '{admin}', 'View aggregate operational analytics (small groups suppressed)'),
  ('tasks.view_aggregates',       '{admin}', 'View aggregate home-activity counts without clinical content'),
  ('billing.manage',              '{admin}', 'Create invoices and record payments and refunds'),
  ('billing.view_all',            '{admin}', 'View all invoices and payments'),
  ('roles.view',                  '{admin}', 'View roles and who holds them'),
  ('roles.manage',                '{admin}', 'Grant and revoke non-clinical roles (requires recent sign-in)'),
  ('audit.view',                  '{admin}', 'Search the audit log (this access is itself audited)'),
  ('privacy_requests.manage',     '{admin}', 'Handle privacy requests and legal holds'),
  ('consents.manage',             '{admin}', 'Manage consent documents and record paper consent'),
  ('users.manage_security',       '{admin}', 'Force sign-out and deactivate accounts'),
  ('escalations.handle_admin',    '{admin}', 'Handle administrative and technical escalations');

insert into roles (key, name, account_type, grant_requires_clinical_director, description) values
  ('parent',              'Parent or guardian',   'parent',    false, 'Every parent account. Access to a child needs a verified guardian link.'),
  ('therapist',           'Therapist',            'therapist', false, 'Clinical staff. Clinical access needs approval by the clinical director.'),
  ('clinical_supervisor', 'Clinical supervisor',  'therapist', true,  'Approves supervisees'' plans and reports and the resource library.'),
  ('clinical_director',   'Clinical director',    'therapist', true,  'Approves clinical access, grants clinical roles, handles clinical escalations, break-glass access.'),
  ('front_desk',          'Front desk',           'admin',     false, 'Registration, guardian verification and appointments.'),
  ('clinic_admin',        'Clinic administrator', 'admin',     false, 'Clinic operations: staff, services, allocation, settings, announcements, analytics.'),
  ('billing_officer',     'Billing officer',      'admin',     false, 'Invoices, payments and refunds.'),
  ('super_admin',         'Super administrator',  'admin',     false, 'Security administration: roles, audit log, privacy requests, consent documents.');

-- A key that matches nothing produces a null id and fails the insert (no silent omissions).
insert into role_permissions (role_id, permission_id)
with shared (permission_key) as (
  values ('profile.manage_own'), ('directory.view'), ('messages.use'),
         ('notifications.view_own'), ('privacy.submit_own'), ('files.upload')
),
base_roles (role_key) as (
  values ('parent'), ('therapist'), ('front_desk'), ('clinic_admin'), ('billing_officer'), ('super_admin')
),
mapping (role_key, permission_key) as (
  select role_key, permission_key from base_roles cross join shared
  union all
  select * from (values
    ('parent', 'children.register'), ('parent', 'children.view_own'), ('parent', 'appointments.book_own'),
    ('parent', 'appointments.view_own'), ('parent', 'appointments.cancel_own'), ('parent', 'tasks.view_own'),
    ('parent', 'tasks.submit_own'), ('parent', 'reports.view_released_own'), ('parent', 'billing.view_own'),

    ('therapist', 'patients.view_assigned'), ('therapist', 'plans.manage'), ('therapist', 'plans.approve'),
    ('therapist', 'tasks.manage'), ('therapist', 'tasks.review'), ('therapist', 'notes.write'),
    ('therapist', 'notes.read_care_team'), ('therapist', 'reports.manage'), ('therapist', 'reports.approve'),
    ('therapist', 'reports.release'), ('therapist', 'availability.manage_own'),
    ('therapist', 'appointments.manage_assigned'), ('therapist', 'resources.create'),
    ('therapist', 'escalations.raise'),

    ('clinical_supervisor', 'resources.approve'), ('clinical_supervisor', 'supervision.review'),

    ('clinical_director', 'resources.approve'), ('clinical_director', 'supervision.review'),
    ('clinical_director', 'clinical_access.approve'), ('clinical_director', 'roles.grant_clinical'),
    ('clinical_director', 'break_glass.use'), ('clinical_director', 'escalations.handle_clinical'),

    ('front_desk', 'patients.view_admin'), ('front_desk', 'patients.manage'), ('front_desk', 'guardians.verify'),
    ('front_desk', 'appointments.manage_all'), ('front_desk', 'escalations.raise'),

    ('clinic_admin', 'patients.view_admin'), ('clinic_admin', 'patients.manage'), ('clinic_admin', 'guardians.verify'),
    ('clinic_admin', 'parents.manage'), ('clinic_admin', 'employees.manage'), ('clinic_admin', 'invitations.manage'),
    ('clinic_admin', 'assignments.manage'), ('clinic_admin', 'appointments.manage_all'),
    ('clinic_admin', 'availability.manage_all'), ('clinic_admin', 'services.manage'),
    ('clinic_admin', 'settings.manage'), ('clinic_admin', 'announcements.manage'), ('clinic_admin', 'analytics.view'),
    ('clinic_admin', 'tasks.view_aggregates'), ('clinic_admin', 'billing.view_all'), ('clinic_admin', 'roles.view'),
    ('clinic_admin', 'escalations.raise'), ('clinic_admin', 'escalations.handle_admin'),

    ('billing_officer', 'patients.view_admin'), ('billing_officer', 'billing.manage'),
    ('billing_officer', 'billing.view_all'),

    ('super_admin', 'roles.view'), ('super_admin', 'roles.manage'), ('super_admin', 'audit.view'),
    ('super_admin', 'privacy_requests.manage'), ('super_admin', 'consents.manage'),
    ('super_admin', 'users.manage_security'), ('super_admin', 'settings.manage'),
    ('super_admin', 'invitations.manage'), ('super_admin', 'analytics.view'),
    ('super_admin', 'escalations.handle_admin')
  ) as explicit (role_key, permission_key)
)
select r.id, p.id
from mapping m
left join roles r on r.key = m.role_key
left join permissions p on p.key = m.permission_key;
