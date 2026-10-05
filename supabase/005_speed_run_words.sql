-- Words for the fingerspelling Speed Run, managed from Admin → Speed Run words.
-- Difficulty comes from the word itself (length, and J/Z which need motion).
-- Run once in Supabase → SQL Editor.
create table public.speed_run_words (
  id         uuid primary key default gen_random_uuid(),
  word       text not null unique check (word ~ '^[A-Z]{2,15}$'),
  meaning    text,                             -- shown after answering, e.g. 'Eat'
  published  boolean not null default true,    -- drafts are hidden from players
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger speed_run_words_touch before update on public.speed_run_words
  for each row execute function public.touch_updated_at();

alter table public.speed_run_words enable row level security;

create policy "read published speed run words" on public.speed_run_words for select
  using (published or public.is_admin());
create policy "admin speed run words" on public.speed_run_words for all
  using (public.is_admin()) with check (public.is_admin());

grant select on public.speed_run_words to anon, authenticated;
grant insert, update, delete on public.speed_run_words to authenticated;

-- Starter list (same as the offline fallback in lib/services/speed_run_words.dart).
insert into public.speed_run_words (word, meaning) values
  ('API', 'Fire'),
  ('IBU', 'Mother'),
  ('AYAH', 'Father'),
  ('MATA', 'Eye'),
  ('KAKI', 'Leg'),
  ('NASI', 'Rice'),
  ('AIR', 'Water'),
  ('BUKU', 'Book'),
  ('ROTI', 'Bread'),
  ('SUSU', 'Milk'),
  ('TEH', 'Tea'),
  ('BOLA', 'Ball'),
  ('ALI', 'Name'),
  ('AMIN', 'Name'),
  ('IPOH', 'City'),
  ('SAYA', 'I / me'),
  ('KITA', 'We'),
  ('BUKA', 'Open'),
  ('MAAF', 'Sorry'),
  ('PAGI', 'Morning'),
  ('GURU', 'Teacher'),
  ('AWAK', 'You'),
  ('ADIK', 'Younger sibling'),
  ('BAS', 'Bus'),
  ('SAAT', 'Second'),
  ('RUMAH', 'House'),
  ('MAKAN', 'Eat'),
  ('MINUM', 'Drink'),
  ('MALAM', 'Night'),
  ('SIANG', 'Daytime'),
  ('KAWAN', 'Friend'),
  ('PASAR', 'Market'),
  ('PANAS', 'Hot'),
  ('KEDAH', 'State'),
  ('SABAH', 'State'),
  ('PERAK', 'State'),
  ('KASIH', 'Love'),
  ('TOLONG', 'Help'),
  ('KERETA', 'Car'),
  ('NURUL', 'Name'),
  ('FARHAN', 'Name'),
  ('BAHASA', 'Language'),
  ('KUCING', 'Cat'),
  ('TIDUR', 'Sleep'),
  ('SEKOLAH', 'School'),
  ('KELUARGA', 'Family'),
  ('MELAKA', 'State'),
  ('PENANG', 'State'),
  ('TERIMA', 'Receive'),
  ('SELAMAT', 'Safe / greetings'),
  ('MALAYSIA', 'Country'),
  ('ISYARAT', 'Sign'),
  ('KUANTAN', 'City'),
  ('AISYAH', 'Name'),
  ('HAFIZ', 'Name'),
  ('JOHOR', 'State'),
  ('ZAKI', 'Name'),
  ('HUJAN', 'Rain'),
  ('SEJUK', 'Cold'),
  ('PUTRAJAYA', 'City'),
  ('KELANTAN', 'State'),
  ('SARAWAK', 'State'),
  ('TERENGGANU', 'State'),
  ('PERPUSTAKAAN', 'Library')
on conflict (word) do nothing;
