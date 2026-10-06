-- Learner accounts: each signed-in user's progress (favorites, learned signs,
-- history, scores, streak days, stats, badges), one row per user.
-- `data` has the same shape as UserData.toJson() in lib/services/user_data.dart.
-- Run once in Supabase → SQL Editor.
create table public.user_progress (
  user_id    uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  data       jsonb not null default '{}',
  updated_at timestamptz not null default now()
);

create trigger user_progress_touch before update on public.user_progress
  for each row execute function public.touch_updated_at();

alter table public.user_progress enable row level security;

-- Users can only see and change their own row.
create policy "read own progress" on public.user_progress for select
  using (user_id = auth.uid());
create policy "insert own progress" on public.user_progress for insert
  with check (user_id = auth.uid());
create policy "update own progress" on public.user_progress for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());

grant select, insert, update on public.user_progress to authenticated;
