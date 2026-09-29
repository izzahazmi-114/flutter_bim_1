-- BIM Sign: dictionary content managed from the admin panel.
-- Run once in Supabase → SQL Editor. Then run seed.sql.

-- ---------------------------------------------------------------------------
-- Categories. `key` must match SignMode in lib/models/sign_mode.dart, because
-- each category has its own recognition model (ml/models/<key>/).
-- ---------------------------------------------------------------------------
create table public.categories (
  key         text primary key,               -- 'alphabet' | 'number' | 'word'
  title       text not null,
  sort_order  int  not null default 0
);

-- ---------------------------------------------------------------------------
-- Signs (one row per dictionary entry, same fields as assets/signs/signs.json).
-- ---------------------------------------------------------------------------
create table public.signs (
  id           uuid primary key default gen_random_uuid(),
  category     text not null references public.categories(key),
  label        text not null,                 -- model class label, e.g. 'A', '3', 'MAKAN'
  malay        text not null,
  english      text not null,
  -- 'assets/...'  = image bundled in the app
  -- anything else = path inside the 'sign-images' storage bucket
  image_path   text not null,
  description  text,                          -- optional how-to text for lessons
  sort_order   int  not null default 0,
  -- Only published signs are visible in the app, so admins can prepare drafts.
  published    boolean not null default true,
  -- True once the category's model has been retrained with this label.
  -- New words start false: shown in Dictionary/Learn, not expected from the camera.
  recognizable boolean not null default false,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (category, label)                    -- same as Sign.key in the app
);

create index signs_category_idx on public.signs (category, sort_order);

create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

create trigger signs_touch before update on public.signs
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Model versions (for later: download retrained models without an app update).
-- ---------------------------------------------------------------------------
create table public.model_versions (
  id           uuid primary key default gen_random_uuid(),
  category     text not null references public.categories(key),
  version      int  not null,
  model_path   text not null,                 -- in the 'models' storage bucket
  labels_path  text not null,
  active       boolean not null default false,
  created_at   timestamptz not null default now(),
  unique (category, version)
);

-- Only one active model per category.
create unique index model_versions_one_active
  on public.model_versions (category) where active;

-- ---------------------------------------------------------------------------
-- Admins: add a user's id here to let them edit content.
--   insert into public.admins (user_id) values ('<auth user uuid>');
-- ---------------------------------------------------------------------------
create table public.admins (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

-- ---------------------------------------------------------------------------
-- Row level security: everyone can read, only admins can write.
-- ---------------------------------------------------------------------------
alter table public.categories     enable row level security;
alter table public.signs          enable row level security;
alter table public.model_versions enable row level security;
alter table public.admins         enable row level security;

create policy "read categories" on public.categories for select using (true);
create policy "admin categories" on public.categories for all
  using (public.is_admin()) with check (public.is_admin());

create policy "read published signs" on public.signs for select
  using (published or public.is_admin());
create policy "admin signs" on public.signs for all
  using (public.is_admin()) with check (public.is_admin());

create policy "read active models" on public.model_versions for select
  using (active or public.is_admin());
create policy "admin models" on public.model_versions for all
  using (public.is_admin()) with check (public.is_admin());

create policy "admins see themselves" on public.admins for select
  using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- Data API access (needed when "Automatically expose new tables" is off).
-- RLS above still decides which rows each user can read or change.
-- ---------------------------------------------------------------------------
grant usage on schema public to anon, authenticated;
grant select on public.categories, public.signs, public.model_versions to anon, authenticated;
grant insert, update, delete on public.categories, public.signs, public.model_versions to authenticated;
grant select on public.admins to authenticated;
grant execute on function public.is_admin() to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Storage: public sign images, admin-only uploads. Models bucket likewise.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public) values
  ('sign-images', 'sign-images', true),
  ('models', 'models', true)
on conflict (id) do nothing;

create policy "admin upload sign content" on storage.objects for insert
  with check (bucket_id in ('sign-images', 'models') and public.is_admin());
create policy "admin update sign content" on storage.objects for update
  using (bucket_id in ('sign-images', 'models') and public.is_admin());
create policy "admin delete sign content" on storage.objects for delete
  using (bucket_id in ('sign-images', 'models') and public.is_admin());
