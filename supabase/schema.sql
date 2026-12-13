-- Daktarbari - ডাক্তারবাড়ী | Supabase schema (Phase 2)
-- Run in Supabase SQL Editor after creating the project.
-- Backend choice: Supabase (Postgres + Auth + Storage + RLS), free tier to start.
-- Later, if users grow: move to own VPS (Postgres) — schema stays portable.

create extension if not exists pgcrypto;

-- ---------- Profiles (patients / staff) ----------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  phone text not null unique,
  address text,
  role text not null default 'patient' check (role in ('patient','admin','pharmacist','doctor')),
  created_at timestamptz not null default now()
);

-- ---------- Medicines (E-Pharmacy catalogue) ----------
create table public.medicines (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  generic text,
  company text,
  pack_size text,
  price_bdt numeric(10,2) not null check (price_bdt >= 0),
  stock int not null default 0,
  requires_prescription boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

-- ---------- Orders ----------
create table public.orders (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid references public.profiles(id),
  customer_name text not null,
  customer_phone text not null,
  delivery_address text not null,
  status text not null default 'pending'
    check (status in ('pending','confirmed','preparing','delivered','cancelled')),
  total_bdt numeric(10,2) not null default 0,
  delivery_charge_bdt numeric(10,2) not null default 0,
  note text,
  created_at timestamptz not null default now()
);

create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  medicine_id uuid references public.medicines(id),
  medicine_name text not null,          -- snapshot at order time
  unit_price_bdt numeric(10,2) not null,
  quantity int not null check (quantity > 0)
);

-- ---------- Prescriptions ----------
-- Photo goes to Supabase Storage bucket 'prescriptions' (private).
-- Flow: upload -> pharmacist verifies -> price quoted -> patient confirms -> order created.
create table public.prescriptions (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid references public.profiles(id),
  customer_name text not null,
  customer_phone text not null,
  address text,
  image_path text,                       -- storage path, e.g. prescriptions/<uuid>.jpg
  status text not null default 'pending'
    check (status in ('pending','verified','quoted','confirmed','rejected')),
  quoted_total_bdt numeric(10,2),
  order_id uuid references public.orders(id),
  created_at timestamptz not null default now()
);

-- ---------- Doctors ----------
create table public.doctors (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  department text not null,              -- মেডিসিন / দাঁত / হোমিও / শিশু / গাইনি ...
  qualification text,
  chamber_time text,                     -- e.g. 'শনি-বৃহঃ সন্ধ্যা ৬টা-৯টা'
  visit_fee_bdt numeric(10,2),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

-- ---------- Appointments ----------
create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid references public.profiles(id),
  doctor_id uuid references public.doctors(id),
  department text not null,
  patient_name text not null,
  patient_phone text not null,
  preferred_date date,
  preferred_time text,                   -- সকাল / দুপুর / বিকাল / সন্ধ্যা
  serial_no int,
  status text not null default 'pending'
    check (status in ('pending','confirmed','done','cancelled')),
  created_at timestamptz not null default now()
);

-- ---------- Generic service requests ----------
-- দাঁতের ডাক্তার, হোমিও, পরীক্ষা-নিরীক্ষা, হোম সার্ভিস, এম্বুলেন্স, ফ্রী পরামর্শ
create table public.service_requests (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid references public.profiles(id),
  service_type text not null
    check (service_type in ('dental','homeo','lab_test','home_service','ambulance','free_advice')),
  customer_name text not null,
  customer_phone text not null,
  details text,
  status text not null default 'pending'
    check (status in ('pending','contacted','done','cancelled')),
  created_at timestamptz not null default now()
);

-- ---------- Row Level Security ----------
alter table public.profiles enable row level security;
alter table public.medicines enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.prescriptions enable row level security;
alter table public.doctors enable row level security;
alter table public.appointments enable row level security;
alter table public.service_requests enable row level security;

-- Public catalogue read (medicines + doctors)
create policy "medicines public read" on public.medicines
  for select using (is_active = true);
create policy "doctors public read" on public.doctors
  for select using (is_active = true);

-- Patients manage only their own rows
create policy "own profile" on public.profiles
  for all using (auth.uid() = id) with check (auth.uid() = id);
create policy "own orders" on public.orders
  for all using (auth.uid() = patient_id) with check (auth.uid() = patient_id);
create policy "own order items" on public.order_items
  for all using (exists (select 1 from public.orders o where o.id = order_id and o.patient_id = auth.uid()))
  with check (exists (select 1 from public.orders o where o.id = order_id and o.patient_id = auth.uid()));
create policy "own prescriptions" on public.prescriptions
  for all using (auth.uid() = patient_id) with check (auth.uid() = patient_id);
create policy "own appointments" on public.appointments
  for all using (auth.uid() = patient_id) with check (auth.uid() = patient_id);
create policy "own service requests" on public.service_requests
  for all using (auth.uid() = patient_id) with check (auth.uid() = patient_id);

-- NOTE (admin): staff access via a separate policy checking profiles.role in
-- ('admin','pharmacist'), or use the service-role key ONLY on a trusted server.
-- Never ship the service-role key inside the app.
-- Storage: create private bucket 'prescriptions'; policy: owner read/write own folder.
