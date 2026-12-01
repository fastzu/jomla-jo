-- ============================================================================
-- Jomla.jo (جُملة) — Production Security Hardening, Apple Account Deletion RPC,
-- Wholesaler Profile Columns, Storage RLS, and Real Database Seed Script
-- شغّل هذا الملف بالكامل مرة واحدة في Supabase SQL Editor
-- ============================================================================

create extension if not exists "uuid-ossp";
create extension if not exists "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. توسيع جدول البروفايلات لدعم صفحة بروفايل التاجر (بدون التأثير على البيانات)
-- ----------------------------------------------------------------------------
alter table public.profiles
  add column if not exists bio text,
  add column if not exists logo_url text,
  add column if not exists cover_url text,
  add column if not exists working_hours text default 'السبت - الخميس: 9:00 صباحاً - 6:00 مساءً';

-- ----------------------------------------------------------------------------
-- 2. دالة آمنة للتحقق من صلاحية الأدمن (تمنع التكرار اللانهائي في RLS)
-- ----------------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

-- ----------------------------------------------------------------------------
-- 3. حماية قصوى: منع أي مستخدم عادي من تعديل دوره أو توثيق حسابه بنفسه!
-- ----------------------------------------------------------------------------
create or replace function public.prevent_privilege_escalation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- السماح فقط لمدير المنصة أو SQL Editor (auth.uid() is null) بتغيير الدور أو التوثيق
  if auth.uid() is not null and not public.is_admin() then
    if new.role is distinct from old.role then
      raise exception 'Forbidden: cannot modify role';
    end if;
    if new.is_verified is distinct from old.is_verified then
      raise exception 'Forbidden: cannot self-verify account';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_prevent_privilege_escalation on public.profiles;
create trigger trg_prevent_privilege_escalation
  before update on public.profiles
  for each row
  execute function public.prevent_privilege_escalation();

-- ----------------------------------------------------------------------------
-- 3.5 إنشاء صف في public.profiles تلقائياً فور إنشاء أي مستخدم في auth.users
-- يعمل بكفاءة تامة حتى لو كان تأكيد البريد الإلكتروني (Email Confirmation) مفعّلاً!
-- ----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text;
  v_min_order numeric(10,3);
begin
  v_role := case
    when (new.raw_user_meta_data ->> 'role') = 'wholesaler' then 'wholesaler'
    else 'retailer'
  end;

  v_min_order := coalesce(
    nullif(new.raw_user_meta_data ->> 'min_order_amount', '')::numeric(10,3),
    0.000
  );

  insert into public.profiles (
    id,
    full_name,
    phone,
    role,
    business_name,
    city,
    address_details,
    bio,
    min_order_amount,
    is_verified
  ) values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data ->> 'full_name', ''), split_part(new.email, '@', 1)),
    coalesce(nullif(new.raw_user_meta_data ->> 'phone', ''), '0790000000'),
    v_role,
    coalesce(nullif(new.raw_user_meta_data ->> 'business_name', ''), 'محل تجاري'),
    coalesce(nullif(new.raw_user_meta_data ->> 'city', ''), 'عمّان'),
    nullif(new.raw_user_meta_data ->> 'address_details', ''),
    nullif(new.raw_user_meta_data ->> 'bio', ''),
    case when v_role = 'wholesaler' then v_min_order else 0.000 end,
    false
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();

-- تعبئة تلقائية لأي مستخدم مسجّل مسبقاً في auth.users بدون صف في public.profiles
insert into public.profiles (id, full_name, phone, role, business_name, city, is_verified)
select
  u.id,
  coalesce(nullif(u.raw_user_meta_data ->> 'full_name', ''), split_part(u.email, '@', 1)),
  coalesce(nullif(u.raw_user_meta_data ->> 'phone', ''), '0790000000'),
  case when (u.raw_user_meta_data ->> 'role') = 'wholesaler' then 'wholesaler' else 'retailer' end,
  coalesce(nullif(u.raw_user_meta_data ->> 'business_name', ''), 'حساب تجاري'),
  coalesce(nullif(u.raw_user_meta_data ->> 'city', ''), 'عمّان'),
  false
from auth.users u
where not exists (select 1 from public.profiles p where p.id = u.id)
on conflict (id) do nothing;

-- ----------------------------------------------------------------------------
-- 4. دالة حذف الحساب نهائياً — متطلب إلزامي لمتجر Apple App Store (Guideline 5.1.1(v))
-- ----------------------------------------------------------------------------
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Not authenticated';
  end if;

  -- حذف ملف المستخدم من auth.users (يحذف profiles المرتبط عبر ON DELETE CASCADE)
  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;

-- ----------------------------------------------------------------------------
-- 5. سياسات الحماية المحسّنة (Row Level Security) لجميع الجداول
-- ----------------------------------------------------------------------------

-- Profiles
drop policy if exists "Users view own profile" on public.profiles;
drop policy if exists "Users update own profile" on public.profiles;
drop policy if exists "Users insert own profile" on public.profiles;

create policy "Profiles select policy"
on public.profiles for select
using (
  auth.uid() = id
  or (role = 'wholesaler' and is_verified = true)
  or public.is_admin()
);

create policy "Profiles insert own unverified"
on public.profiles for insert
with check (
  auth.uid() = id
  and role in ('retailer', 'wholesaler')
  and is_verified = false
);

create policy "Profiles update policy"
on public.profiles for update
using (auth.uid() = id or public.is_admin())
with check (auth.uid() = id or public.is_admin());

-- Products
drop policy if exists "Wholesalers manage own products" on public.products;
create policy "Wholesalers manage own products"
on public.products for all
using (
  (auth.uid() = wholesaler_id and exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'wholesaler' and is_verified = true
  ))
  or public.is_admin()
)
with check (
  (auth.uid() = wholesaler_id and exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'wholesaler' and is_verified = true
  ))
  or public.is_admin()
);

-- Orders
drop policy if exists "Retailers view own orders" on public.orders;
drop policy if exists "Retailers create orders" on public.orders;
drop policy if exists "Admin update orders" on public.orders;

create policy "Orders select policy"
on public.orders for select
using (auth.uid() = retailer_id or public.is_admin());

create policy "Orders insert verified retailer"
on public.orders for insert
with check (
  auth.uid() = retailer_id
  and exists (
    select 1 from public.profiles
    where id = auth.uid() and is_verified = true
  )
);

create policy "Orders admin update"
on public.orders for update
using (public.is_admin());

-- Sub-Orders
drop policy if exists "View relevant sub_orders" on public.sub_orders;
drop policy if exists "Wholesalers update own sub_orders" on public.sub_orders;
drop policy if exists "Retailers create sub_orders" on public.sub_orders;

create policy "SubOrders select policy"
on public.sub_orders for select
using (
  auth.uid() = wholesaler_id
  or exists (select 1 from public.orders where id = parent_order_id and retailer_id = auth.uid())
  or public.is_admin()
);

create policy "SubOrders insert policy"
on public.sub_orders for insert
with check (
  exists (select 1 from public.orders where id = parent_order_id and retailer_id = auth.uid())
);

create policy "SubOrders update policy"
on public.sub_orders for update
using (auth.uid() = wholesaler_id or public.is_admin());

-- Order Items
drop policy if exists "View relevant order_items" on public.order_items;
drop policy if exists "Retailers create order_items" on public.order_items;

create policy "OrderItems select policy"
on public.order_items for select
using (
  exists (
    select 1 from public.sub_orders s
    where s.id = sub_order_id
      and (
        s.wholesaler_id = auth.uid()
        or exists (select 1 from public.orders o where o.id = s.parent_order_id and o.retailer_id = auth.uid())
        or public.is_admin()
      )
  )
);

create policy "OrderItems insert policy"
on public.order_items for insert
with check (
  exists (
    select 1 from public.sub_orders s
    join public.orders o on o.id = s.parent_order_id
    where s.id = sub_order_id and o.retailer_id = auth.uid()
  )
);

-- ----------------------------------------------------------------------------
-- 6. سياسات الحماية لمجلدات التخزين (Storage Buckets)
-- كل مستخدم يرفع في مجلد يبدأ بـ auth.uid() فقط؛ الرخص والإيصالات خاصة ولا تُقرأ إلا لصاحبها والأدمن!
-- ----------------------------------------------------------------------------
drop policy if exists "Products public read" on storage.objects;
drop policy if exists "Products wholesaler upload" on storage.objects;
drop policy if exists "Licenses owner or admin read" on storage.objects;
drop policy if exists "Licenses owner upload" on storage.objects;
drop policy if exists "Receipts owner or admin read" on storage.objects;
drop policy if exists "Receipts owner upload" on storage.objects;

create policy "Products public read"
on storage.objects for select
using (bucket_id = 'products');

create policy "Products wholesaler upload"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'products'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Licenses owner upload"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'licenses'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Licenses owner or admin read"
on storage.objects for select to authenticated
using (
  bucket_id = 'licenses'
  and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin())
);

create policy "Receipts owner upload"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'receipts'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Receipts owner or admin read"
on storage.objects for select to authenticated
using (
  bucket_id = 'receipts'
  and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin())
);

-- ----------------------------------------------------------------------------
-- 7. البيانات التأسيسية (Seed Data) للأقسام والتجار والمنتجات داخل قاعدة البيانات
-- كلمة المرور لجميع حسابات البداية أدناه: Jomla@2026 (غيّرها فوراً عند الإطلاق الفعلي!)
-- ----------------------------------------------------------------------------

-- 7.1 الأقسام الرسمية
insert into public.categories (id, name_ar, slug) values
  ('11111111-1111-1111-1111-111111111101', 'أدوات منزلية', 'homeware'),
  ('11111111-1111-1111-1111-111111111102', 'بياضات ومفروشات', 'linens'),
  ('11111111-1111-1111-1111-111111111103', 'تحف وهدايا', 'gifts'),
  ('11111111-1111-1111-1111-111111111104', 'بلاستيك', 'plastics'),
  ('11111111-1111-1111-1111-111111111105', 'مستلزمات مطبخ', 'kitchen'),
  ('11111111-1111-1111-1111-111111111106', 'منظفات', 'detergents')
on conflict (slug) do nothing;

-- 7.2 إنشاء حسابات البداية الحقيقية في auth.users + profiles
do $$
declare
  v_admin_id       uuid := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1';
  v_sahab_id       uuid := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1';
  v_nabulsi_id     uuid := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2';
  v_zarqa_id       uuid := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3';
  v_retailer_id    uuid := 'cccccccc-cccc-cccc-cccc-ccccccccccc1';
  v_pending_id     uuid := 'cccccccc-cccc-cccc-cccc-ccccccccccc2';
  v_pw_hash        text := crypt('Jomla@2026', gen_salt('bf'));
begin
  -- إدراج المستخدمين في auth.users (مع تفعيل البريد لتسهيل الدخول الفوري)
  insert into auth.users (
    id, instance_id, aud, role, email, encrypted_password,
    email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
    created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change
  ) values
    (v_admin_id,    '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'admin@jomla.jo',    v_pw_hash, now(), '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''),
    (v_sahab_id,    '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'sahab@jomla.jo',    v_pw_hash, now(), '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''),
    (v_nabulsi_id,  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'nabulsi@jomla.jo',  v_pw_hash, now(), '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''),
    (v_zarqa_id,    '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'zarqa@jomla.jo',    v_pw_hash, now(), '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''),
    (v_retailer_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'retailer@jomla.jo', v_pw_hash, now(), '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''),
    (v_pending_id,  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'pending@jomla.jo',  v_pw_hash, now(), '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', '')
  on conflict (id) do nothing;

  -- إدراج الهويات في auth.identities
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  select
    gen_random_uuid(),
    u.id,
    u.id::text,
    jsonb_build_object('sub', u.id::text, 'email', u.email),
    'email',
    now(),
    now(),
    now()
  from auth.users u
  where u.id in (v_admin_id, v_sahab_id, v_nabulsi_id, v_zarqa_id, v_retailer_id, v_pending_id)
    and not exists (select 1 from auth.identities i where i.user_id = u.id and i.provider = 'email');

  -- إدراج البروفايلات في public.profiles
  insert into public.profiles (id, full_name, phone, role, business_name, city, address_details, bio, min_order_amount, is_verified) values
    (v_admin_id, 'إدارة منصة جُملة', '0790001234', 'admin', 'Jomla.jo HQ — عمّان', 'عمّان', 'العبدلي بوليفارد — الطابق 6', 'الإدارة العليا لمنصة جُملة الأردن.', 0.000, true),
    (v_sahab_id, 'ماهر أبو حسان', '0796223344', 'wholesaler', 'مستودعات سحاب الكبرى للجملة', 'عمّان', 'مدينة سحاب الصناعية — بوابة 3 — هنقر 14', 'استيراد مباشر للأدوات المنزلية ومستلزمات المطبخ بأسعار الحاويات لجميع محافظات المملكة.', 100.000, true),
    (v_nabulsi_id, 'سامي النابلسي', '0788445566', 'wholesaler', 'شركة النابلسي للمفروشات والبياضات', 'عمّان', 'وسط البلد — سوق البخارية — مستودع رقم 8', 'أكبر تشكيلة بياضات فندقية ومناشف قطن تركي وتحف هدايا بالجملة منذ 1998.', 75.000, true),
    (v_zarqa_id, 'رائد الحديدي', '0799112233', 'wholesaler', 'مصنع ومستودع الأردن للبلاستيك والمنظفات', 'الزرقاء', 'المنطقة الحرة الزرقاء — شارع 12', 'إنتاج وتوريد مستلزمات البلاستيك والمنظفات المركزة للسوبرماركت والمحلات التجارية.', 60.000, true),
    (v_retailer_id, 'أحمد العجارمة', '0795123456', 'retailer', 'محلات العجارمة للأدوات المنزلية', 'عمّان', 'شارع المدينة المنورة — بجانب دوار الواحة', null, 0.000, true),
    (v_pending_id, 'خالد الطراونة', '0777987654', 'retailer', 'سوبرماركت الكرك الحديث', 'الكرك', 'الثنية — الشارع الرئيسي', null, 0.000, false)
  on conflict (id) do nothing;

  -- 7.3 إدراج منتجات الجملة الأولية مرتبطة ببروفايل كل تاجر
  insert into public.products (id, wholesaler_id, category_id, title, description, images, unit_type, units_per_pack, price_per_unit, moq, stock_quantity, is_new_arrival) values
    ('22222222-2222-2222-2222-222222222201', v_sahab_id, '11111111-1111-1111-1111-111111111105',
      'طقم حافظات طعام زجاجية محكمة الإغلاق (5 قطع)',
      'زجاج بوروسيليكات مقاوم للحرارة والبرودة مع أغطية سيليكون مانعة للتسرب.',
      array['https://images.unsplash.com/photo-1584568694244-14fbdf83bd30?w=800'],
      'كرتونة 24 حبة', 24, 20.400, 2, 140, true),
    ('22222222-2222-2222-2222-222222222202', v_sahab_id, '11111111-1111-1111-1111-111111111101',
      'دلة قهوة عربية ستانلس ستيل حرارية 1 لتر — خط ذهبي',
      'حافظة حرارة حتى 12 ساعة، تصميم فاخر مناسب للمجالس والهدايا.',
      array['https://images.unsplash.com/photo-1514432324607-a09d9b4aefdd?w=800'],
      'درزن 12 حبة', 12, 38.400, 1, 85, true),
    ('22222222-2222-2222-2222-222222222203', v_sahab_id, '11111111-1111-1111-1111-111111111105',
      'طقم سكاكين وملاعق مطبخ ستانلس 304 (24 قطعة)',
      'ستانلس ستيل مقاوم للصدأ بعلبة عرض أنيقة جاهزة للرفوف.',
      array['https://images.unsplash.com/photo-1590794056226-79ef3a8147e1?w=800'],
      'كرتونة 12 حبة', 12, 45.000, 1, 62, false),
    ('22222222-2222-2222-2222-222222222204', v_nabulsi_id, '11111111-1111-1111-1111-111111111102',
      'طقم لحاف فندقي قطن 100% مقاس كينغ (6 قطع)',
      'خامة فندقية ناعمة مع حشوة مايكروفايبر عالية الكثافة وألوان ثابتة.',
      array['https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af?w=800'],
      'نصف درزن 6 حبات', 6, 84.000, 1, 40, true),
    ('22222222-2222-2222-2222-222222222205', v_nabulsi_id, '11111111-1111-1111-1111-111111111102',
      'مناشف قطن تركي ثقيل 500 غرام — ألوان مشكلة',
      'امتصاص عالٍ جداً وملمس ناعم، مخصصة لمحلات البياضات والفنادق.',
      array['https://images.unsplash.com/photo-1583845112203-29329902332e?w=800'],
      'درزن 12 حبة', 12, 26.400, 2, 110, true),
    ('22222222-2222-2222-2222-222222222206', v_nabulsi_id, '11111111-1111-1111-1111-111111111103',
      'مبخرة سيراميك فاخرة نقش شرقي مع صينية',
      'وصول حاوية جديدة — تغليف هدايا ممتاز وسرعة دوران عالية.',
      array['https://images.unsplash.com/photo-1602143407151-7111542de6e8?w=800'],
      'كرتونة 24 حبة', 24, 31.200, 1, 75, true),
    ('22222222-2222-2222-2222-222222222207', v_zarqa_id, '11111111-1111-1111-1111-111111111104',
      'سلة غسيل بلاستيك رتان متين سعة 55 لتر',
      'بلاستيك بولي بروبلين نقي درجة أولى مقاوم للكسر.',
      array['https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=800'],
      'درزن 12 حبة', 12, 22.800, 2, 180, false),
    ('22222222-2222-2222-2222-222222222208', v_zarqa_id, '11111111-1111-1111-1111-111111111106',
      'سائل جلي مركز بالليمون عبوة 1 لتر — جودة ممتازة',
      'تركيبة عالية الرغوة وفعالة على الدهون، مناسب للسوبرماركت ومحلات المنظفات.',
      array['https://images.unsplash.com/photo-1585421514738-01798e348b17?w=800'],
      'كرتونة 24 حبة', 24, 14.400, 3, 320, true)
  on conflict (id) do nothing;
end $$;
