-- Lets admins list/read sign files through the API, which Storage needs to
-- delete or replace a picture (Manage signs → edit/delete). Public URLs for
-- app users keep working without this. Run once in Supabase → SQL Editor.
create policy "admin read sign content" on storage.objects for select
  using (bucket_id in ('sign-images', 'models') and public.is_admin());
