-- Topics group words inside a category (e.g. Time, People, Place) for the
-- Word lesson. Free text set by an admin; null = "Other".
-- Run once in Supabase → SQL Editor.
alter table public.signs add column topic text;
