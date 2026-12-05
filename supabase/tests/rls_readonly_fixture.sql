-- Applied to the anon-read scratch database so RLS is exercised over a real
-- network connection with the anon role (no pgTAP, no superuser visibility).
select set_config('request.jwt.claim.sub', '', false);

insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111')
on conflict (id) do nothing;
insert into public.users (id, phone) values
  ('11111111-1111-4111-8111-111111111111', '+251911111111')
on conflict (id) do nothing;

insert into public.listings (id, owner_id, vertical, tier, status, title, price_etb, sub_city, published_at, lease_years_remaining)
values ('aaaaaaaa-0000-4000-8000-000000000002', '11111111-1111-4111-8111-111111111111',
        'goods', 'B', 'active', 'የገበያ ምርት', 18000, 'Bole', now(), null)
on conflict (id) do nothing;
insert into public.listings (id, owner_id, vertical, tier, status, title, price_etb, sub_city, lease_years_remaining)
values ('aaaaaaaa-0000-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111',
        'rental', 'A', 'draft', 'ረቂቅ', 12000, 'Bole', 99)
on conflict (id) do nothing;
