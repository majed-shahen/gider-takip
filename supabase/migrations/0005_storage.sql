-- 0005_storage.sql
-- Private "receipts" bucket for receipt photos (decision 6).
-- File path: {user_id}/{receipt_id}.jpg — the first folder is the owner's id,
-- and every policy below checks it. Safe to run more than once.

begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'receipts',
  'receipts',
  false,                                    -- private: no public URLs
  5242880,                                  -- 5 MB per photo
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

-- storage.foldername('abc/def.jpg') returns {abc}, so [1] is the owner's id.

drop policy if exists "receipts bucket: owner reads" on storage.objects;
create policy "receipts bucket: owner reads" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "receipts bucket: owner uploads" on storage.objects;
create policy "receipts bucket: owner uploads" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "receipts bucket: owner replaces" on storage.objects;
create policy "receipts bucket: owner replaces" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "receipts bucket: owner deletes" on storage.objects;
create policy "receipts bucket: owner deletes" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

commit;
