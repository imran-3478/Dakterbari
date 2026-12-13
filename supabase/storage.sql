-- Run once in Supabase SQL Editor: prescription photo bucket + guest upload/read
insert into storage.buckets (id, name, public) values ('prescriptions','prescriptions', true)
on conflict (id) do update set public = true;
create policy "guest upload prescriptions" on storage.objects
  for insert to anon with check (bucket_id = 'prescriptions');
create policy "public read prescriptions" on storage.objects
  for select to anon using (bucket_id = 'prescriptions');
