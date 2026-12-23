-- Reference data applied in every environment, including production (see 0001).
--
-- M03: clinic contact details, the support screen's confirmation state and the idle lock for
-- staff web sessions.
--
-- The contact details below were supplied for development and are NOT YET CONFIRMED by CIMHANS
-- (decision D15). While clinic.details_confirmed is false the app marks them as unconfirmed.
-- Two official sources give different PIN codes for the clinic (company filings 500072, public
-- listings 500085), so the PIN code stays empty until CIMHANS confirms it: 0001 set 500085, which
-- is cleared here if nobody has changed it since.
-- Every statement is idempotent and never overwrites a value the clinic has set.

-- Branch contact details — CONFIRM (D15). Only fields that are still empty are filled.
update clinic_branches
   set address_line1 = coalesce(address_line1, 'Plot No. 20, AS Raju Nagar, High Tension Line Road'),
       address_line2 = coalesce(address_line2, 'Nizampet Main Road, Prashant Nagar Colony, Kukatpally'),
       phone_e164 = coalesce(phone_e164, '+919515690010'),
       email = coalesce(email, 'cognizance.guru@gmail.com')
 where code = 'nizampet';

update clinic_branches set postal_code = null
 where code = 'nizampet' and postal_code = '500085';

insert into system_settings (branch_id, key, value, description) values
  (null, 'clinic.name', '"CIMHANS – Child Development Center and Psychology Clinic"',
   'Clinic name shown in the app — CONFIRM (D15)'),
  (null, 'clinic.website', '"https://cimhans.com/"', 'Clinic website — CONFIRM (D15)'),
  (null, 'clinic.consultation_modes', '["in_person", "online"]',
   'How the clinic offers consultations; each service has its own modes — CONFIRM (D15)'),
  (null, 'clinic.languages', '["en", "te", "hi"]', 'Languages the clinic works in — CONFIRM (D15)'),
  (null, 'clinic.details_confirmed', 'false',
   'Set to true once CIMHANS has confirmed the clinic name, address with PIN code, phone, email, website and opening hours (D15)'),
  (null, 'support.details_confirmed', 'false',
   'Set to true once CIMHANS has confirmed the urgent-help numbers and the messaging notice (D12)'),
  (null, 'security.staff_idle_lock_minutes', '30',
   'Staff web sessions end after this many minutes without activity (AUTH-11; 5 to 240). 30 is the requirement''s default, not a value approved by CIMHANS — CONFIRM')
on conflict (branch_id, key) do nothing;
