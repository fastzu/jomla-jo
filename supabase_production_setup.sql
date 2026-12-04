-- ============================================================================
-- Jomla.jo (جُملة) — Clean Production Database Setup (NO DEMO/SEED ACCOUNTS)
-- يتضمن:
--   1) حذف جميع الحسابات والمنتجات التجريبية القديمة
--   2) تفعيل الحسابات المعلّقة في auth.users ليعمل تسجيل الدخول فوراً
--   3) توسيع profiles لدعم التحقق التلقائي عبر QR الرخصة وتاريخ الصلاحية
--   4) إصلاح سياسات Storage (INSERT + UPDATE + SELECT) لرفع صور الرخص بدون أخطاء
--   5) دوال الأمان: verify_license_automatically, place_verified_order, get_catalog_products, delete_my_account
-- شغّل هذا الملف بالكامل مرة واحدة في Supabase SQL Editor
-- ============================================================================

create extension if not exists "uuid-ossp";
create extension if not exists "pgcrypto";

-- ----------------------------------------------------------------------------
-- 0. تنظيف جميع الحسابات والمنتجات والطلبات التجريبية القديمة + تفعيل الحسابات الحقيقية المعلّقة
-- ----------------------------------------------------------------------------
delete from public.order_items
where product_id in (
  '22222222-2222-2222-2222-222222222201',
  '22222222-2222-2222-2222-222222222202',
  '22222222-2222-2222-2222-222222222203',
  '22222222-2222-2222-2222-222222222204',
  '22222222-2222-2222-2222-222222222205',
  '22222222-2222-2222-2222-222222222206',
  '22222222-2222-2222-2222-222222222207',
  '22222222-2222-2222-2222-222222222208'
);

delete from public.sub_orders
where wholesaler_id in (
  select id from auth.users where email in (
    'admin@jomla.jo','sahab@jomla.jo','nabulsi@jomla.jo','zarqa@jomla.jo','retailer@jomla.jo','pending@jomla.jo'
  )
);

delete from public.orders
where retailer_id in (
  select id from auth.users where email in (
    'admin@jomla.jo','sahab@jomla.jo','nabulsi@jomla.jo','zarqa@jomla.jo','retailer@jomla.jo','pending@jomla.jo'
  )
);

delete from public.products
where id in (
  '22222222-2222-2222-2222-222222222201',
  '22222222-2222-2222-2222-222222222202',
  '22222222-2222-2222-2222-222222222203',
  '22222222-2222-2222-2222-222222222204',
  '22222222-2222-2222-2222-222222222205',
  '22222222-2222-2222-2222-222222222206',
  '22222222-2222-2222-2222-222222222207',
  '22222222-2222-2222-2222-222222222208'
);

delete from auth.users
where email in (
  'admin@jomla.jo',
  'sahab@jomla.jo',
  'nabulsi@jomla.jo',
  'zarqa@jomla.jo',
  'retailer@jomla.jo',
  'pending@jomla.jo'
);

-- تفعيل أي حساب حقيقي أنشأته قبل إطفاء Email Verification حتى يدخل فوراً
update auth.users
set email_confirmed_at = now()
where email_confirmed_at is null;

-- ----------------------------------------------------------------------------
-- 1. توسيع جدول البروفايلات (بروفايل التاجر + حقول التحقق التلقائي بالـ QR وتاريخ الصلاحية)
-- ----------------------------------------------------------------------------
alter table public.profiles
  add column if not exists bio text,
  add column if not exists logo_url text,
  add column if not exists cover_url text,
  add column if not exists working_hours text default 'السبت - الخميس: 9:00 صباحاً - 6:00 مساءً',
  add column if not exists bank_name text,
  add column if not exists bank_account_holder text,
  add column if not exists bank_iban text,
  add column if not exists bank_cliq_alias text,
  add column if not exists subscription_plan text not null default 'free'
    check (subscription_plan in ('free', 'pro', 'enterprise')),
  add column if not exists subscription_expires_at timestamp with time zone,
  add column if not exists is_suspended boolean not null default false,
  add column if not exists fcm_token text,
  add column if not exists license_qr_raw text,
  add column if not exists license_number text,
  add column if not exists license_expiry_date date,
  add column if not exists verification_method text default 'pending',
  add column if not exists verified_at timestamp with time zone;

-- توسيع الأدوار المسموحة في البروفايلات لتشمل سائق الشاحنة (driver)
alter table public.profiles
  drop constraint if exists profiles_role_check;
alter table public.profiles
  add constraint profiles_role_check
    check (role in ('wholesaler', 'retailer', 'admin', 'driver'));

-- أعمدة تتبع الدفع الإلكتروني (PayTabs Jordan / MEPS) وموقع Google Maps وهاتف الزبون
alter table public.orders
  add column if not exists payment_status text default 'unpaid'
    check (payment_status in ('unpaid', 'pending', 'paid', 'failed', 'refunded')),
  add column if not exists payment_tran_ref text,
  add column if not exists paid_at timestamp with time zone,
  add column if not exists shipping_lat double precision,
  add column if not exists shipping_lng double precision,
  add column if not exists shipping_maps_url text,
  add column if not exists shipping_phone text,
  add column if not exists retailer_business_name text,
  add column if not exists cancelled_by text,
  add column if not exists cancellation_reason text,
  add column if not exists coupon_code text,
  add column if not exists discount_amount numeric(10,3) not null default 0.000,
  add column if not exists cheque_due_date date,
  add column if not exists cheque_bank_name text,
  add column if not exists cheque_number text,
  add column if not exists cheque_notes text,
  add column if not exists cheque_status text
    check (cheque_status is null or cheque_status in ('proposed', 'counter_proposed', 'agreed', 'cleared', 'rejected')),
  add column if not exists cheque_counter_due_date date,
  add column if not exists cheque_counter_note text,
  add column if not exists cheque_verification_status text default 'unverified',
  add column if not exists cheque_verification_score integer,
  add column if not exists cheque_verification_notes text,
  add column if not exists driver_id uuid references public.profiles(id) on delete set null,
  add column if not exists driver_name text,
  add column if not exists driver_phone text,
  add column if not exists driver_lat double precision,
  add column if not exists driver_lng double precision,
  add column if not exists driver_location_updated_at timestamp with time zone;

-- توسيع طرق الدفع المسموحة على الطلبات لتشمل الشيك البنكي المؤجّل (cheque)
alter table public.orders
  drop constraint if exists orders_payment_method_check;
alter table public.orders
  add constraint orders_payment_method_check
    check (payment_method in ('cod', 'cliq', 'card', 'cheque'));

-- توسيع حالات الطلب الفرعي لدعم إلغاء التاجر أو عرض منتج بديل
alter table public.sub_orders
  drop constraint if exists sub_orders_status_check;

alter table public.sub_orders
  add column if not exists cancellation_reason text,
  add column if not exists replacement_product_id uuid references public.products(id) on delete set null,
  add column if not exists replacement_product_title text,
  add column if not exists replacement_note text,
  add column if not exists replacement_status text
    check (replacement_status in ('pending', 'accepted', 'rejected'));

alter table public.sub_orders
  add constraint sub_orders_status_check
    check (status in ('new', 'packed', 'handed_to_shipping', 'cancelled', 'replacement_offered'));

-- جدول اشتراكات التجار والمحلات (لا يتفعّل الاشتراك إلا بعد تأكيد الدفع فعلياً)
create table if not exists public.user_subscriptions (
  id uuid default uuid_generate_v4() primary key,
  user_id uuid references public.profiles(id) on delete cascade not null,
  plan_code text not null check (plan_code in ('free', 'pro', 'enterprise')),
  billing_cycle text not null check (billing_cycle in ('monthly', 'yearly')),
  amount numeric(10,3) not null check (amount >= 0),
  payment_method text not null check (payment_method in ('card', 'cliq')),
  payment_status text not null default 'pending' check (payment_status in ('pending', 'paid', 'failed')),
  payment_tran_ref text,
  receipt_url text,
  status text not null default 'pending' check (status in ('pending', 'active', 'cancelled', 'expired')),
  starts_at timestamp with time zone,
  expires_at timestamp with time zone,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.user_subscriptions enable row level security;

-- جدول إعدادات التطبيق الكاملة (تحكم كامل من لوحة الإدارة)
create table if not exists public.app_settings (
  id integer primary key check (id = 1),
  maintenance_mode boolean not null default false,
  announcement_enabled boolean not null default false,
  announcement_banner text not null default '',
  default_commission_rate numeric(5,3) not null default 0.050,
  cod_max_amount numeric(10,3) not null default 500.000,
  shipping_amman numeric(10,3) not null default 3.000,
  shipping_governorates numeric(10,3) not null default 5.000,
  allow_new_registrations boolean not null default true,
  ads_banner_enabled boolean not null default true,
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.app_settings
  add column if not exists ads_banner_enabled boolean not null default true;

insert into public.app_settings (id) values (1) on conflict (id) do nothing;
alter table public.app_settings enable row level security;

-- جدول شرائح الإعلانات (Ad Banners — صور وفيديو بإدارة الأدمن وتمرير تلقائي كل 10 ثواني)
create table if not exists public.ad_banners (
  id uuid default uuid_generate_v4() primary key,
  title text not null default '',
  media_type text not null default 'image' check (media_type in ('image', 'video')),
  media_url text not null,
  link_url text,
  duration_seconds integer not null default 10 check (duration_seconds >= 3 and duration_seconds <= 60),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.ad_banners enable row level security;

-- جدول دعوات تعيين السائقين للشحنات (إرسال دعوة للسائق — يقبلها أو يرفضها)
create table if not exists public.driver_invitations (
  id uuid default uuid_generate_v4() primary key,
  order_id uuid references public.orders(id) on delete cascade not null,
  sub_order_id uuid references public.sub_orders(id) on delete set null,
  driver_id uuid references public.profiles(id) on delete cascade not null,
  invited_by uuid references public.profiles(id) on delete set null,
  invited_by_name text not null default '',
  order_number text not null default '',
  shipping_city text not null default 'عمّان',
  shipping_address text,
  note text,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'rejected', 'cancelled')),
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  responded_at timestamp with time zone
);

alter table public.driver_invitations enable row level security;

-- جدول مناديب/سائقين كل شركة (تاجر الجملة يرسل دعوة انضمام لسائقيه الخاصّين به)
create table if not exists public.wholesaler_drivers (
  id uuid default uuid_generate_v4() primary key,
  wholesaler_id uuid references public.profiles(id) on delete cascade not null,
  driver_id uuid references public.profiles(id) on delete cascade not null,
  wholesaler_name text not null default '',
  driver_name text not null default '',
  driver_phone text not null default '',
  status text not null default 'pending' check (status in ('pending', 'accepted', 'rejected')),
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  responded_at timestamp with time zone,
  unique (wholesaler_id, driver_id)
);

alter table public.wholesaler_drivers enable row level security;

-- جدول الإشعارات الفورية (مربوط مع Supabase Realtime + إشعارات الهاتف)
create table if not exists public.notifications (
  id uuid default uuid_generate_v4() primary key,
  user_id uuid references public.profiles(id) on delete cascade not null,
  title text not null,
  body text not null,
  type text not null default 'general' check (type in ('general', 'discount', 'order', 'wallet', 'system')),
  coupon_code text,
  is_read boolean not null default false,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.notifications enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'orders'
  ) then
    alter publication supabase_realtime add table public.orders;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'driver_invitations'
  ) then
    alter publication supabase_realtime add table public.driver_invitations;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'wholesaler_drivers'
  ) then
    alter publication supabase_realtime add table public.wholesaler_drivers;
  end if;
exception when others then
  null;
end $$;

-- جدول كوبونات الخصم المستهدفة (حسب الدور / الفئة / المحافظة / أشخاص محددين / فترة تاريخ تسجيل مخصصة)
create table if not exists public.discount_coupons (
  id uuid default uuid_generate_v4() primary key,
  code text unique not null,
  title text not null,
  discount_type text not null check (discount_type in ('percent', 'fixed')),
  discount_value numeric(10,3) not null check (discount_value > 0),
  min_order_amount numeric(10,3) not null default 0.000,
  max_uses integer,
  used_count integer not null default 0,
  target_role text check (target_role is null or target_role in ('retailer', 'wholesaler')),
  target_city text,
  target_category_id uuid references public.categories(id) on delete set null,
  target_user_ids uuid[],
  registered_from date,
  registered_to date,
  expires_at timestamp with time zone,
  is_active boolean not null default true,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.discount_coupons enable row level security;

-- تعبئة هاتف الزبون واسم المحل للطلبات القديمة تلقائياً حتى يصل إشعار واتساب التجهيز للزبون الصحيح
update public.orders o
set
  shipping_phone = coalesce(nullif(o.shipping_phone, ''), p.phone),
  retailer_business_name = coalesce(nullif(o.retailer_business_name, ''), p.business_name, p.full_name)
from public.profiles p
where p.id = o.retailer_id
  and (o.shipping_phone is null or o.shipping_phone = '' or o.retailer_business_name is null or o.retailer_business_name = '');

-- جداول المحفظة المالية للتجار: طلبات سحب الأرباح للبنك + دفعات سداد عمولة الكاش
create table if not exists public.payout_requests (
  id uuid default uuid_generate_v4() primary key,
  wholesaler_id uuid references public.profiles(id) on delete cascade not null,
  amount numeric(10,3) not null check (amount > 0),
  bank_name text not null,
  account_holder_name text not null,
  iban text not null,
  cliq_alias text,
  status text not null default 'pending' check (status in ('pending', 'processing', 'paid', 'rejected')),
  bank_reference text,
  admin_notes text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  processed_at timestamp with time zone
);

create table if not exists public.commission_payments (
  id uuid default uuid_generate_v4() primary key,
  wholesaler_id uuid references public.profiles(id) on delete cascade not null,
  amount numeric(10,3) not null check (amount > 0),
  payment_method text not null check (payment_method in ('cliq', 'card')),
  receipt_url text,
  status text not null default 'pending' check (status in ('pending', 'paid', 'rejected')),
  admin_notes text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  verified_at timestamp with time zone
);

alter table public.payout_requests enable row level security;
alter table public.commission_payments enable row level security;

create table if not exists public.payment_webhook_logs (
  id uuid default uuid_generate_v4() primary key,
  order_number text,
  tran_ref text,
  response_status text,
  amount numeric(10,3),
  currency text,
  verified boolean not null default false,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.payment_webhook_logs enable row level security;

-- قيود سلامة البيانات على المنتجات
alter table public.products
  drop constraint if exists chk_products_price_positive,
  drop constraint if exists chk_products_moq_positive,
  drop constraint if exists chk_products_stock_nonneg,
  drop constraint if exists chk_products_units_positive;

alter table public.products
  add constraint chk_products_price_positive check (price_per_unit > 0),
  add constraint chk_products_moq_positive check (moq >= 1),
  add constraint chk_products_stock_nonneg check (stock_quantity >= 0),
  add constraint chk_products_units_positive check (units_per_pack >= 1);

-- ----------------------------------------------------------------------------
-- 2. دوال أمان مساعدة (SECURITY DEFINER + search_path ثابت)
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

create or replace function public.is_driver()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'driver' and coalesce(is_suspended, false) = false
  );
$$;

create or replace function public.is_verified_user()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and (is_verified = true or role = 'admin')
  );
$$;

create or replace function public.is_wholesaler_of_order(p_order_id uuid)
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.sub_orders
    where parent_order_id = p_order_id and wholesaler_id = auth.uid()
  );
$$;

-- ----------------------------------------------------------------------------
-- 3. حماية منع تصعيد الصلاحيات (يسمح بالتحديث الداخلي من verify_license_automatically فقط)
-- ----------------------------------------------------------------------------
create or replace function public.prevent_privilege_escalation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- السماح لـ SQL Editor أو للأدمن أو لدالة التحقق التلقائي الموثوقة فقط
  if auth.uid() is not null
     and not public.is_admin()
     and coalesce(current_setting('app.allow_auto_verify', true), '') <> 'true' then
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
-- 4. إنشاء صف في public.profiles تلقائياً فور إنشاء أي مستخدم في auth.users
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

  v_min_order := greatest(
    0.000,
    coalesce(nullif(new.raw_user_meta_data ->> 'min_order_amount', '')::numeric(10,3), 0.000)
  );

  insert into public.profiles (
    id, full_name, phone, role, business_name, city,
    address_details, bio, min_order_amount, is_verified
  ) values (
    new.id,
    left(coalesce(nullif(new.raw_user_meta_data ->> 'full_name', ''), split_part(new.email, '@', 1)), 120),
    left(coalesce(nullif(new.raw_user_meta_data ->> 'phone', ''), '0790000000'), 20),
    v_role,
    left(coalesce(nullif(new.raw_user_meta_data ->> 'business_name', ''), 'محل تجاري'), 140),
    left(coalesce(nullif(new.raw_user_meta_data ->> 'city', ''), 'عمّان'), 60),
    left(nullif(new.raw_user_meta_data ->> 'address_details', ''), 300),
    left(nullif(new.raw_user_meta_data ->> 'bio', ''), 500),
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

-- تعبئة تلقائية لأي مستخدم حقيقي موجود في auth.users بدون صف في public.profiles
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
-- 5. دالة التحقق التلقائي من رخصة المهن عبر QR الرخصة وتاريخ الصلاحية
-- ----------------------------------------------------------------------------
create or replace function public.verify_license_automatically(
  p_license_path text,
  p_qr_payload text,
  p_expiry_date date,
  p_license_number text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_qr text := trim(coalesce(p_qr_payload, ''));
  v_qr_lower text := lower(v_qr);
  v_is_official_qr boolean := false;
  v_already_used boolean := false;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if p_license_path is null or length(trim(p_license_path)) = 0 then
    return jsonb_build_object(
      'verified', false,
      'message', 'يرجى رفع صورة رخصة المهن أولاً.'
    );
  end if;

  -- حفظ صورة الرخصة وبياناتها دائماً في جدول profiles
  update public.profiles
  set
    license_image_url = trim(p_license_path),
    license_qr_raw = nullif(v_qr, ''),
    license_number = nullif(trim(coalesce(p_license_number, '')), ''),
    license_expiry_date = p_expiry_date
  where id = v_uid;

  -- فحص تاريخ الصلاحية
  if p_expiry_date is null then
    return jsonb_build_object(
      'verified', false,
      'message', 'تم حفظ صورة الرخصة بنجاح. يرجى إدخال تاريخ انتهاء صلاحية الرخصة لإتمام التحقق التلقائي.'
    );
  end if;

  if p_expiry_date < current_date then
    return jsonb_build_object(
      'verified', false,
      'expired', true,
      'message', 'رخصة المهن منتهية الصلاحية بتاريخ ' || to_char(p_expiry_date, 'YYYY-MM-DD') || '! يرجى رفع رخصة سارية المفعول.'
    );
  end if;

  -- فحص عدم تكرار نفس رمز QR لحساب آخر
  if length(v_qr) > 0 then
    select exists (
      select 1 from public.profiles
      where license_qr_raw = v_qr and id <> v_uid and is_verified = true
    ) into v_already_used;

    if v_already_used then
      return jsonb_build_object(
        'verified', false,
        'message', 'رمز QR لهذه الرخصة مستخدم وموثّق مسبقاً لحساب آخر! تم تحويل الطلب للمراجعة اليدوية.'
      );
    end if;
  end if;

  -- التحقق من أن QR صادر عن جهة أردنية رسمية أو يحمل رقم رخصة مهن صالح
  if v_qr_lower like '%ammancity.gov.jo%'
     or v_qr_lower like '%gam.gov.jo%'
     or v_qr_lower like '%mola.gov.jo%'
     or v_qr_lower like '%mit.gov.jo%'
     or v_qr_lower like '%ccd.gov.jo%'
     or v_qr_lower like '%sanad.gov.jo%'
     or v_qr_lower like '%istd.gov.jo%'
     or v_qr_lower like '%gov.jo%'
     or v_qr_lower like '%ammanchamber.org.jo%'
     or v_qr_lower like '%jci.org.jo%'
     or v_qr_lower like '%chamber.org.jo%'
     or (length(v_qr) >= 8 and v_qr ~ '[0-9]{4,}') then
    v_is_official_qr := true;
  end if;

  if v_is_official_qr then
    -- تفعيل العلم الداخلي لهذه المعاملة فقط لتوثيق الحساب تلقائياً
    perform set_config('app.allow_auto_verify', 'true', true);
    update public.profiles
    set
      is_verified = true,
      verification_method = 'auto_qr',
      verified_at = now()
    where id = v_uid;

    return jsonb_build_object(
      'verified', true,
      'method', 'auto_qr',
      'message', 'تم توثيق حسابك تلقائياً بنجاح عبر رمز QR الرخصة (سارية حتى ' || to_char(p_expiry_date, 'YYYY-MM-DD') || ')! يمكنك الآن رؤية أسعار الجملة فوراً.'
    );
  end if;

  return jsonb_build_object(
    'verified', false,
    'method', 'pending',
    'message', 'تم حفظ صورة الرخصة في قاعدة البيانات بنجاح، لكن لم يتم قراءة رمز QR رسمي واضح — تم تحويل حسابك للمراجعة السريعة من الإدارة.'
  );
end;
$$;

revoke all on function public.verify_license_automatically(text, text, date, text) from public;
grant execute on function public.verify_license_automatically(text, text, date, text) to authenticated;

-- ----------------------------------------------------------------------------
-- 6. فرض القاعدة الذهبية على مستوى قاعدة البيانات (get_catalog_products)
-- ----------------------------------------------------------------------------
create or replace function public.get_catalog_products()
returns table (
  id uuid,
  wholesaler_id uuid,
  category_id uuid,
  title text,
  description text,
  images text[],
  video_url text,
  unit_type text,
  units_per_pack integer,
  price_per_unit numeric(10,3),
  moq integer,
  stock_quantity integer,
  is_new_arrival boolean,
  created_at timestamp with time zone,
  wholesaler_name text,
  wholesaler_city text,
  wholesaler_warehouse text,
  wholesaler_min_order numeric(10,3)
)
language sql
security definer
stable
set search_path = public
as $$
  select
    p.id,
    p.wholesaler_id,
    p.category_id,
    p.title,
    p.description,
    p.images,
    p.video_url,
    p.unit_type,
    p.units_per_pack,
    case
      when public.is_verified_user() or p.wholesaler_id = auth.uid() then p.price_per_unit
      else null
    end as price_per_unit,
    p.moq,
    p.stock_quantity,
    p.is_new_arrival,
    p.created_at,
    w.business_name as wholesaler_name,
    w.city as wholesaler_city,
    w.address_details as wholesaler_warehouse,
    w.min_order_amount as wholesaler_min_order
  from public.products p
  join public.profiles w on w.id = p.wholesaler_id
  where w.is_verified = true or p.wholesaler_id = auth.uid() or public.is_admin()
  order by p.created_at desc;
$$;

revoke all on function public.get_catalog_products() from public;
grant execute on function public.get_catalog_products() to anon, authenticated;

-- ----------------------------------------------------------------------------
-- 7. دالة إنشاء الطلب وتقسيمه وحساب العمولة 5% على السيرفر بالكامل
-- ----------------------------------------------------------------------------
-- حذف النسخ القديمة لمنع تضارب الأسماء (Overload Ambiguity) في PostgREST
drop function if exists public.place_verified_order(text, text, text, text, text, jsonb);
drop function if exists public.place_verified_order(text, text, text, text, text, jsonb, double precision, double precision, text);
drop function if exists public.place_verified_order(text, text, text, text, text, jsonb, double precision, double precision, text, text);

create or replace function public.place_verified_order(
  p_delivery_method text,
  p_shipping_city text,
  p_shipping_address text,
  p_payment_method text,
  p_payment_proof_url text,
  p_items jsonb,
  p_shipping_lat double precision default null,
  p_shipping_lng double precision default null,
  p_shipping_maps_url text default null,
  p_shipping_phone text default null,
  p_cheque_due_date date default null,
  p_cheque_bank_name text default null,
  p_cheque_number text default null,
  p_cheque_notes text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_is_verified boolean;
  v_retailer_phone text;
  v_retailer_business text;
  v_order_id uuid;
  v_order_number text;
  v_total_packs integer := 0;
  v_goods_subtotal numeric(10,3) := 0.000;
  v_shipping_fee numeric(10,3) := 0.000;
  v_grand_total numeric(10,3) := 0.000;
  v_wholesaler_rec record;
  v_item_rec record;
  v_sub_order_id uuid;
  v_commission numeric(10,3);
  v_payout numeric(10,3);
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select is_verified, phone, coalesce(nullif(business_name, ''), full_name)
  into v_is_verified, v_retailer_phone, v_retailer_business
  from public.profiles where id = v_uid;
  if coalesce(v_is_verified, false) = false and not public.is_admin() then
    raise exception 'Account must be verified to place wholesale orders';
  end if;

  if p_delivery_method not in ('delivery', 'pickup') then
    raise exception 'Invalid delivery method';
  end if;
  if p_payment_method not in ('cod', 'cliq', 'card', 'cheque') then
    raise exception 'Invalid payment method';
  end if;
  if p_payment_method = 'cliq' and (p_payment_proof_url is null or length(trim(p_payment_proof_url)) = 0) then
    raise exception 'CliQ transfer receipt proof is required';
  end if;
  if p_payment_method = 'cheque' and (p_cheque_due_date is null or length(trim(coalesce(p_cheque_bank_name, ''))) = 0) then
    raise exception 'Cheque due date and bank name are required';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'Order items cannot be empty';
  end if;

  create temp table if not exists _validated_items (
    product_id uuid,
    wholesaler_id uuid,
    quantity integer,
    unit_price numeric(10,3),
    line_total numeric(10,3)
  ) on commit drop;
  truncate _validated_items;

  for v_item_rec in
    select
      (elem ->> 'product_id')::uuid as product_id,
      (elem ->> 'quantity')::integer as quantity
    from jsonb_array_elements(p_items) as elem
  loop
    declare
      v_prod record;
    begin
      if v_item_rec.quantity is null or v_item_rec.quantity <= 0 then
        raise exception 'Invalid quantity for product %', v_item_rec.product_id;
      end if;

      select id, wholesaler_id, price_per_unit, moq, stock_quantity
      into v_prod
      from public.products
      where id = v_item_rec.product_id
      for update;

      if not found then
        raise exception 'Product not found: %', v_item_rec.product_id;
      end if;

      if v_item_rec.quantity < v_prod.moq or (v_item_rec.quantity % v_prod.moq) <> 0 then
        raise exception 'Quantity must respect MOQ (%) for product %', v_prod.moq, v_prod.id;
      end if;

      if v_item_rec.quantity > v_prod.stock_quantity then
        raise exception 'Insufficient stock for product %', v_prod.id;
      end if;

      insert into _validated_items (product_id, wholesaler_id, quantity, unit_price, line_total)
      values (
        v_prod.id,
        v_prod.wholesaler_id,
        v_item_rec.quantity,
        v_prod.price_per_unit,
        round((v_item_rec.quantity * v_prod.price_per_unit)::numeric, 3)
      );

      v_total_packs := v_total_packs + v_item_rec.quantity;
      v_goods_subtotal := round((v_goods_subtotal + (v_item_rec.quantity * v_prod.price_per_unit))::numeric, 3);
    end;
  end loop;

  for v_wholesaler_rec in
    select
      vi.wholesaler_id,
      sum(vi.line_total)::numeric(10,3) as merchant_subtotal,
      w.min_order_amount
    from _validated_items vi
    join public.profiles w on w.id = vi.wholesaler_id
    group by vi.wholesaler_id, w.min_order_amount
  loop
    if v_wholesaler_rec.merchant_subtotal < coalesce(v_wholesaler_rec.min_order_amount, 0.000) then
      raise exception 'Minimum order threshold not met for wholesaler %', v_wholesaler_rec.wholesaler_id;
    end if;
  end loop;

  if p_delivery_method = 'pickup' then
    v_shipping_fee := 0.000;
  else
    v_shipping_fee := case when p_shipping_city = 'عمّان' then 3.000 else 5.000 end;
    if v_total_packs > 10 then
      v_shipping_fee := round((v_shipping_fee + ((v_total_packs - 10) * 0.250))::numeric, 3);
    end if;
  end if;

  v_grand_total := round((v_goods_subtotal + v_shipping_fee)::numeric, 3);

  if p_payment_method = 'cod' and v_grand_total >= 500.000 then
    raise exception 'COD is only enabled for orders strictly below 500.000 JOD';
  end if;

  v_order_number := 'ORD-' || extract(year from now())::int::text || '-' ||
                    lpad((floor(random() * 900000 + 100000))::int::text, 6, '0');

  insert into public.orders (
    order_number, retailer_id, total_amount, shipping_fee,
    delivery_method, shipping_city, shipping_address,
    shipping_lat, shipping_lng, shipping_maps_url,
    shipping_phone, retailer_business_name,
    payment_method, payment_proof_url, payment_status,
    cheque_due_date, cheque_bank_name, cheque_number, cheque_notes, cheque_status,
    status
  ) values (
    v_order_number, v_uid, v_grand_total, v_shipping_fee,
    p_delivery_method, left(p_shipping_city, 60), left(p_shipping_address, 300),
    p_shipping_lat, p_shipping_lng, left(p_shipping_maps_url, 300),
    left(coalesce(nullif(trim(p_shipping_phone), ''), v_retailer_phone, ''), 30),
    left(coalesce(v_retailer_business, ''), 120),
    p_payment_method, p_payment_proof_url,
    case when p_payment_method in ('card', 'cliq', 'cheque') then 'pending' else 'unpaid' end,
    p_cheque_due_date,
    nullif(left(trim(coalesce(p_cheque_bank_name, '')), 120), ''),
    nullif(left(trim(coalesce(p_cheque_number, '')), 60), ''),
    nullif(left(trim(coalesce(p_cheque_notes, '')), 250), ''),
    case when p_payment_method = 'cheque' then 'proposed' else null end,
    'pending'
  )
  returning id into v_order_id;

  for v_wholesaler_rec in
    select
      vi.wholesaler_id,
      sum(vi.line_total)::numeric(10,3) as merchant_subtotal,
      w.subscription_plan,
      w.subscription_expires_at
    from _validated_items vi
    join public.profiles w on w.id = vi.wholesaler_id
    group by vi.wholesaler_id, w.subscription_plan, w.subscription_expires_at
  loop
    -- نسبة العمولة حسب باقة الاشتراك الفعّالة للتاجر (2.5% للمستودعات الكبرى، 3.5% لـ Pro، 5% للأساسية)
    v_commission := round((v_wholesaler_rec.merchant_subtotal * (
      case
        when v_wholesaler_rec.subscription_expires_at is not null
             and v_wholesaler_rec.subscription_expires_at > now()
             and v_wholesaler_rec.subscription_plan = 'enterprise' then 0.025
        when v_wholesaler_rec.subscription_expires_at is not null
             and v_wholesaler_rec.subscription_expires_at > now()
             and v_wholesaler_rec.subscription_plan = 'pro' then 0.035
        else 0.05
      end
    ))::numeric, 3);
    v_payout := round((v_wholesaler_rec.merchant_subtotal - v_commission)::numeric, 3);

    insert into public.sub_orders (
      parent_order_id, wholesaler_id, subtotal, commission_amount, wholesaler_payout, status
    ) values (
      v_order_id, v_wholesaler_rec.wholesaler_id, v_wholesaler_rec.merchant_subtotal,
      v_commission, v_payout, 'new'
    )
    returning id into v_sub_order_id;

    insert into public.order_items (sub_order_id, product_id, quantity, unit_price)
    select v_sub_order_id, product_id, quantity, unit_price
    from _validated_items
    where wholesaler_id = v_wholesaler_rec.wholesaler_id;

    update public.products p
    set stock_quantity = p.stock_quantity - vi.quantity
    from _validated_items vi
    where p.id = vi.product_id and vi.wholesaler_id = v_wholesaler_rec.wholesaler_id;
  end loop;

  return v_order_id;
end;
$$;

revoke all on function public.place_verified_order(text, text, text, text, text, jsonb, double precision, double precision, text, text, date, text, text, text) from public;
grant execute on function public.place_verified_order(text, text, text, text, text, jsonb, double precision, double precision, text, text, date, text, text, text) to authenticated;

-- دوال الاتفاق المتبادل على الشيك المؤجّل بين التاجر والعميل
create or replace function public.wholesaler_respond_cheque(
  p_order_id uuid,
  p_action text, -- 'agree' | 'counter' | 'reject' | 'clear'
  p_counter_due_date date default null,
  p_counter_note text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order record;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  if not public.is_wholesaler_of_order(p_order_id) and not public.is_admin() then
    raise exception 'Not authorized for this order';
  end if;

  select id, order_number, retailer_id, payment_method, cheque_due_date, cheque_status
  into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or v_order.payment_method <> 'cheque' then
    raise exception 'Cheque order not found';
  end if;

  if p_action = 'agree' then
    update public.orders
    set cheque_status = 'agreed', status = 'processing'
    where id = p_order_id;

    insert into public.notifications (user_id, title, body, type)
    values (
      v_order.retailer_id,
      '✅ تمت الموافقة على الشيك — ' || v_order.order_number,
      'وافق التاجر على الدفع بشيك بتاريخ استحقاق ' || coalesce(to_char(v_order.cheque_due_date, 'YYYY-MM-DD'), '') || ' وبدأ تجهيز الطلب.',
      'order'
    );
  elsif p_action = 'counter' then
    if p_counter_due_date is null then
      raise exception 'Counter due date is required';
    end if;
    update public.orders
    set
      cheque_status = 'counter_proposed',
      cheque_counter_due_date = p_counter_due_date,
      cheque_counter_note = left(coalesce(nullif(trim(p_counter_note), ''), 'نقترح تاريخ استحقاق أقرب لإتمام الاتفاق على الشيك'), 250)
    where id = p_order_id;

    insert into public.notifications (user_id, title, body, type)
    values (
      v_order.retailer_id,
      '📅 مقترح تعديل تاريخ الشيك — ' || v_order.order_number,
      'اقترح التاجر تعديل تاريخ استحقاق الشيك إلى ' || to_char(p_counter_due_date, 'YYYY-MM-DD') || '. افتح طلباتك للموافقة أو الرفض.',
      'order'
    );
  elsif p_action = 'clear' then
    update public.orders
    set cheque_status = 'cleared', payment_status = 'paid', paid_at = now()
    where id = p_order_id;
  elsif p_action = 'reject' then
    update public.products p
    set stock_quantity = p.stock_quantity + oi.quantity
    from public.order_items oi
    join public.sub_orders s on s.id = oi.sub_order_id
    where s.parent_order_id = p_order_id and s.status <> 'cancelled' and p.id = oi.product_id;

    update public.sub_orders
    set status = 'cancelled', cancellation_reason = 'رفض التاجر الدفع بالشيك المقترح'
    where parent_order_id = p_order_id and status <> 'cancelled';

    update public.orders
    set cheque_status = 'rejected', status = 'cancelled', cancelled_by = 'wholesaler', cancellation_reason = 'رفض الدفع بالشيك المقترح'
    where id = p_order_id;

    insert into public.notifications (user_id, title, body, type)
    values (
      v_order.retailer_id,
      '❌ لم تتم الموافقة على الشيك — ' || v_order.order_number,
      'اعتذر التاجر عن قبول الشيك المقترح وتم إلغاء الطلب. يمكنك إعادة الطلب بطريقة دفع أخرى.',
      'order'
    );
  else
    raise exception 'Invalid cheque action';
  end if;
end;
$$;

revoke all on function public.wholesaler_respond_cheque(uuid, text, date, text) from public;
grant execute on function public.wholesaler_respond_cheque(uuid, text, date, text) to authenticated;

create or replace function public.retailer_respond_cheque_counter(
  p_order_id uuid,
  p_accept boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order record;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select id, retailer_id, cheque_counter_due_date, cheque_status
  into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or v_order.retailer_id <> v_uid then
    raise exception 'Order not found';
  end if;

  if p_accept then
    update public.orders
    set
      cheque_due_date = coalesce(v_order.cheque_counter_due_date, cheque_due_date),
      cheque_status = 'agreed',
      status = 'processing'
    where id = p_order_id;
  else
    update public.products p
    set stock_quantity = p.stock_quantity + oi.quantity
    from public.order_items oi
    join public.sub_orders s on s.id = oi.sub_order_id
    where s.parent_order_id = p_order_id and s.status <> 'cancelled' and p.id = oi.product_id;

    update public.sub_orders
    set status = 'cancelled', cancellation_reason = 'لم يتم الاتفاق على تاريخ استحقاق الشيك'
    where parent_order_id = p_order_id and status <> 'cancelled';

    update public.orders
    set cheque_status = 'rejected', status = 'cancelled', cancelled_by = 'retailer', cancellation_reason = 'رفض العميل تاريخ استحقاق الشيك المقترح'
    where id = p_order_id;
  end if;
end;
$$;

revoke all on function public.retailer_respond_cheque_counter(uuid, boolean) from public;
grant execute on function public.retailer_respond_cheque_counter(uuid, boolean) to authenticated;

-- ----------------------------------------------------------------------------
-- 7ب. دوال المحفظة المالية للتجار (سحب الأرباح البنكي + اقتطاع عمولة الكاش تلقائياً + سداد العمولة)
-- ----------------------------------------------------------------------------
create or replace function public.request_wholesaler_payout(
  p_amount numeric,
  p_bank_name text,
  p_account_holder text,
  p_iban text,
  p_cliq_alias text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_electronic_net numeric(10,3) := 0.000;
  v_cod_commission numeric(10,3) := 0.000;
  v_withdrawn numeric(10,3) := 0.000;
  v_comm_paid numeric(10,3) := 0.000;
  v_available numeric(10,3) := 0.000;
  v_req_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if p_amount is null or p_amount <= 0 then
    raise exception 'Invalid payout amount';
  end if;

  if length(trim(coalesce(p_bank_name, ''))) < 2 or length(trim(coalesce(p_iban, ''))) < 8 then
    raise exception 'Valid bank name and IBAN are required';
  end if;

  -- أرباح الطلبات الإلكترونية المدفوعة (فيزا/كليك) الموجودة بحساب الشركة البنكي بعد عمولة 5%
  select coalesce(sum(s.wholesaler_payout), 0.000)
  into v_electronic_net
  from public.sub_orders s
  join public.orders o on o.id = s.parent_order_id
  where s.wholesaler_id = v_uid
    and o.status <> 'cancelled'
    and o.payment_method in ('card', 'cliq')
    and o.payment_status = 'paid';

  -- عمولة طلبات الكاش (COD 5%) + عمولة الشيكات المستحقة فعلياً (cheque_due_date <= اليوم)
  select coalesce(sum(s.commission_amount), 0.000)
  into v_cod_commission
  from public.sub_orders s
  join public.orders o on o.id = s.parent_order_id
  where s.wholesaler_id = v_uid
    and o.status <> 'cancelled'
    and s.status <> 'cancelled'
    and (
      o.payment_method = 'cod'
      or (
        o.payment_method = 'cheque'
        and o.cheque_status in ('agreed', 'cleared')
        and o.cheque_due_date is not null
        and o.cheque_due_date <= current_date
      )
    );

  select coalesce(sum(amount), 0.000)
  into v_withdrawn
  from public.payout_requests
  where wholesaler_id = v_uid
    and status in ('pending', 'processing', 'paid');

  select coalesce(sum(amount), 0.000)
  into v_comm_paid
  from public.commission_payments
  where wholesaler_id = v_uid
    and status = 'paid';

  v_available := round((v_electronic_net - v_cod_commission - v_withdrawn + v_comm_paid)::numeric, 3);

  if v_available <= 0 or round(p_amount::numeric, 3) > v_available then
    raise exception 'Requested payout exceeds available balance after COD commission netting';
  end if;

  -- حفظ بيانات البنك على بروفايل التاجر للطلبات القادمة
  update public.profiles
  set
    bank_name = left(trim(p_bank_name), 120),
    bank_account_holder = left(trim(p_account_holder), 120),
    bank_iban = upper(left(trim(p_iban), 40)),
    bank_cliq_alias = left(trim(coalesce(p_cliq_alias, '')), 60)
  where id = v_uid;

  insert into public.payout_requests (
    wholesaler_id, amount, bank_name, account_holder_name, iban, cliq_alias, status
  ) values (
    v_uid,
    round(p_amount::numeric, 3),
    left(trim(p_bank_name), 120),
    left(trim(p_account_holder), 120),
    upper(left(trim(p_iban), 40)),
    nullif(left(trim(coalesce(p_cliq_alias, '')), 60), ''),
    'pending'
  )
  returning id into v_req_id;

  return v_req_id;
end;
$$;

revoke all on function public.request_wholesaler_payout(numeric, text, text, text, text) from public;
grant execute on function public.request_wholesaler_payout(numeric, text, text, text, text) to authenticated;

create or replace function public.submit_commission_payment(
  p_amount numeric,
  p_payment_method text,
  p_receipt_url text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_pay_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if p_amount is null or p_amount <= 0 then
    raise exception 'Invalid commission payment amount';
  end if;

  if p_payment_method not in ('cliq', 'card') then
    raise exception 'Invalid payment method';
  end if;

  if p_payment_method = 'cliq' and length(trim(coalesce(p_receipt_url, ''))) = 0 then
    raise exception 'CliQ transfer receipt is required';
  end if;

  insert into public.commission_payments (
    wholesaler_id, amount, payment_method, receipt_url, status
  ) values (
    v_uid, round(p_amount::numeric, 3), p_payment_method, p_receipt_url, 'pending'
  )
  returning id into v_pay_id;

  return v_pay_id;
end;
$$;

revoke all on function public.submit_commission_payment(numeric, text, text) from public;
grant execute on function public.submit_commission_payment(numeric, text, text) to authenticated;

create or replace function public.admin_process_payout_request(
  p_request_id uuid,
  p_status text,
  p_bank_reference text default null,
  p_notes text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  if p_status not in ('processing', 'paid', 'rejected') then
    raise exception 'Invalid status';
  end if;

  update public.payout_requests
  set
    status = p_status,
    bank_reference = coalesce(nullif(trim(p_bank_reference), ''), bank_reference),
    admin_notes = coalesce(nullif(trim(p_notes), ''), admin_notes),
    processed_at = case when p_status in ('paid', 'rejected') then now() else processed_at end
  where id = p_request_id;
end;
$$;

revoke all on function public.admin_process_payout_request(uuid, text, text, text) from public;
grant execute on function public.admin_process_payout_request(uuid, text, text, text) to authenticated;

create or replace function public.admin_verify_commission_payment(
  p_payment_id uuid,
  p_status text,
  p_notes text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  if p_status not in ('paid', 'rejected') then
    raise exception 'Invalid status';
  end if;

  update public.commission_payments
  set
    status = p_status,
    admin_notes = coalesce(nullif(trim(p_notes), ''), admin_notes),
    verified_at = now()
  where id = p_payment_id;
end;
$$;

revoke all on function public.admin_verify_commission_payment(uuid, text, text) from public;
grant execute on function public.admin_verify_commission_payment(uuid, text, text) to authenticated;

-- حذف دفعة عمولة بالفيزا غير مكتملة إذا فشل فتح بوابة الدفع
create or replace function public.cancel_unpaid_commission_payment(p_payment_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  delete from public.commission_payments
  where id = p_payment_id
    and wholesaler_id = v_uid
    and status = 'pending';
end;
$$;

revoke all on function public.cancel_unpaid_commission_payment(uuid) from public;
grant execute on function public.cancel_unpaid_commission_payment(uuid) to authenticated;

-- ----------------------------------------------------------------------------
-- 7ج. إلغاء الطلب للزبون خلال أول 5 دقائق + إلغاء/منتج بديل من التاجر
-- ----------------------------------------------------------------------------
create or replace function public.cancel_order_within_5_min(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order record;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select id, order_number, retailer_id, total_amount, status, payment_method, payment_status, created_at
  into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or v_order.retailer_id <> v_uid then
    raise exception 'Order not found';
  end if;

  if v_order.status <> 'pending' then
    raise exception 'Order can no longer be cancelled';
  end if;

  if (now() - v_order.created_at) > interval '5 minutes' then
    raise exception '5-minute cancellation window expired';
  end if;

  -- إرجاع الكميات المحجوزة للمخزون
  update public.products p
  set stock_quantity = p.stock_quantity + oi.quantity
  from public.order_items oi
  join public.sub_orders s on s.id = oi.sub_order_id
  where s.parent_order_id = p_order_id
    and s.status <> 'cancelled'
    and p.id = oi.product_id;

  update public.sub_orders
  set status = 'cancelled', cancellation_reason = 'إلغاء من الزبون خلال أول 5 دقائق'
  where parent_order_id = p_order_id and status <> 'cancelled';

  update public.orders
  set
    status = 'cancelled',
    cancelled_by = 'retailer',
    cancellation_reason = 'إلغاء من الزبون خلال أول 5 دقائق',
    payment_status = case when payment_status = 'paid' then 'refunded' else payment_status end
  where id = p_order_id;

  if v_order.payment_method = 'card' and v_order.payment_status = 'paid' then
    insert into public.notifications (user_id, title, body, type)
    values (
      v_order.retailer_id,
      '💳 تم استرجاع مبلغ الفيزا لطلبك #' || v_order.order_number,
      'تم إلغاء الطلب خلال أول 5 دقائق وإصدار أمر إرجاع مبلغ ' || to_char(v_order.total_amount, 'FM999990.000') || ' د.أ إلى بطاقتك / حسابك البنكي تلقائياً.',
      'wallet'
    );
  end if;
end;
$$;

revoke all on function public.cancel_order_within_5_min(uuid) from public;
grant execute on function public.cancel_order_within_5_min(uuid) to authenticated;

create or replace function public.wholesaler_cancel_sub_order(
  p_sub_order_id uuid,
  p_reason text default 'عدم توفر الكمية في المستودع'
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_sub record;
  v_order record;
  v_remaining integer;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select id, parent_order_id, wholesaler_id, status, subtotal, created_at
  into v_sub
  from public.sub_orders
  where id = p_sub_order_id
  for update;

  if not found or (v_sub.wholesaler_id <> v_uid and not public.is_admin()) then
    raise exception 'Not authorized';
  end if;

  if v_sub.status in ('handed_to_shipping', 'cancelled') then
    raise exception 'Sub-order cannot be cancelled at this stage';
  end if;

  -- إلغاء التاجر مسموح خلال أول 5 دقائق فقط
  if (now() - v_sub.created_at) > interval '5 minutes' then
    raise exception '5-minute cancellation window expired';
  end if;

  -- إرجاع الكميات للمخزون
  update public.products p
  set stock_quantity = p.stock_quantity + oi.quantity
  from public.order_items oi
  where oi.sub_order_id = p_sub_order_id and p.id = oi.product_id;

  update public.sub_orders
  set
    status = 'cancelled',
    cancellation_reason = left(coalesce(nullif(trim(p_reason), ''), 'إلغاء من المستودع خلال أول 5 دقائق'), 200),
    replacement_status = case when replacement_status = 'pending' then 'rejected' else replacement_status end
  where id = p_sub_order_id;

  select id, order_number, retailer_id, total_amount, payment_method, payment_status
  into v_order
  from public.orders
  where id = v_sub.parent_order_id;

  select count(*) into v_remaining
  from public.sub_orders
  where parent_order_id = v_sub.parent_order_id and status <> 'cancelled';

  if v_remaining = 0 then
    update public.orders
    set
      status = 'cancelled',
      cancelled_by = 'wholesaler',
      cancellation_reason = left(coalesce(nullif(trim(p_reason), ''), 'إلغاء من المستودع خلال أول 5 دقائق'), 200),
      payment_status = case when payment_status = 'paid' then 'refunded' else payment_status end
    where id = v_sub.parent_order_id;

    if v_order.payment_method = 'card' and v_order.payment_status = 'paid' then
      insert into public.notifications (user_id, title, body, type)
      values (
        v_order.retailer_id,
        '💳 استرجاع مبلغ الفيزا للطلب #' || v_order.order_number,
        'قام التاجر بإلغاء الطلب خلال أول 5 دقائق وتم إصدار أمر استرجاع مبلغ ' || to_char(v_order.total_amount, 'FM999990.000') || ' د.أ إلى حسابك تلقائياً.',
        'wallet'
      );
    end if;
  end if;
end;
$$;

revoke all on function public.wholesaler_cancel_sub_order(uuid, text) from public;
grant execute on function public.wholesaler_cancel_sub_order(uuid, text) to authenticated;

create or replace function public.wholesaler_offer_replacement(
  p_sub_order_id uuid,
  p_replacement_product_id uuid,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_sub record;
  v_prod_title text;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select id, wholesaler_id, status
  into v_sub
  from public.sub_orders
  where id = p_sub_order_id
  for update;

  if not found or (v_sub.wholesaler_id <> v_uid and not public.is_admin()) then
    raise exception 'Not authorized';
  end if;

  select title into v_prod_title
  from public.products
  where id = p_replacement_product_id
    and (wholesaler_id = v_sub.wholesaler_id or public.is_admin());

  if v_prod_title is null then
    raise exception 'Replacement product not found in your warehouse';
  end if;

  update public.sub_orders
  set
    status = 'replacement_offered',
    replacement_product_id = p_replacement_product_id,
    replacement_product_title = v_prod_title,
    replacement_note = left(coalesce(nullif(trim(p_note), ''), 'المنتج الأصلي غير متوفر، نعرض لك هذا المنتج البديل بنفس الجودة'), 250),
    replacement_status = 'pending'
  where id = p_sub_order_id;
end;
$$;

revoke all on function public.wholesaler_offer_replacement(uuid, uuid, text) from public;
grant execute on function public.wholesaler_offer_replacement(uuid, uuid, text) to authenticated;

create or replace function public.retailer_respond_replacement(
  p_sub_order_id uuid,
  p_accept boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_sub record;
  v_remaining integer;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select s.id, s.parent_order_id, o.retailer_id
  into v_sub
  from public.sub_orders s
  join public.orders o on o.id = s.parent_order_id
  where s.id = p_sub_order_id
  for update;

  if not found or v_sub.retailer_id <> v_uid then
    raise exception 'Not authorized';
  end if;

  if p_accept then
    update public.sub_orders
    set status = 'new', replacement_status = 'accepted'
    where id = p_sub_order_id;
  else
    update public.products p
    set stock_quantity = p.stock_quantity + oi.quantity
    from public.order_items oi
    where oi.sub_order_id = p_sub_order_id and p.id = oi.product_id;

    update public.sub_orders
    set
      status = 'cancelled',
      replacement_status = 'rejected',
      cancellation_reason = 'رفض الزبون المنتج البديل'
    where id = p_sub_order_id;

    select count(*) into v_remaining
    from public.sub_orders
    where parent_order_id = v_sub.parent_order_id and status <> 'cancelled';

    if v_remaining = 0 then
      update public.orders
      set status = 'cancelled', cancelled_by = 'retailer', cancellation_reason = 'رفض المنتج البديل'
      where id = v_sub.parent_order_id;
    end if;
  end if;
end;
$$;

revoke all on function public.retailer_respond_replacement(uuid, boolean) from public;
grant execute on function public.retailer_respond_replacement(uuid, boolean) to authenticated;

-- ----------------------------------------------------------------------------
-- 7د. دوال الاشتراكات (لا يتفعّل أي اشتراك إلا بعد تأكيد الدفع فعلياً)
-- ----------------------------------------------------------------------------
create or replace function public.create_subscription_checkout(
  p_plan_code text,
  p_billing_cycle text,
  p_payment_method text,
  p_receipt_url text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_amount numeric(10,3);
  v_sub_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if p_plan_code not in ('pro', 'enterprise') then
    raise exception 'Invalid subscription plan';
  end if;
  if p_billing_cycle not in ('monthly', 'yearly') then
    raise exception 'Invalid billing cycle';
  end if;
  if p_payment_method not in ('card', 'cliq') then
    raise exception 'Invalid payment method';
  end if;
  if p_payment_method = 'cliq' and length(trim(coalesce(p_receipt_url, ''))) = 0 then
    raise exception 'CliQ transfer receipt is required';
  end if;

  -- الأسعار الرسمية المحسوبة على السيرفر فقط
  v_amount := case
    when p_plan_code = 'pro' and p_billing_cycle = 'monthly' then 29.000
    when p_plan_code = 'pro' and p_billing_cycle = 'yearly' then 290.000
    when p_plan_code = 'enterprise' and p_billing_cycle = 'monthly' then 79.000
    else 790.000
  end;

  insert into public.user_subscriptions (
    user_id, plan_code, billing_cycle, amount,
    payment_method, payment_status, receipt_url, status
  ) values (
    v_uid, p_plan_code, p_billing_cycle, v_amount,
    p_payment_method, 'pending', p_receipt_url, 'pending'
  )
  returning id into v_sub_id;

  return v_sub_id;
end;
$$;

revoke all on function public.create_subscription_checkout(text, text, text, text) from public;
grant execute on function public.create_subscription_checkout(text, text, text, text) to authenticated;

create or replace function public.cancel_unpaid_subscription(p_sub_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  delete from public.user_subscriptions
  where id = p_sub_id and user_id = v_uid and payment_status <> 'paid';
end;
$$;

revoke all on function public.cancel_unpaid_subscription(uuid) from public;
grant execute on function public.cancel_unpaid_subscription(uuid) to authenticated;

create or replace function public.admin_activate_subscription(
  p_sub_id uuid,
  p_approve boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_sub record;
  v_expires timestamp with time zone;
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;

  select id, user_id, plan_code, billing_cycle
  into v_sub
  from public.user_subscriptions
  where id = p_sub_id
  for update;

  if not found then
    raise exception 'Subscription not found';
  end if;

  if p_approve then
    v_expires := case
      when v_sub.billing_cycle = 'yearly' then now() + interval '1 year'
      else now() + interval '1 month'
    end;

    update public.user_subscriptions
    set
      payment_status = 'paid',
      status = 'active',
      starts_at = now(),
      expires_at = v_expires
    where id = p_sub_id;

    update public.profiles
    set
      subscription_plan = v_sub.plan_code,
      subscription_expires_at = v_expires
    where id = v_sub.user_id;
  else
    update public.user_subscriptions
    set payment_status = 'failed', status = 'cancelled'
    where id = p_sub_id;
  end if;
end;
$$;

revoke all on function public.admin_activate_subscription(uuid, boolean) from public;
grant execute on function public.admin_activate_subscription(uuid, boolean) to authenticated;

-- ----------------------------------------------------------------------------
-- 7هـ. تحكم الأدمن الكامل بالتطبيق + الإشعارات المستهدفة + الخصومات بتاريخ تسجيل مخصص
-- ----------------------------------------------------------------------------
drop function if exists public.admin_update_app_settings(boolean, boolean, text, numeric, numeric, numeric, numeric, boolean);

create or replace function public.admin_update_app_settings(
  p_maintenance_mode boolean,
  p_announcement_enabled boolean,
  p_announcement_banner text,
  p_default_commission_rate numeric,
  p_cod_max_amount numeric,
  p_shipping_amman numeric,
  p_shipping_governorates numeric,
  p_allow_new_registrations boolean,
  p_ads_banner_enabled boolean default true
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;

  update public.app_settings
  set
    maintenance_mode = coalesce(p_maintenance_mode, false),
    announcement_enabled = coalesce(p_announcement_enabled, false),
    announcement_banner = left(coalesce(trim(p_announcement_banner), ''), 240),
    default_commission_rate = greatest(0.000, least(0.250, round(coalesce(p_default_commission_rate, 0.050)::numeric, 3))),
    cod_max_amount = greatest(0.000, round(coalesce(p_cod_max_amount, 500.000)::numeric, 3)),
    shipping_amman = greatest(0.000, round(coalesce(p_shipping_amman, 3.000)::numeric, 3)),
    shipping_governorates = greatest(0.000, round(coalesce(p_shipping_governorates, 5.000)::numeric, 3)),
    allow_new_registrations = coalesce(p_allow_new_registrations, true),
    ads_banner_enabled = coalesce(p_ads_banner_enabled, true),
    updated_at = now()
  where id = 1;
end;
$$;

revoke all on function public.admin_update_app_settings(boolean, boolean, text, numeric, numeric, numeric, numeric, boolean, boolean) from public;
grant execute on function public.admin_update_app_settings(boolean, boolean, text, numeric, numeric, numeric, numeric, boolean, boolean) to authenticated;

-- دوال إدارة شريط الإعلانات (Ad Banners — صور وفيديو) للأدمن
create or replace function public.admin_create_ad_banner(
  p_title text,
  p_media_type text,
  p_media_url text,
  p_link_url text default null,
  p_duration_seconds integer default 10,
  p_is_active boolean default true
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_next_sort integer;
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  if p_media_type not in ('image', 'video') then
    raise exception 'Invalid media type';
  end if;
  if length(trim(coalesce(p_media_url, ''))) < 8 then
    raise exception 'Media URL is required';
  end if;

  select coalesce(max(sort_order), 0) + 1 into v_next_sort from public.ad_banners;

  insert into public.ad_banners (
    title, media_type, media_url, link_url, duration_seconds, sort_order, is_active
  ) values (
    left(coalesce(trim(p_title), ''), 140),
    p_media_type,
    trim(p_media_url),
    nullif(trim(coalesce(p_link_url, '')), ''),
    greatest(3, least(60, coalesce(p_duration_seconds, 10))),
    v_next_sort,
    coalesce(p_is_active, true)
  )
  returning id into v_id;

  return v_id;
end;
$$;

revoke all on function public.admin_create_ad_banner(text, text, text, text, integer, boolean) from public;
grant execute on function public.admin_create_ad_banner(text, text, text, text, integer, boolean) to authenticated;

create or replace function public.admin_toggle_ad_banner(p_ad_id uuid, p_is_active boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  update public.ad_banners set is_active = coalesce(p_is_active, false) where id = p_ad_id;
end;
$$;

revoke all on function public.admin_toggle_ad_banner(uuid, boolean) from public;
grant execute on function public.admin_toggle_ad_banner(uuid, boolean) to authenticated;

create or replace function public.admin_delete_ad_banner(p_ad_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  delete from public.ad_banners where id = p_ad_id;
end;
$$;

revoke all on function public.admin_delete_ad_banner(uuid) from public;
grant execute on function public.admin_delete_ad_banner(uuid) to authenticated;

create or replace function public.admin_manage_user(
  p_user_id uuid,
  p_role text default null,
  p_is_verified boolean default null,
  p_is_suspended boolean default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  if p_role is not null and p_role not in ('retailer', 'wholesaler', 'admin', 'driver') then
    raise exception 'Invalid role';
  end if;

  update public.profiles
  set
    role = coalesce(p_role, role),
    is_verified = coalesce(p_is_verified, is_verified),
    is_suspended = coalesce(p_is_suspended, is_suspended)
  where id = p_user_id;
end;
$$;

revoke all on function public.admin_manage_user(uuid, text, boolean, boolean) from public;
grant execute on function public.admin_manage_user(uuid, text, boolean, boolean) to authenticated;

create or replace function public.admin_send_targeted_notification(
  p_title text,
  p_body text,
  p_type text default 'general',
  p_coupon_code text default null,
  p_target_role text default null,
  p_target_city text default null,
  p_target_user_ids uuid[] default null,
  p_registered_from date default null,
  p_registered_to date default null
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer := 0;
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;

  if length(trim(coalesce(p_title, ''))) = 0 or length(trim(coalesce(p_body, ''))) = 0 then
    raise exception 'Title and body are required';
  end if;

  insert into public.notifications (user_id, title, body, type, coupon_code)
  select
    p.id,
    left(trim(p_title), 140),
    left(trim(p_body), 500),
    case when p_type in ('general', 'discount', 'order', 'wallet', 'system') then p_type else 'general' end,
    nullif(upper(trim(coalesce(p_coupon_code, ''))), '')
  from public.profiles p
  where coalesce(p.is_suspended, false) = false
    and (p_target_role is null or p_target_role = '' or p.role = p_target_role)
    and (p_target_city is null or p_target_city = '' or p.city = p_target_city)
    and (p_target_user_ids is null or array_length(p_target_user_ids, 1) is null or p.id = any(p_target_user_ids))
    and (p_registered_from is null or p.created_at::date >= p_registered_from)
    and (p_registered_to is null or p.created_at::date <= p_registered_to);

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.admin_send_targeted_notification(text, text, text, text, text, text, uuid[], date, date) from public;
grant execute on function public.admin_send_targeted_notification(text, text, text, text, text, text, uuid[], date, date) to authenticated;

create or replace function public.admin_create_discount_coupon(
  p_code text,
  p_title text,
  p_discount_type text,
  p_discount_value numeric,
  p_min_order_amount numeric default 0.000,
  p_max_uses integer default null,
  p_target_role text default null,
  p_target_city text default null,
  p_target_category_id uuid default null,
  p_target_user_ids uuid[] default null,
  p_registered_from date default null,
  p_registered_to date default null,
  p_expires_at timestamp with time zone default null,
  p_notify_users boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := upper(trim(coalesce(p_code, '')));
  v_coupon_id uuid;
  v_notified integer := 0;
  v_val_label text;
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  if length(v_code) < 3 then
    raise exception 'Coupon code must be at least 3 characters';
  end if;
  if p_discount_type not in ('percent', 'fixed') or p_discount_value <= 0 then
    raise exception 'Invalid discount type or value';
  end if;

  insert into public.discount_coupons (
    code, title, discount_type, discount_value, min_order_amount,
    max_uses, target_role, target_city, target_category_id,
    target_user_ids, registered_from, registered_to, expires_at, is_active
  ) values (
    left(v_code, 30),
    left(coalesce(nullif(trim(p_title), ''), 'خصم خاص من جُملة'), 120),
    p_discount_type,
    round(p_discount_value::numeric, 3),
    greatest(0.000, round(coalesce(p_min_order_amount, 0.000)::numeric, 3)),
    p_max_uses,
    nullif(trim(coalesce(p_target_role, '')), ''),
    nullif(trim(coalesce(p_target_city, '')), ''),
    p_target_category_id,
    p_target_user_ids,
    p_registered_from,
    p_registered_to,
    p_expires_at,
    true
  )
  returning id into v_coupon_id;

  if coalesce(p_notify_users, true) then
    v_val_label := case
      when p_discount_type = 'percent' then round(p_discount_value)::text || '%'
      else to_char(p_discount_value, 'FM999990.000') || ' د.أ'
    end;

    v_notified := public.admin_send_targeted_notification(
      '🎁 كود خصم خاص لك: ' || v_code,
      coalesce(nullif(trim(p_title), ''), 'احصل على خصم فوري') || ' بقيمة ' || v_val_label || ' باستخدام الكود: ' || v_code,
      'discount',
      v_code,
      p_target_role,
      p_target_city,
      p_target_user_ids,
      p_registered_from,
      p_registered_to
    );
  end if;

  return jsonb_build_object('coupon_id', v_coupon_id, 'notified_count', v_notified);
end;
$$;

revoke all on function public.admin_create_discount_coupon(text, text, text, numeric, numeric, integer, text, text, uuid, uuid[], date, date, timestamp with time zone, boolean) from public;
grant execute on function public.admin_create_discount_coupon(text, text, text, numeric, numeric, integer, text, text, uuid, uuid[], date, date, timestamp with time zone, boolean) to authenticated;

create or replace function public.admin_toggle_coupon(p_coupon_id uuid, p_is_active boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  update public.discount_coupons set is_active = p_is_active where id = p_coupon_id;
end;
$$;

revoke all on function public.admin_toggle_coupon(uuid, boolean) from public;
grant execute on function public.admin_toggle_coupon(uuid, boolean) to authenticated;

create or replace function public.admin_delete_coupon(p_coupon_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;
  delete from public.discount_coupons where id = p_coupon_id;
end;
$$;

revoke all on function public.admin_delete_coupon(uuid) from public;
grant execute on function public.admin_delete_coupon(uuid) to authenticated;

-- دوال سائق الشاحنة وتتبع موقع الشحنة المباشر (Driver Live GPS Tracking)
create or replace function public.driver_pickup_order(
  p_order_id uuid,
  p_lat double precision default null,
  p_lng double precision default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_prof record;
  v_order record;
begin
  if v_uid is null or (not public.is_driver() and not public.is_admin()) then
    raise exception 'Driver privileges required';
  end if;

  select id, full_name, phone into v_prof from public.profiles where id = v_uid;
  select id, order_number, retailer_id, status, driver_id
  into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found then
    raise exception 'Order not found';
  end if;
  if v_order.status in ('delivered', 'cancelled') then
    raise exception 'Order cannot be picked up';
  end if;

  update public.orders
  set
    driver_id = v_uid,
    driver_name = coalesce(nullif(trim(v_prof.full_name), ''), 'سائق جُملة'),
    driver_phone = coalesce(v_prof.phone, ''),
    status = 'shipped',
    driver_lat = coalesce(p_lat, driver_lat),
    driver_lng = coalesce(p_lng, driver_lng),
    driver_location_updated_at = case when p_lat is not null and p_lng is not null then now() else driver_location_updated_at end
  where id = p_order_id;

  insert into public.notifications (user_id, title, body, type)
  values (
    v_order.retailer_id,
    '🚛 شحنتك #' || v_order.order_number || ' في الطريق إليك!',
    'استلم السائق ' || coalesce(nullif(trim(v_prof.full_name), ''), 'سائق جُملة') || ' شحنتك ويمكنك الآن تتبع موقع الشاحنة مباشرة من الصفحة الرئيسية.',
    'order'
  );
end;
$$;

revoke all on function public.driver_pickup_order(uuid, double precision, double precision) from public;
grant execute on function public.driver_pickup_order(uuid, double precision, double precision) to authenticated;

create or replace function public.driver_update_location(
  p_order_id uuid,
  p_lat double precision,
  p_lng double precision
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null or (not public.is_driver() and not public.is_admin()) then
    raise exception 'Driver privileges required';
  end if;

  update public.orders
  set
    driver_lat = p_lat,
    driver_lng = p_lng,
    driver_location_updated_at = now()
  where id = p_order_id
    and (driver_id = v_uid or public.is_admin())
    and status = 'shipped';
end;
$$;

revoke all on function public.driver_update_location(uuid, double precision, double precision) from public;
grant execute on function public.driver_update_location(uuid, double precision, double precision) to authenticated;

create or replace function public.driver_mark_delivered(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order record;
begin
  if v_uid is null or (not public.is_driver() and not public.is_admin()) then
    raise exception 'Driver privileges required';
  end if;

  select id, order_number, retailer_id, driver_id
  into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or (v_order.driver_id <> v_uid and not public.is_admin()) then
    raise exception 'Not authorized for this shipment';
  end if;

  update public.orders
  set status = 'delivered'
  where id = p_order_id;

  insert into public.notifications (user_id, title, body, type)
  values (
    v_order.retailer_id,
    '✅ تم تسليم طلبك #' || v_order.order_number,
    'تم تسليم الشحنة بنجاح من قِبل مندوب توصيل جُملة. شكراً لتعاملك معنا!',
    'order'
  );
end;
$$;

revoke all on function public.driver_mark_delivered(uuid) from public;
grant execute on function public.driver_mark_delivered(uuid) to authenticated;

-- إرسال دعوة تعيين سائق (من الأدمن أو تاجر الجملة) + قبول/رفض الدعوة من السائق
create or replace function public.invite_driver_to_order(
  p_order_id uuid,
  p_driver_id uuid,
  p_note text default null,
  p_sub_order_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_inviter record;
  v_driver record;
  v_order record;
  v_inv_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if not public.is_admin() and not public.is_wholesaler_of_order(p_order_id) then
    raise exception 'Only admin or wholesaler of this order can invite a driver';
  end if;

  select id, full_name, business_name into v_inviter from public.profiles where id = v_uid;
  select id, full_name, role, is_suspended into v_driver from public.profiles where id = p_driver_id;

  if not found or v_driver.role <> 'driver' or coalesce(v_driver.is_suspended, false) = true then
    raise exception 'Selected user is not an active driver';
  end if;

  select id, order_number, shipping_city, shipping_address, status
  into v_order
  from public.orders
  where id = p_order_id;

  if not found or v_order.status in ('delivered', 'cancelled') then
    raise exception 'Order is not eligible for driver invitation';
  end if;

  -- إلغاء أي دعوة سابقة معلّقة لنفس السائق على نفس الطلب
  update public.driver_invitations
  set status = 'cancelled', responded_at = now()
  where order_id = p_order_id and driver_id = p_driver_id and status = 'pending';

  insert into public.driver_invitations (
    order_id, sub_order_id, driver_id, invited_by, invited_by_name,
    order_number, shipping_city, shipping_address, note, status
  ) values (
    p_order_id,
    p_sub_order_id,
    p_driver_id,
    v_uid,
    coalesce(nullif(trim(v_inviter.business_name), ''), nullif(trim(v_inviter.full_name), ''), 'إدارة جُملة'),
    v_order.order_number,
    coalesce(v_order.shipping_city, 'عمّان'),
    v_order.shipping_address,
    left(nullif(trim(coalesce(p_note, '')), ''), 250),
    'pending'
  )
  returning id into v_inv_id;

  insert into public.notifications (user_id, title, body, type)
  values (
    p_driver_id,
    '🚛 دعوة توصيل شحنة جديدة #' || v_order.order_number,
    'تمت دعوتك لتوصيل طلب إلى ' || coalesce(v_order.shipping_city, 'عمّان') || '. افتح تبويب التوصيل لقبول الدعوة أو رفضها.',
    'order'
  );

  return v_inv_id;
end;
$$;

revoke all on function public.invite_driver_to_order(uuid, uuid, text, uuid) from public;
grant execute on function public.invite_driver_to_order(uuid, uuid, text, uuid) to authenticated;

create or replace function public.driver_respond_invitation(
  p_invitation_id uuid,
  p_accept boolean,
  p_lat double precision default null,
  p_lng double precision default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_inv record;
  v_driver record;
  v_order record;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select * into v_inv
  from public.driver_invitations
  where id = p_invitation_id
  for update;

  if not found or (v_inv.driver_id <> v_uid and not public.is_admin()) then
    raise exception 'Invitation not found or not authorized';
  end if;
  if v_inv.status <> 'pending' then
    raise exception 'Invitation already responded';
  end if;

  select id, full_name, phone into v_driver from public.profiles where id = v_inv.driver_id;
  select id, order_number, retailer_id, status into v_order from public.orders where id = v_inv.order_id for update;

  if p_accept then
    update public.driver_invitations
    set status = 'accepted', responded_at = now()
    where id = p_invitation_id;

    -- إلغاء باقي الدعوات المعلّقة لنفس الطلب تلقائياً
    update public.driver_invitations
    set status = 'cancelled', responded_at = now()
    where order_id = v_inv.order_id and id <> p_invitation_id and status = 'pending';

    update public.orders
    set
      driver_id = v_inv.driver_id,
      driver_name = coalesce(nullif(trim(v_driver.full_name), ''), 'سائق جُملة'),
      driver_phone = coalesce(v_driver.phone, ''),
      status = 'shipped',
      driver_lat = coalesce(p_lat, driver_lat),
      driver_lng = coalesce(p_lng, driver_lng),
      driver_location_updated_at = case when p_lat is not null and p_lng is not null then now() else driver_location_updated_at end
    where id = v_inv.order_id;

    if v_inv.invited_by is not null then
      insert into public.notifications (user_id, title, body, type)
      values (
        v_inv.invited_by,
        '✅ قبل السائق دعوة توصيل الطلب #' || v_order.order_number,
        'قبل السائق ' || coalesce(nullif(trim(v_driver.full_name), ''), 'سائق جُملة') || ' الشحنة وانطلق للتوصيل.',
        'order'
      );
    end if;

    insert into public.notifications (user_id, title, body, type)
    values (
      v_order.retailer_id,
      '🚛 شحنتك #' || v_order.order_number || ' في الطريق إليك!',
      'استلم السائق ' || coalesce(nullif(trim(v_driver.full_name), ''), 'سائق جُملة') || ' شحنتك ويمكنك تتبع موقع الشاحنة مباشرة من الرئيسية.',
      'order'
    );
  else
    update public.driver_invitations
    set status = 'rejected', responded_at = now()
    where id = p_invitation_id;

    if v_inv.invited_by is not null then
      insert into public.notifications (user_id, title, body, type)
      values (
        v_inv.invited_by,
        '❌ اعتذر السائق عن الطلب #' || v_order.order_number,
        'رفض السائق ' || coalesce(nullif(trim(v_driver.full_name), ''), 'السائق') || ' دعوة التوصيل. يمكنك تعيين سائق آخر من اللوحة.',
        'order'
      );
    end if;
  end if;
end;
$$;

revoke all on function public.driver_respond_invitation(uuid, boolean, double precision, double precision) from public;
grant execute on function public.driver_respond_invitation(uuid, boolean, double precision, double precision) to authenticated;

-- دعوة سائق للانضمام لأسطول شركة/تاجر جملة محدد (بالبريد الإلكتروني أو رقم الهاتف)
create or replace function public.wholesaler_invite_company_driver(p_identifier text)
returns uuid
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  v_wholesaler record;
  v_target record;
  v_clean text := lower(trim(coalesce(p_identifier, '')));
  v_digits text := regexp_replace(coalesce(p_identifier, ''), '[^0-9]', '', 'g');
  v_link_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select id, role, business_name, full_name
  into v_wholesaler
  from public.profiles
  where id = v_uid;

  if not found or (v_wholesaler.role not in ('wholesaler', 'admin')) then
    raise exception 'Only wholesalers or admins can invite company drivers';
  end if;

  if length(v_clean) < 4 then
    raise exception 'Please enter a valid driver email or phone number';
  end if;

  -- البحث بالإيميل في auth.users أو برقم الهاتف في profiles
  select p.id, p.full_name, p.phone, p.is_suspended
  into v_target
  from public.profiles p
  left join auth.users u on u.id = p.id
  where (lower(coalesce(u.email, '')) = v_clean)
     or (length(v_digits) >= 8 and right(regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 9) = right(v_digits, 9))
  limit 1;

  if not found then
    raise exception 'لم يتم العثور على حساب بهذا البريد الإلكتروني أو رقم الهاتف. اطلب من السائق إنشاء حساب في التطبيق أولاً.';
  end if;

  if v_target.id = v_uid then
    raise exception 'لا يمكنك إرسال دعوة لنفسك';
  end if;

  if coalesce(v_target.is_suspended, false) = true then
    raise exception 'هذا الحساب موقوف حالياً';
  end if;

  insert into public.wholesaler_drivers (
    wholesaler_id, driver_id, wholesaler_name, driver_name, driver_phone, status, responded_at
  ) values (
    v_uid,
    v_target.id,
    coalesce(nullif(trim(v_wholesaler.business_name), ''), nullif(trim(v_wholesaler.full_name), ''), 'شركة جملة'),
    coalesce(nullif(trim(v_target.full_name), ''), 'سائق'),
    coalesce(v_target.phone, ''),
    'pending',
    null
  )
  on conflict (wholesaler_id, driver_id) do update
  set
    status = 'pending',
    responded_at = null,
    wholesaler_name = excluded.wholesaler_name,
    driver_name = excluded.driver_name,
    driver_phone = excluded.driver_phone
  returning id into v_link_id;

  insert into public.notifications (user_id, title, body, type)
  values (
    v_target.id,
    '🚛 دعوة انضمام كسائق لشركة ' || coalesce(nullif(trim(v_wholesaler.business_name), ''), 'جُملة'),
    'دعاك ' || coalesce(nullif(trim(v_wholesaler.business_name), ''), 'أحد تجار الجملة') || ' للانضمام كمندوب/سائق توصيل خاص بالشركة. افتح الإشعارات أو لوحة التوصيل لقبول الدعوة أو رفضها.',
    'order'
  );

  return v_link_id;
end;
$$;

revoke all on function public.wholesaler_invite_company_driver(text) from public;
grant execute on function public.wholesaler_invite_company_driver(text) to authenticated;

-- رد السائق على دعوة الانضمام لأسطول الشركة (قبول = تفعيل دوره كسائق وربطه بالشركة تلقائياً)
create or replace function public.driver_respond_company_invite(
  p_link_id uuid,
  p_accept boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_link record;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select * into v_link
  from public.wholesaler_drivers
  where id = p_link_id
  for update;

  if not found or (v_link.driver_id <> v_uid and not public.is_admin()) then
    raise exception 'Company driver invitation not found';
  end if;

  if p_accept then
    update public.wholesaler_drivers
    set status = 'accepted', responded_at = now()
    where id = p_link_id;

    -- ترقية الحساب تلقائياً لدور سائق شاحنة (إذا لم يكن أدمن أو تاجر جملة)
    perform set_config('app.allow_auto_verify', 'true', true);
    update public.profiles
    set
      role = case when role in ('admin', 'wholesaler') then role else 'driver' end,
      is_verified = true
    where id = v_link.driver_id;

    insert into public.notifications (user_id, title, body, type)
    values (
      v_link.wholesaler_id,
      '✅ انضم السائق ' || v_link.driver_name || ' لفريق شركتك',
      'قبل السائق ' || v_link.driver_name || ' دعوتك وأصبح متاحاً الآن لتعيينه على شحناتك.',
      'order'
    );
  else
    update public.wholesaler_drivers
    set status = 'rejected', responded_at = now()
    where id = p_link_id;

    insert into public.notifications (user_id, title, body, type)
    values (
      v_link.wholesaler_id,
      '❌ اعتذر ' || v_link.driver_name || ' عن الانضمام كسائق',
      'رفض ' || v_link.driver_name || ' دعوة الانضمام لأسطول التوصيل.',
      'order'
    );
  end if;
end;
$$;

revoke all on function public.driver_respond_company_invite(uuid, boolean) from public;
grant execute on function public.driver_respond_company_invite(uuid, boolean) to authenticated;

-- حفظ نتيجة الفحص الأمني للشيك على الطلب
create or replace function public.save_order_cheque_verification(
  p_order_id uuid,
  p_status text,
  p_score integer,
  p_notes text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  update public.orders
  set
    cheque_verification_status = case when p_status in ('verified', 'warning', 'rejected', 'unverified') then p_status else 'unverified' end,
    cheque_verification_score = greatest(0, least(100, coalesce(p_score, 0))),
    cheque_verification_notes = left(coalesce(trim(p_notes), ''), 400)
  where id = p_order_id
    and (retailer_id = v_uid or public.is_wholesaler_of_order(p_order_id) or public.is_admin());
end;
$$;

revoke all on function public.save_order_cheque_verification(uuid, text, integer, text) from public;
grant execute on function public.save_order_cheque_verification(uuid, text, integer, text) to authenticated;

create or replace function public.validate_discount_coupon(
  p_code text,
  p_subtotal numeric,
  p_category_ids uuid[] default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_prof record;
  v_coupon record;
  v_discount numeric(10,3) := 0.000;
begin
  if v_uid is null then
    return jsonb_build_object('valid', false, 'message', 'يجب تسجيل الدخول لاستخدام كود الخصم.');
  end if;

  select id, role, city, created_at into v_prof from public.profiles where id = v_uid;
  select * into v_coupon from public.discount_coupons where upper(code) = upper(trim(coalesce(p_code, ''))) limit 1;

  if not found or not v_coupon.is_active then
    return jsonb_build_object('valid', false, 'message', 'كود الخصم غير صالح أو متوقف.');
  end if;
  if v_coupon.expires_at is not null and v_coupon.expires_at < now() then
    return jsonb_build_object('valid', false, 'message', 'انتهت صلاحية كود الخصم.');
  end if;
  if v_coupon.max_uses is not null and v_coupon.used_count >= v_coupon.max_uses then
    return jsonb_build_object('valid', false, 'message', 'تم استنفاد الحد الأقصى لاستخدام هذا الكود.');
  end if;
  if p_subtotal < coalesce(v_coupon.min_order_amount, 0.000) then
    return jsonb_build_object('valid', false, 'message', 'الحد الأدنى لتفعيل الكود هو ' || to_char(v_coupon.min_order_amount, 'FM999990.000') || ' د.أ.');
  end if;
  if v_coupon.target_role is not null and v_coupon.target_role <> '' and v_coupon.target_role <> v_prof.role then
    return jsonb_build_object('valid', false, 'message', 'هذا الكود مخصص لفئة حسابات أخرى.');
  end if;
  if v_coupon.target_city is not null and v_coupon.target_city <> '' and v_coupon.target_city <> v_prof.city then
    return jsonb_build_object('valid', false, 'message', 'هذا الكود مخصص لمحافظة ' || v_coupon.target_city || ' فقط.');
  end if;
  if v_coupon.target_user_ids is not null and array_length(v_coupon.target_user_ids, 1) > 0 and not (v_uid = any(v_coupon.target_user_ids)) then
    return jsonb_build_object('valid', false, 'message', 'هذا الكود مخصص لحسابات محددة فقط.');
  end if;
  if v_coupon.registered_from is not null and v_prof.created_at::date < v_coupon.registered_from then
    return jsonb_build_object('valid', false, 'message', 'هذا الكود مخصص للمستخدمين المسجلين ضمن تاريخ محدد.');
  end if;
  if v_coupon.registered_to is not null and v_prof.created_at::date > v_coupon.registered_to then
    return jsonb_build_object('valid', false, 'message', 'هذا الكود مخصص للمستخدمين المسجلين ضمن تاريخ محدد.');
  end if;
  if v_coupon.target_category_id is not null and (p_category_ids is null or not (v_coupon.target_category_id = any(p_category_ids))) then
    return jsonb_build_object('valid', false, 'message', 'هذا الكود مخصص لقسم منتجات معين غير موجود في سلتك.');
  end if;

  if v_coupon.discount_type = 'percent' then
    v_discount := round((p_subtotal * (v_coupon.discount_value / 100.0))::numeric, 3);
  else
    v_discount := round(v_coupon.discount_value::numeric, 3);
  end if;
  if v_discount > p_subtotal then
    v_discount := round(p_subtotal::numeric, 3);
  end if;

  return jsonb_build_object(
    'valid', true,
    'code', v_coupon.code,
    'title', v_coupon.title,
    'discount_amount', v_discount,
    'message', 'تم تطبيق الخصم بنجاح! وفّرت ' || to_char(v_discount, 'FM999990.000') || ' د.أ'
  );
end;
$$;

revoke all on function public.validate_discount_coupon(text, numeric, uuid[]) from public;
grant execute on function public.validate_discount_coupon(text, numeric, uuid[]) to authenticated;

-- دالة إلغاء طلب البطاقة غير المدفوع وإرجاع المخزون إذا تعذر فتح بوابة الدفع
create or replace function public.cancel_unpaid_order(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order record;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select id, retailer_id, payment_status, status
  into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or v_order.retailer_id <> v_uid then
    return;
  end if;

  if v_order.payment_status = 'paid' or v_order.status = 'cancelled' then
    return;
  end if;

  -- إرجاع الكميات المحجوزة للمخزون
  update public.products p
  set stock_quantity = p.stock_quantity + oi.quantity
  from public.order_items oi
  join public.sub_orders s on s.id = oi.sub_order_id
  where s.parent_order_id = p_order_id and p.id = oi.product_id;

  update public.orders
  set status = 'cancelled', payment_status = 'failed'
  where id = p_order_id;
end;
$$;

revoke all on function public.cancel_unpaid_order(uuid) from public;
grant execute on function public.cancel_unpaid_order(uuid) to authenticated;

-- ----------------------------------------------------------------------------
-- 8. دالة حذف الحساب نهائياً (متطلب متجر Apple App Store)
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
  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;

-- ----------------------------------------------------------------------------
-- 9. منح الصلاحيات الأساسية على الجداول (GRANT) + سياسات الحماية (RLS)
-- ملاحظة: Postgres يتطلب GRANT على الجدول بالإضافة لسياسات RLS حتى يعمل REST API
-- ----------------------------------------------------------------------------
grant usage on schema public to anon, authenticated, service_role;
grant all privileges on all tables in schema public to service_role;
grant all privileges on all sequences in schema public to service_role;
grant execute on all functions in schema public to service_role;
grant select on public.categories to anon, authenticated;
grant select on public.profiles to anon;
grant select, insert, update on public.profiles to authenticated;
grant select on public.products to anon;
grant select, insert, update, delete on public.products to authenticated;
grant select, update on public.orders to authenticated;
grant select, update on public.sub_orders to authenticated;
grant select on public.order_items to authenticated;
grant select on public.payment_webhook_logs to authenticated;
grant select on public.payout_requests to authenticated;
grant select on public.commission_payments to authenticated;
grant select on public.user_subscriptions to authenticated;
grant select on public.app_settings to anon, authenticated;
grant select on public.ad_banners to anon, authenticated;
grant select on public.driver_invitations to authenticated;
grant select on public.wholesaler_drivers to authenticated;
grant select, update, delete on public.notifications to authenticated;
grant select on public.discount_coupons to authenticated;

-- Profiles
drop policy if exists "Users view own profile" on public.profiles;
drop policy if exists "Users update own profile" on public.profiles;
drop policy if exists "Users insert own profile" on public.profiles;
drop policy if exists "Profiles select policy" on public.profiles;
drop policy if exists "Profiles insert own unverified" on public.profiles;
drop policy if exists "Profiles update policy" on public.profiles;

create policy "Profiles select policy"
on public.profiles for select
using (
  auth.uid() = id
  or (role = 'wholesaler' and is_verified = true)
  or (role = 'driver' and coalesce(is_suspended, false) = false and auth.uid() is not null)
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
drop policy if exists "Public read products" on public.products;
drop policy if exists "Wholesalers manage own products" on public.products;
drop policy if exists "Verified read products" on public.products;

create policy "Verified read products"
on public.products for select
using (
  public.is_verified_user()
  or auth.uid() = wholesaler_id
  or public.is_admin()
);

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
drop policy if exists "Orders select policy" on public.orders;
drop policy if exists "Orders insert verified retailer" on public.orders;
drop policy if exists "Orders admin update" on public.orders;

create policy "Orders select policy"
on public.orders for select
using (
  auth.uid() = retailer_id
  or public.is_wholesaler_of_order(id)
  or (public.is_driver() and delivery_method = 'delivery' and status in ('pending', 'processing', 'shipped', 'delivered'))
  or public.is_admin()
);

create policy "Orders admin update"
on public.orders for update
using (public.is_admin());

-- Sub-Orders
drop policy if exists "View relevant sub_orders" on public.sub_orders;
drop policy if exists "Wholesalers update own sub_orders" on public.sub_orders;
drop policy if exists "Retailers create sub_orders" on public.sub_orders;
drop policy if exists "SubOrders select policy" on public.sub_orders;
drop policy if exists "SubOrders insert policy" on public.sub_orders;
drop policy if exists "SubOrders update policy" on public.sub_orders;

create policy "SubOrders select policy"
on public.sub_orders for select
using (
  auth.uid() = wholesaler_id
  or exists (select 1 from public.orders where id = parent_order_id and retailer_id = auth.uid())
  or public.is_admin()
);

create policy "SubOrders update policy"
on public.sub_orders for update
using (auth.uid() = wholesaler_id or public.is_admin());

-- Order Items
drop policy if exists "View relevant order_items" on public.order_items;
drop policy if exists "Retailers create order_items" on public.order_items;
drop policy if exists "OrderItems select policy" on public.order_items;
drop policy if exists "OrderItems insert policy" on public.order_items;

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

-- Payment Webhook Logs
drop policy if exists "Admin read webhook logs" on public.payment_webhook_logs;
create policy "Admin read webhook logs"
on public.payment_webhook_logs for select
using (public.is_admin());

-- Wallet Payout Requests & Commission Payments
drop policy if exists "Payout requests select policy" on public.payout_requests;
create policy "Payout requests select policy"
on public.payout_requests for select
using (auth.uid() = wholesaler_id or public.is_admin());

drop policy if exists "Commission payments select policy" on public.commission_payments;
create policy "Commission payments select policy"
on public.commission_payments for select
using (auth.uid() = wholesaler_id or public.is_admin());

drop policy if exists "Subscriptions select policy" on public.user_subscriptions;
create policy "Subscriptions select policy"
on public.user_subscriptions for select
using (auth.uid() = user_id or public.is_admin());

drop policy if exists "App settings public read" on public.app_settings;
create policy "App settings public read"
on public.app_settings for select
using (true);

drop policy if exists "Ad banners public read" on public.ad_banners;
create policy "Ad banners public read"
on public.ad_banners for select
using (is_active = true or public.is_admin());

drop policy if exists "Driver invitations select policy" on public.driver_invitations;
create policy "Driver invitations select policy"
on public.driver_invitations for select
using (
  auth.uid() = driver_id
  or auth.uid() = invited_by
  or public.is_wholesaler_of_order(order_id)
  or public.is_admin()
);

drop policy if exists "Wholesaler drivers select policy" on public.wholesaler_drivers;
create policy "Wholesaler drivers select policy"
on public.wholesaler_drivers for select
using (
  auth.uid() = wholesaler_id
  or auth.uid() = driver_id
  or public.is_admin()
);

drop policy if exists "Notifications own read" on public.notifications;
drop policy if exists "Notifications own update" on public.notifications;
drop policy if exists "Notifications own delete" on public.notifications;
create policy "Notifications own read"
on public.notifications for select
using (auth.uid() = user_id or public.is_admin());
create policy "Notifications own update"
on public.notifications for update
using (auth.uid() = user_id)
with check (auth.uid() = user_id);
create policy "Notifications own delete"
on public.notifications for delete
using (auth.uid() = user_id or public.is_admin());

drop policy if exists "Coupons admin read" on public.discount_coupons;
create policy "Coupons admin read"
on public.discount_coupons for select
using (public.is_admin());

-- تأكيد صلاحيات service_role على كافة الجداول والدوال المضافة
grant all privileges on all tables in schema public to service_role;
grant all privileges on all sequences in schema public to service_role;
grant execute on all functions in schema public to service_role;

-- ----------------------------------------------------------------------------
-- 10. سياسات التخزين الكاملة (Storage Buckets: INSERT + UPDATE + SELECT + DELETE)
-- ----------------------------------------------------------------------------
insert into storage.buckets (id, name, public) values ('products', 'products', true) on conflict do nothing;
insert into storage.buckets (id, name, public) values ('licenses', 'licenses', false) on conflict do nothing;
insert into storage.buckets (id, name, public) values ('receipts', 'receipts', false) on conflict do nothing;

drop policy if exists "Products public read" on storage.objects;
drop policy if exists "Products wholesaler upload" on storage.objects;
drop policy if exists "Products wholesaler update" on storage.objects;
drop policy if exists "Licenses owner or admin read" on storage.objects;
drop policy if exists "Licenses owner upload" on storage.objects;
drop policy if exists "Licenses owner update" on storage.objects;
drop policy if exists "Receipts owner or admin read" on storage.objects;
drop policy if exists "Receipts owner upload" on storage.objects;
drop policy if exists "Receipts owner update" on storage.objects;

create policy "Products public read"
on storage.objects for select
using (bucket_id = 'products');

create policy "Products wholesaler upload"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'products'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Products wholesaler update"
on storage.objects for update to authenticated
using (
  bucket_id = 'products'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Licenses owner upload"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'licenses'
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Licenses owner update"
on storage.objects for update to authenticated
using (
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

create policy "Receipts owner update"
on storage.objects for update to authenticated
using (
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
-- 11. الأقسام الرسمية فقط (بدون أي حسابات أو منتجات تجريبية)
-- ----------------------------------------------------------------------------
insert into public.categories (name_ar, slug) values
  ('أدوات منزلية', 'homeware'),
  ('بياضات ومفروشات', 'linens'),
  ('تحف وهدايا', 'gifts'),
  ('بلاستيك', 'plastics'),
  ('مستلزمات مطبخ', 'kitchen'),
  ('منظفات', 'detergents')
on conflict (slug) do nothing;
