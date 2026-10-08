-- Co-op Duel: two friends team up instead of competing. Each plays one
-- minute, signing to the camera; their counts add up toward a team goal.
--   coop: [{"sign": "alphabet:K"}, ...]   (the signs to make, in order)
-- duel_players.score is the signs made; stats holds {"skips": n}.
-- Joining, the two-player limit and saving results work as for other duels.
-- Run once in Supabase → SQL Editor (as postgres), after 013_duel_true_false.sql.
alter table public.duels drop constraint duels_game_check;
alter table public.duels
  add constraint duels_game_check check (game in ('quiz', 'memory', 'speedrun', 'truefalse', 'coop'));
