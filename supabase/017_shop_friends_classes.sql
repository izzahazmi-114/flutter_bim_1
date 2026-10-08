-- Friends, duel challenges and classrooms, plus a few public profile extras.
-- Run once in Supabase → SQL Editor, starting with `reset role;`
-- (after 009_leaderboard.sql, 010_avatars.sql and 011_duels.sql).
--
-- Who sees what:
--   - leaderboard: everyone (as before); now also the avatar frame bought in
--     the shop, the streak and how many signs a learner knows.
--   - friendships / duel_invites: only the two people involved.
--   - classes: the teacher and the class's students. Only the teacher can see
--     the students' progress (class_progress), and students are told so when
--     they join.
-- Changes go through the functions below (security definer), which check who
-- is asking, so codes can't be listed and rows can't be faked.

-- ---- Public profile extras ---------------------------------------------------

alter table public.leaderboard
  add column if not exists frame   text check (frame is null or char_length(frame) <= 20),
  add column if not exists streak  int not null default 0 check (streak between 0 and 100000),
  add column if not exists learned int not null default 0 check (learned between 0 and 100000);

-- A random 6-character code without look-alike characters (0/O, 1/I/L).
create or replace function public.random_code() returns text
language sql volatile as $$
  select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', 1 + floor(random() * 31)::int, 1), '')
  from generate_series(1, 6);
$$;

-- ---- Friends -------------------------------------------------------------------

create table public.friend_codes (
  user_id uuid primary key references auth.users(id) on delete cascade,
  code    text not null unique check (code ~ '^[A-Z0-9]{6}$')
);

-- One row per pair: who asked, who was asked, and whether it was accepted.
create table public.friendships (
  requester  uuid not null references auth.users(id) on delete cascade,
  addressee  uuid not null references auth.users(id) on delete cascade,
  status     text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);
create index friendships_addressee_idx on public.friendships (addressee);

alter table public.friend_codes enable row level security;
alter table public.friendships  enable row level security;

create policy "see own friend code" on public.friend_codes for select using (user_id = auth.uid());
create policy "see own friendships" on public.friendships for select
  using (requester = auth.uid() or addressee = auth.uid());

-- The user's friend code, made the first time it's asked for.
create or replace function public.my_friend_code() returns text
language plpgsql security definer set search_path = public as $$
declare
  v text;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  select code into v from friend_codes where user_id = auth.uid();
  while v is null loop
    begin
      insert into friend_codes (user_id, code) values (auth.uid(), random_code()) returning code into v;
    exception when unique_violation then
      -- The code was taken (try another), or another call just made ours.
      select code into v from friend_codes where user_id = auth.uid();
    end;
  end loop;
  return v;
end $$;

-- Asks the owner of [p_code] to be friends. If they had already asked us,
-- we become friends straight away. Returns 'sent' or 'accepted'.
create or replace function public.send_friend_request(p_code text) returns text
language plpgsql security definer set search_path = public as $$
declare
  v_other uuid;
  v_row friendships;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  select user_id into v_other from friend_codes where code = upper(trim(p_code));
  if v_other is null then raise exception 'No one has that friend code'; end if;
  if v_other = auth.uid() then raise exception 'That''s your own code'; end if;
  select * into v_row from friendships
    where (requester = auth.uid() and addressee = v_other) or (requester = v_other and addressee = auth.uid());
  if found then
    if v_row.status = 'accepted' then raise exception 'You''re already friends'; end if;
    if v_row.requester = v_other then
      update friendships set status = 'accepted' where requester = v_other and addressee = auth.uid();
      return 'accepted';
    end if;
    return 'sent';
  end if;
  if (select count(*) from friendships where requester = auth.uid() or addressee = auth.uid()) >= 200 then
    raise exception 'Your friend list is full';
  end if;
  insert into friendships (requester, addressee) values (auth.uid(), v_other);
  return 'sent';
end $$;

-- Accepts or declines a request from [p_from].
create or replace function public.respond_friend_request(p_from uuid, p_accept boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_accept then
    update friendships set status = 'accepted'
      where requester = p_from and addressee = auth.uid() and status = 'pending';
  else
    delete from friendships where requester = p_from and addressee = auth.uid() and status = 'pending';
  end if;
end $$;

-- Unfriends [p_other], or cancels a request either way.
create or replace function public.remove_friend(p_other uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from friendships
    where (requester = auth.uid() and addressee = p_other) or (requester = p_other and addressee = auth.uid());
end $$;

create or replace function public.are_friends(p_a uuid, p_b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from friendships
    where status = 'accepted'
      and ((requester = p_a and addressee = p_b) or (requester = p_b and addressee = p_a))
  );
$$;

-- ---- Duel challenges between friends -------------------------------------------

create table public.duel_invites (
  duel_id    uuid not null references public.duels(id) on delete cascade,
  from_user  uuid not null references auth.users(id) on delete cascade,
  to_user    uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (duel_id, to_user)
);
create index duel_invites_to_idx on public.duel_invites (to_user, created_at desc);

alter table public.duel_invites enable row level security;
create policy "see own invites" on public.duel_invites for select
  using (to_user = auth.uid() or from_user = auth.uid());
create policy "dismiss invites" on public.duel_invites for delete
  using (to_user = auth.uid() or from_user = auth.uid());

-- Challenges a friend to a duel the user created.
create or replace function public.invite_to_duel(p_duel uuid, p_friend uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from duels where id = p_duel and created_by = auth.uid()) then
    raise exception 'You can only invite to your own duels';
  end if;
  if not are_friends(auth.uid(), p_friend) then raise exception 'You can only invite friends'; end if;
  insert into duel_invites (duel_id, from_user, to_user) values (p_duel, auth.uid(), p_friend)
    on conflict do nothing;
end $$;

-- Open challenges for the user: not joined yet, not full, not expired.
create or replace function public.my_duel_invites()
returns table (duel_id uuid, code text, game text, category text, from_user uuid, from_name text,
               from_avatar text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select d.id, d.code, d.game, d.category, i.from_user, p.name, p.avatar_url, i.created_at
  from duel_invites i
  join duels d on d.id = i.duel_id
  join duel_players p on p.duel_id = d.id and p.user_id = i.from_user
  where i.to_user = auth.uid()
    and d.expires_at > now()
    and not exists (select 1 from duel_players me where me.duel_id = d.id and me.user_id = auth.uid())
    and (select count(*) from duel_players x where x.duel_id = d.id) < 2
  order by i.created_at desc
  limit 20;
$$;

-- ---- Classrooms ----------------------------------------------------------------

create table public.classes (
  id           uuid primary key default gen_random_uuid(),
  name         text not null check (char_length(name) between 1 and 60),
  code         text not null unique check (code ~ '^[A-Z0-9]{6}$'),
  teacher      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  teacher_name text not null check (char_length(teacher_name) between 1 and 40),
  created_at   timestamptz not null default now()
);
create index classes_teacher_idx on public.classes (teacher);

create table public.class_members (
  class_id  uuid not null references public.classes(id) on delete cascade,
  user_id   uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name      text not null check (char_length(name) between 1 and 40),
  joined_at timestamptz not null default now(),
  primary key (class_id, user_id)
);
create index class_members_user_idx on public.class_members (user_id);

-- "Learn the signs of [category] (and [topic])", optionally by a date.
create table public.class_assignments (
  id         uuid primary key default gen_random_uuid(),
  class_id   uuid not null references public.classes(id) on delete cascade,
  title      text not null check (char_length(title) between 1 and 80),
  category   text not null check (category in ('alphabet', 'number', 'word')),
  topic      text check (topic is null or char_length(topic) between 1 and 40),
  due        date,
  created_at timestamptz not null default now()
);
create index class_assignments_class_idx on public.class_assignments (class_id, created_at desc);

create or replace function public.is_class_teacher(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from classes where id = p_class and teacher = auth.uid());
$$;

create or replace function public.is_class_member(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from class_members where class_id = p_class and user_id = auth.uid());
$$;

alter table public.classes           enable row level security;
alter table public.class_members     enable row level security;
alter table public.class_assignments enable row level security;

create policy "teacher and students see the class" on public.classes for select
  using (teacher = auth.uid() or public.is_class_member(id));
create policy "teacher renames the class" on public.classes for update
  using (teacher = auth.uid()) with check (teacher = auth.uid());
create policy "teacher deletes the class" on public.classes for delete using (teacher = auth.uid());

create policy "class sees its members" on public.class_members for select
  using (public.is_class_teacher(class_id) or public.is_class_member(class_id));
-- Students leave; the teacher removes.
create policy "leave or remove" on public.class_members for delete
  using (user_id = auth.uid() or public.is_class_teacher(class_id));

create policy "class sees assignments" on public.class_assignments for select
  using (public.is_class_teacher(class_id) or public.is_class_member(class_id));
create policy "teacher adds assignments" on public.class_assignments for insert
  with check (public.is_class_teacher(class_id));
create policy "teacher removes assignments" on public.class_assignments for delete
  using (public.is_class_teacher(class_id));

-- A new class with a fresh code; the user is its teacher.
create or replace function public.create_class(p_name text, p_teacher_name text)
returns table (id uuid, code text)
language plpgsql security definer set search_path = public as $$
#variable_conflict use_column
declare
  v_code text;
  v_id uuid;
begin
  if auth.uid() is null then raise exception 'Log in to create a class'; end if;
  if (select count(*) from classes c where c.teacher = auth.uid()) >= 20 then
    raise exception 'You can have up to 20 classes';
  end if;
  loop
    v_code := random_code();
    exit when not exists (select 1 from classes c where c.code = v_code);
  end loop;
  insert into classes (name, code, teacher, teacher_name)
    values (left(trim(p_name), 60), v_code, auth.uid(), left(p_teacher_name, 40))
    returning classes.id into v_id;
  return query select v_id, v_code;
end $$;

-- Joins a class by its code; returns the class id.
create or replace function public.join_class(p_code text, p_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_class classes;
begin
  if auth.uid() is null then raise exception 'Log in to join a class'; end if;
  select * into v_class from classes where code = upper(trim(p_code));
  if v_class.id is null then raise exception 'No class with that code'; end if;
  if v_class.teacher = auth.uid() then raise exception 'You''re the teacher of this class'; end if;
  if exists (select 1 from class_members where class_id = v_class.id and user_id = auth.uid()) then
    return v_class.id;
  end if;
  if (select count(*) from class_members where class_id = v_class.id) >= 200 then
    raise exception 'This class is full';
  end if;
  insert into class_members (class_id, user_id, name) values (v_class.id, auth.uid(), left(p_name, 40));
  return v_class.id;
end $$;

-- For the teacher only: each student's XP, streak and learned signs.
create or replace function public.class_progress(p_class uuid)
returns table (user_id uuid, name text, avatar_url text, frame text, week_start date, week_xp int,
               total_xp int, streak int, learned jsonb, last_seen timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_class_teacher(p_class) then raise exception 'Only the teacher can see progress'; end if;
  return query
    select m.user_id, coalesce(l.name, m.name), l.avatar_url, l.frame, l.week_start,
           coalesce(l.week_xp, 0), coalesce(l.total_xp, 0), coalesce(l.streak, 0),
           coalesce(p.data -> 'learned', '[]'::jsonb), p.updated_at
    from class_members m
    left join leaderboard l on l.user_id = m.user_id
    left join user_progress p on p.user_id = m.user_id
    where m.class_id = p_class
    order by coalesce(l.name, m.name);
end $$;

-- Keeps the user's name on their classes up to date (like update_my_duel_profile).
create or replace function public.update_my_class_name(p_name text) returns void
language sql security definer set search_path = public as $$
  update class_members set name = left(p_name, 40) where user_id = auth.uid();
  update classes set teacher_name = left(p_name, 40) where teacher = auth.uid();
$$;

-- ---- Grants ----------------------------------------------------------------------

grant select on public.friend_codes, public.friendships, public.duel_invites to authenticated;
grant delete on public.duel_invites to authenticated;
grant select, delete on public.classes, public.class_members to authenticated;
grant update (name) on public.classes to authenticated;
grant select, insert, delete on public.class_assignments to authenticated;
grant execute on function
  public.my_friend_code(), public.send_friend_request(text), public.respond_friend_request(uuid, boolean),
  public.remove_friend(uuid), public.invite_to_duel(uuid, uuid), public.my_duel_invites(),
  public.create_class(text, text), public.join_class(text, text), public.class_progress(uuid),
  public.update_my_class_name(text), public.is_class_teacher(uuid), public.is_class_member(uuid)
  to authenticated;
-- Internal helpers: not callable from the app.
revoke execute on function public.random_code(), public.are_friends(uuid, uuid) from public, anon, authenticated;
