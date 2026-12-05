-- Applied to the anon-read scratch database so RLS can be exercised over a real
-- network connection with the anon role (no pgTAP, no superuser visibility).
select set_config('request.jwt.claim.sub', '', false);

insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222')
on conflict (id) do nothing;

insert into public.users (id, phone_e164) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111'),
  ('22222222-2222-4222-8222-222222222222', '+251922222222')
on conflict (id) do nothing;

insert into public.sub_cities (name_am, name_en) values ('ቦሌ', 'Bole') on conflict do nothing;

insert into public.listings (id, owner_id, tier, vertical, status, title_am, lease_years_remaining, published_at)
values
  ('aaaaaaaa-0000-4000-8000-000000000002', '11111111-1111-4111-8111-111111111111',
   'B', 'general_goods', 'active', 'የገበያ ምርት', null, now())
on conflict (id) do nothing;

insert into public.listings (id, owner_id, tier, vertical, status, title_am, lease_years_remaining)
values
  ('aaaaaaaa-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111',
   'A', 'rental', 'draft', 'ረቂቅ', 99)
on conflict (id) do nothing;
