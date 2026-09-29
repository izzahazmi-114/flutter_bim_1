-- Hand-landmark samples recorded in the app (Profile → Admin → Record samples)
-- for training the recognition models. Run once in Supabase → SQL Editor,
-- after schema.sql.
--
-- Landmarks are stored exactly like ml/data/processed/landmarks.csv: 21 points
-- as [x0, y0, z0, x1, ...], x/y normalised to the upright, un-mirrored camera
-- image. ml/scripts/fetch_app_samples.py downloads them for train.py.

create table public.training_samples (
  id          bigint generated always as identity primary key,
  category    text not null references public.categories(key),
  label       text not null,                  -- must match signs.label
  signer      text,                           -- who performed the sign
  width       real not null,                  -- camera image size
  height      real not null,
  handedness  text,
  score       real,
  landmarks   real[] not null check (array_length(landmarks, 1) = 63),
  created_by  uuid default auth.uid() references auth.users(id) on delete set null,
  created_at  timestamptz not null default now()
);

create index training_samples_label_idx on public.training_samples (category, label);

-- Admins only: regular app users can neither read nor write samples.
alter table public.training_samples enable row level security;
create policy "admin training samples" on public.training_samples for all
  using (public.is_admin()) with check (public.is_admin());

grant select, insert, delete on public.training_samples to authenticated;
