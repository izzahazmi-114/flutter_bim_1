-- Lets a user delete their own account from the app (Profile → Delete
-- account), as app stores require. Deleting the auth user also removes, via
-- "on delete cascade": user_progress, leaderboard row, duels they created,
-- their duel_players rows and an admins row. Training samples they recorded
-- stay, without their name (created_by is set to null).
-- The app deletes the user's profile pictures (storage) before calling this.
-- Run once in Supabase → SQL Editor (as postgres).
create or replace function public.delete_my_account()
returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Not logged in'; end if;
  delete from auth.users where id = auth.uid();
end $$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
