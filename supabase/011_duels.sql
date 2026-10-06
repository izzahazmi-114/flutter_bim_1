-- Friend Duel: one player creates a duel (10 questions + a 6-letter code),
-- a friend joins with the code, both play the same questions, best score wins.
-- Only the two players can see a duel. Creating and joining go through the
-- functions below, so a code can't be guessed by listing the table.
-- Run once in Supabase → SQL Editor (as postgres).

create table public.duels (
  id         uuid primary key default gen_random_uuid(),
  code       text not null unique check (code ~ '^[A-Z0-9]{6}$'),
  category   text not null check (category in ('alphabet', 'number', 'word')),
  -- [{"answer": "alphabet:A", "options": ["alphabet:A", "alphabet:R", ...]}, ...]
  questions  jsonb not null,
  created_by uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  -- A friend can join until then; results stay afterwards.
  expires_at timestamptz not null default now() + interval '7 days'
);

create table public.duel_players (
  duel_id     uuid not null references public.duels(id) on delete cascade,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name        text not null check (char_length(name) between 1 and 40),
  avatar_url  text,
  score       int check (score between 0 and 10000),
  correct     int check (correct between 0 and 100),
  time_ms     int check (time_ms >= 0),
  -- Per question: chosen key (or null if time ran out) and points.
  answers     jsonb,
  joined_at   timestamptz not null default now(),
  finished_at timestamptz,
  primary key (duel_id, user_id)
);

create index duel_players_user_idx on public.duel_players (user_id, joined_at desc);

-- Is the current user a player in this duel? (security definer, so the
-- policies below can use it without checking themselves recursively)
create or replace function public.is_duel_player(p_duel uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.duel_players where duel_id = p_duel and user_id = auth.uid());
$$;

alter table public.duels        enable row level security;
alter table public.duel_players enable row level security;

create policy "players see their duels" on public.duels for select
  using (created_by = auth.uid() or public.is_duel_player(id));

create policy "players see each other" on public.duel_players for select
  using (public.is_duel_player(duel_id));

-- Each player saves their own result once.
create policy "save own result" on public.duel_players for update
  using (user_id = auth.uid() and finished_at is null)
  with check (user_id = auth.uid());

-- New duel with a fresh code; the creator is the first player.
create or replace function public.create_duel(p_category text, p_questions jsonb, p_name text, p_avatar text)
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
  insert into public.duels (code, category, questions, created_by)
    values (v_code, p_category, p_questions, auth.uid())
    returning duels.id into v_id;
  insert into public.duel_players (duel_id, user_id, name, avatar_url)
    values (v_id, auth.uid(), left(p_name, 40), p_avatar);
  return query select v_id, v_code;
end $$;

-- Join a friend's duel by code. Returns the duel id. At most two players.
create or replace function public.join_duel(p_code text, p_name text, p_avatar text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_duel public.duels;
begin
  if auth.uid() is null then raise exception 'Log in to join a duel'; end if;
  select * into v_duel from public.duels where code = upper(trim(p_code));
  if v_duel.id is null then raise exception 'No duel with that code'; end if;
  if exists (select 1 from public.duel_players where duel_id = v_duel.id and user_id = auth.uid()) then
    return v_duel.id; -- already in it
  end if;
  if v_duel.expires_at < now() then raise exception 'This duel has expired'; end if;
  if (select count(*) from public.duel_players where duel_id = v_duel.id) >= 2 then
    raise exception 'This duel already has two players';
  end if;
  insert into public.duel_players (duel_id, user_id, name, avatar_url)
    values (v_duel.id, auth.uid(), left(p_name, 40), p_avatar);
  return v_duel.id;
end $$;

grant select on public.duels, public.duel_players to authenticated;
grant update (score, correct, time_ms, answers, finished_at) on public.duel_players to authenticated;
grant execute on function public.create_duel(text, jsonb, text, text) to authenticated;
grant execute on function public.join_duel(text, text, text) to authenticated;
grant execute on function public.is_duel_player(uuid) to authenticated;
