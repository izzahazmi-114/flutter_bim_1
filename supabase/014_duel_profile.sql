-- When a player changes their profile picture (or name), update it in all
-- their duels, so friends see the new one (the old picture file is deleted).
-- A function, because players may otherwise only save their score once.
-- Run once in Supabase → SQL Editor (as postgres), after 011_duels.sql.
create or replace function public.update_my_duel_profile(p_name text, p_avatar text)
returns void
language sql security definer set search_path = public as $$
  update public.duel_players
     set name = left(p_name, 40), avatar_url = p_avatar
   where user_id = auth.uid();
$$;

grant execute on function public.update_my_duel_profile(text, text) to authenticated;
