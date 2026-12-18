-- Reference data applied in every environment, including production.
--
-- Values marked CONFIRM come from public listings and must be confirmed by CIMHANS before launch
-- (docs/00-plan-review.md, decisions D4, D5, D15). Durations and fees are deliberately absent and
-- no service is bookable until CIMHANS configures it in the admin portal (D5).
-- Every statement is idempotent: re-running never overwrites values the clinic has changed.

-- Branch — CONFIRM address (listings show PIN 500085, company filings 500072) and contact details (D15).
insert into clinic_branches (code, name, city, state, postal_code, country_code, timezone)
values ('nizampet', 'CIMHANS Nizampet', 'Hyderabad', 'Telangana', '500085', 'IN', 'Asia/Kolkata')
on conflict (code) do nothing;

-- Opening hours — CONFIRM (D15). Monday–Friday 09:00–18:00, Saturday 09:00–16:00, Sunday closed.
insert into branch_hours (branch_id, weekday, opens_at, closes_at)
select b.id, h.weekday, h.opens_at, h.closes_at
from clinic_branches b
cross join (values
  (1, time '09:00', time '18:00'), (2, time '09:00', time '18:00'), (3, time '09:00', time '18:00'),
  (4, time '09:00', time '18:00'), (5, time '09:00', time '18:00'), (6, time '09:00', time '16:00')
) as h (weekday, opens_at, closes_at)
where b.code = 'nizampet'
on conflict (branch_id, weekday) do nothing;

-- Service catalogue — names and descriptions from CIMHANS's published service list. CONFIRM
-- wording, modes, durations, fees and which services parents may book (D5).
insert into services (code, division, name, description, sort_order) values
  ('early_intervention', 'child_development_centre', 'Early Intervention (ages 0–6)',
   'Support for speech and communication, attention, learning, motor skills and social-emotional milestones through structured play, therapist-guided stimulation and parent coaching.', 10),
  ('speech_language_therapy', 'child_development_centre', 'Speech and Language Therapy',
   'Delayed speech, articulation, fluency, comprehension and expression, autism-related communication, feeding and oral-motor coordination.', 20),
  ('behaviour_therapy', 'child_development_centre', 'Behaviour Therapy and Emotional Regulation',
   'Tantrums, meltdowns, sleep and screen-use difficulties, impulsivity, school refusal, anxiety and parent-child stress.', 30),
  ('occupational_therapy', 'child_development_centre', 'Occupational Therapy and Sensory Integration',
   'Daily living skills, hand function, sensory sensitivities, balance, coordination and posture.', 40),
  ('remedial_education', 'child_development_centre', 'Remedial Education and Learning Support',
   'Reading, writing and mathematics difficulties and attention-related academic challenges.', 50),
  ('play_art_music_therapy', 'child_development_centre', 'Play, Art and Music Therapy',
   'Play, sand tray, art and music-and-movement sessions.', 60),
  ('brain_gym_social_skills', 'child_development_centre', 'Brain Gym and Social Skills Groups',
   'Attention, coordination, turn-taking, emotion recognition, self-regulation and group play.', 70),
  ('parent_child_interaction_therapy', 'child_development_centre', 'Parent-Child Interaction Therapy',
   'Real-time coaching of parents during play to strengthen the relationship and manage behaviour.', 80),
  ('body_safety_education', 'child_development_centre', 'Body Safety and Personal Boundaries Education',
   'Age-appropriate body safety, boundaries and help-seeking, with parallel sessions for parents.', 90),
  ('individual_counselling', 'psychology_memory_clinic', 'Individual Therapy and Counselling',
   'Therapy for teenagers and adults for emotional, anxiety-related, trauma-related and life-transition concerns.', 110),
  ('couples_therapy', 'psychology_memory_clinic', 'Couples and Marital Therapy',
   'Pre-marital counselling, communication, conflict and relationship support.', 120),
  ('family_counselling', 'psychology_memory_clinic', 'Family Counselling and Parenting Support',
   'Family relationships, parenting, sibling and caregiving concerns.', 130),
  ('addiction_recovery', 'psychology_memory_clinic', 'Addiction Recovery Therapy',
   'Support for substance, screen, gaming and other dependencies, with relapse prevention and family involvement.', 140),
  ('memory_clinic', 'psychology_memory_clinic', 'Memory Clinic and Geriatric Psychology',
   'Memory and cognitive assessment, memory stimulation, cognitive rehabilitation and family counselling for dementia care.', 150),
  ('trauma_therapy', 'psychology_memory_clinic', 'Trauma Therapy',
   'Scheduled therapy after abuse, accidents, loss or neglect. Not an emergency service.', 160),
  ('psychological_assessment', 'psychology_memory_clinic', 'Psychological Assessment',
   'Screening, personality, cognitive, intelligence and memory assessment and diagnostic clarification for referrals.', 170)
on conflict (code) do nothing;

-- Policy settings (branch_id null = clinic-wide default). Booking values are the defaults of
-- decision D4 — CONFIRM with CIMHANS.
insert into system_settings (branch_id, key, value, description) values
  (null, 'booking.hold_hours', '24', 'Hours a pending request holds its slot before it expires (D4)'),
  (null, 'booking.min_lead_hours', '2', 'Minimum hours between booking and appointment start (D4)'),
  (null, 'booking.max_days_ahead', '60', 'How many days ahead parents may book (D4)'),
  (null, 'booking.parent_cancel_cutoff_hours', '24', 'Parents may cancel up to this many hours before the start (D4)'),
  (null, 'booking.confirmation_required', 'true', 'Parent requests stay pending until the front desk confirms (D4)'),
  (null, 'reminders.appointment_offsets_minutes', '[1440, 120]', 'Appointment reminders, minutes before the start'),
  (null, 'tasks.default_due_time', '"20:00"', 'Clinic-local time at which a home-activity occurrence is due'),
  (null, 'tasks.overdue_reminder', 'true', 'Send one gentle reminder when an occurrence becomes overdue'),
  (null, 'files.max_bytes', '{"task_submission": 10485760, "message": 10485760, "resource": 52428800, "progress_report": 20971520, "profile_photo": 5242880}',
   'Upload size limits by purpose (bytes)'),
  (null, 'invitations.expiry_hours', '72', 'Staff invitation validity (hours, at most 168)'),
  (null, 'break_glass.max_minutes', '60', 'Length of a break-glass session (minutes, at most 240)'),
  (null, 'privacy.request_response_days', '30', 'Internal response target for privacy requests. Not a legal deadline — CONFIRM with legal advice (D10)'),
  (null, 'analytics.min_group_size', '5', 'Analytics breakdowns with fewer people than this are suppressed'),
  (null, 'support.urgent_help', '[{"label": "National emergency number", "phone": "112"}, {"label": "Tele-MANAS national mental health helpline", "phone": "14416"}]',
   'Urgent-help numbers shown on the support screen and every messaging screen — CONFIRM before launch'),
  (null, 'messaging.notice', '"Messages are answered during clinic hours. This app is not monitored for emergencies."',
   'Notice shown in every conversation (D12)')
on conflict (branch_id, key) do nothing;
