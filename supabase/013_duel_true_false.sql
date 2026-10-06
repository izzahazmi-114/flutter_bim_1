-- Friend Duel: allow True or False duels.
--   truefalse: [{"sign": "word:MAKAN", "shown": "word:MINUM"}, ...]  (card order)
-- Run once in Supabase → SQL Editor (as postgres), after 012_duel_games.sql.
alter table public.duels drop constraint duels_game_check;
alter table public.duels
  add constraint duels_game_check check (game in ('quiz', 'memory', 'speedrun', 'truefalse'));
