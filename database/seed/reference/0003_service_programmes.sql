-- Reference data applied in every environment, including production (see 0001).
--
-- M04: the training and research programmes from CIMHANS's published service structure, as
-- catalogue references next to the clinical services of 0001. They are organisational activities,
-- not services families book: not clinical, never bookable, no durations, fees or descriptions.
-- CONFIRM names and whether they belong in the app with CIMHANS (D5). The clinical items of that
-- structure are already covered by 0001 (some under combined names, e.g. "Play, Art and Music
-- Therapy"), so nothing is added twice. Idempotent: never overwrites what the clinic has changed.
insert into services (code, division, name, is_clinical, sort_order) values
  ('internships', 'training_internships', 'Internships', false, 210),
  ('fellowships', 'training_internships', 'Fellowships', false, 220),
  ('professional_training', 'training_internships', 'Professional Training', false, 230),
  ('school_workshops', 'training_internships', 'School Workshops', false, 240),
  ('corporate_wellness', 'training_internships', 'Corporate Wellness Programs', false, 250),
  ('community_awareness', 'research_csr', 'Community Awareness', false, 310),
  ('research_initiatives', 'research_csr', 'Research Initiatives', false, 320),
  ('institutional_collaborations', 'research_csr', 'Institutional Collaborations', false, 330)
on conflict (code) do nothing;
