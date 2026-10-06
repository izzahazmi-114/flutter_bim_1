-- Friend Duel with other games: Memory Match and Speed Run besides the quiz.
-- duels.questions holds the game's content so both phones play exactly the
-- same thing:
--   quiz:     [{"answer": "alphabet:A", "options": [...]}, ...]
--   memory:   [{"sign": "alphabet:A", "picture": true}, ...]   (card order)
--   speedrun: [{"word": "MAKAN", "meaning": "Eat"}, ...]       (word order)
-- duel_players.score is the main number (quiz/speedrun points, memory moves);
-- stats holds extras such as words read or top speed.
-- Run once in Supabase → SQL Editor (as postgres), after 011_duels.sql.

alter table public.duels
  add column game text not null default 'quiz' check (game in ('quiz', 'memory', 'speedrun'));

alter table public.duel_players add column stats jsonb;

-- create_duel gets a game; the old 4-argument version is replaced.
drop function public.create_duel(text, jsonb, text, text);

create or replace function public.create_duel(
  p_category text, p_questions jsonb, p_name text, p_avatar text, p_game text default 'quiz'
)
returns table (id uuid, code text)
language plpgsql security definer set search_path = public as $$
#variable_conflict use_column
declare
  v_code text;
  v_id uuid;
  v_chars constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; -- no 0/O, 1/I/L
begin
  if auth.uid() is null then raise exception 'Log in to create a duel'; end if;
  loop
    v_code := '';
    for i in 1..6 loop
      v_code := v_code || substr(v_chars, 1 + floor(random() * length(v_chars))::int, 1);
    end loop;
    exit when not exists (select 1 from public.duels d where d.code = v_code);
  end loop;
  insert into public.duels (code, category, questions, created_by, game)
    values (v_code, p_category, p_questions, auth.uid(), p_game)
    returning duels.id into v_id;
  insert into public.duel_players (duel_id, user_id, name, avatar_url)
    values (v_id, auth.uid(), left(p_name, 40), p_avatar);
  return query select v_id, v_code;
end $$;

grant execute on function public.create_duel(text, jsonb, text, text, text) to authenticated;
grant update (stats) on public.duel_players to authenticated;
