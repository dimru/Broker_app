-- Seed: reference data only. No listings, no badges, no agents until Gate 3.
-- Admin sub-city names are public administrative geography, not invented data.
-- When sample listings are seeded in Gate 3 they will follow §6's rule: verifier_id = null,
-- source = 'sample', and they can never satisfy passed_requires_evidence — a seeded row
-- is structurally unable to render a green badge.

insert into public.sub_cities (name_am, name_en) values
  ('ቦሌ',      'Bole'),
  ('የካ',      'Yeka'),
  ('ቂርቆስ',   'Kirkos')
on conflict do nothing;
