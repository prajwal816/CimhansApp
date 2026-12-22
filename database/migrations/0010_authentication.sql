-- 0010 · Authentication (M02): which consent documents an account must accept (AUTH-01, AUTH-14)
--
-- Every account must accept the current published version of each required document before
-- using the app; the API's consent gate and GET /me use these functions. Which kinds are
-- required is the clinic's decision (D9); until then the terms of use and the privacy notice
-- (PRD AUTH-01). Treatment and other consents are given per child (M04) and are not listed here.

-- The current required documents for a language: the published version in that language,
-- else the English one. Kinds with no published document require nothing yet.
create function current_required_consent_documents(p_language text)
returns setof consent_documents
language sql stable as $$
  select d.*
  from (values ('terms_of_use'), ('privacy_notice')) as k (kind)
  cross join lateral (
    select cd.*
    from consent_documents cd
    where cd.kind = k.kind
      and cd.status = 'published'
      and cd.language in (p_language, 'en')
    order by (cd.language = p_language) desc
    limit 1
  ) d
$$;

-- Required documents the user has not accepted in their current version, or whose consent the
-- user withdrew afterwards (a withdrawal at the same instant counts as later).
create function pending_consent_documents(p_user_id uuid)
returns setof consent_documents
language sql stable as $$
  select d.*
  from users u
  cross join lateral current_required_consent_documents(u.preferred_language) d
  where u.id = p_user_id
    and not exists (
      select 1
      from consent_records g
      where g.user_id = u.id
        and g.patient_id is null
        and g.consent_document_id = d.id
        and g.decision = 'granted'
        and not exists (
          select 1
          from consent_records w
          join consent_documents wd on wd.id = w.consent_document_id
          where w.user_id = u.id
            and w.patient_id is null
            and wd.kind = d.kind
            and w.decision = 'withdrawn'
            and w.created_at >= g.created_at
        )
    )
$$;
