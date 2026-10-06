-- Leaderboard: each logged-in learner's name and XP, written by the app
-- (ProgressSync) whenever their progress is saved. Everyone can read it.
-- "This week" shows rows whose week_start is the current Monday, so the
-- weekly board resets by itself; total_xp is the all-time board.
-- Run once in Supabase → SQL Editor (start with `reset role;`).
create table public.leaderboard (
  user_id    uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  name       text not null check (char_length(name) between 1 and 40),
  week_start date not null,
  week_xp    int  not null default 0 check (week_xp between 0 and 100000),
  total_xp   int  not null default 0 check (total_xp between 0 and 10000000),
  updated_at timestamptz not null default now()
);

create index leaderboard_week_idx  on public.leaderboard (week_start, week_xp desc);
create index leaderboard_total_idx on public.leaderboard (total_xp desc);

create trigger leaderboard_touch before update on public.leaderboard
  for each row execute function public.touch_updated_at();

alter table public.leaderboard enable row level security;

create policy "read leaderboard" on public.leaderboard for select using (true);
create policy "insert own leaderboard row" on public.leaderboard for insert
  with check (user_id = auth.uid());
create policy "update own leaderboard row" on public.leaderboard for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());

grant select on public.leaderboard to anon, authenticated;
grant insert, update on public.leaderboard to authenticated;
