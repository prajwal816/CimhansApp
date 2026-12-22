-- SYNTHETIC DEMONSTRATION DATA — local, test and staging environments only (see 0001).
--
-- M02 consent gate: every account must accept the current terms of use and privacy notice
-- (migration 0010). The synthetic staff accounts accept the placeholder documents here so they
-- can be used in development. Sample Parent Two deliberately has not: it shows the consent
-- review screen and exercises the gate in tests.

do $$
begin
  if coalesce(current_setting('app.environment', true), '') not in ('local', 'test', 'staging') then
    raise exception 'synthetic demo data is refused in environment "%"',
      coalesce(current_setting('app.environment', true), 'unset');
  end if;
end;
$$;

insert into consent_records (user_id, consent_document_id, decision, method)
select u.id, d.id, 'granted', 'in_app'
from users u
cross join consent_documents d
where u.id in (
    '00000000-0001-4000-8000-000000000001',  -- Sample Super Admin
    '00000000-0001-4000-8000-000000000002',  -- Sample Front Desk
    '00000000-0001-4000-8000-000000000003',  -- Sample Clinic Admin
    '00000000-0001-4000-8000-000000000004',  -- Sample Clinical Director
    '00000000-0001-4000-8000-000000000005',  -- Sample Speech Therapist
    '00000000-0001-4000-8000-000000000006'   -- Sample Trainee Therapist
  )
  and d.id in (
    '00000000-000f-4000-8000-000000000001',  -- privacy notice (placeholder)
    '00000000-000f-4000-8000-000000000002'   -- terms of use (placeholder)
  );
