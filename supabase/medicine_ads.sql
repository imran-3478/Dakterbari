-- Daktarbari medicine availability ads (owner posts from app with PIN)
create table if not exists public.medicine_ads (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  details text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.medicine_ads enable row level security;
drop policy if exists "ads public read" on public.medicine_ads;
create policy "ads public read" on public.medicine_ads
  for select using (is_active = true);

create table if not exists public.owner_pin (
  id int primary key check (id = 1),
  pin_hash text not null
);
alter table public.owner_pin enable row level security;
-- no policies: anon/authenticated cannot read or write the PIN hash
insert into public.owner_pin (id, pin_hash)
values (1, encode(sha256('4349'::bytea), 'hex'))
on conflict (id) do update set pin_hash = excluded.pin_hash;

create or replace function public.post_medicine_ad(p_pin text, p_title text, p_details text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if encode(sha256(p_pin::bytea), 'hex') <> (select pin_hash from public.owner_pin where id = 1) then
    return false;
  end if;
  insert into public.medicine_ads (title, details)
  values (left(p_title, 200), left(coalesce(p_details, ''), 1000));
  return true;
end;
$$;
grant execute on function public.post_medicine_ad(text, text, text) to anon, authenticated;
