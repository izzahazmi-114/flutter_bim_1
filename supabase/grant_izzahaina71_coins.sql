-- Run in this project's Supabase SQL Editor as a database admin.
-- Sets the account's coin balance to at least 1,000 without changing XP.
-- Safe to run again: the bonus is only increased when needed.
-- After running, sign out and back in on the updated app to pull the grant.
-- Preserve granted coins if a signed-in phone uploads older progress.
create or replace function public.preserve_coin_bonus() returns trigger
language plpgsql as $$
declare
  old_bonus bigint;
  incoming_bonus bigint;
begin
  old_bonus := coalesce((old.data->'stats'->>'coinBonus')::bigint, 0);
  incoming_bonus := coalesce((new.data->'stats'->>'coinBonus')::bigint, 0);
  if old_bonus > incoming_bonus then
    new.data := jsonb_set(
      new.data,
      '{stats}',
      coalesce(new.data->'stats', '{}'::jsonb)
        || jsonb_build_object('coinBonus', old_bonus),
      true
    );
  end if;
  return new;
end $$;

drop trigger if exists user_progress_preserve_coin_bonus on public.user_progress;
create trigger user_progress_preserve_coin_bonus
before update on public.user_progress
for each row execute function public.preserve_coin_bonus();

do $$
declare
  target_user_id uuid;
  progress_data jsonb;
  earned_xp bigint;
  spent_coins bigint;
  old_bonus bigint;
  new_bonus bigint;
begin
  select id into target_user_id
  from auth.users
  where lower(email) = 'izzahaina71@gmail.com';

  if target_user_id is null then
    raise exception 'Account izzahaina71@gmail.com was not found';
  end if;

  insert into public.user_progress (user_id, data)
  values (target_user_id, '{}'::jsonb)
  on conflict (user_id) do nothing;

  select data into progress_data
  from public.user_progress
  where user_id = target_user_id
  for update;

  select coalesce(sum(value::bigint), 0) into earned_xp
  from jsonb_each_text(coalesce(progress_data->'xpDays', '{}'::jsonb));

  spent_coins := coalesce((progress_data->'stats'->>'coinsSpent')::bigint, 0);
  old_bonus := coalesce((progress_data->'stats'->>'coinBonus')::bigint, 0);
  new_bonus := greatest(old_bonus, 1000 + spent_coins - earned_xp);

  update public.user_progress
  set data = jsonb_set(
    progress_data,
    '{stats}',
    coalesce(progress_data->'stats', '{}'::jsonb)
      || jsonb_build_object('coinBonus', new_bonus),
    true
  )
  where user_id = target_user_id;

  raise notice 'Account coin balance: %', greatest(0, earned_xp + new_bonus - spent_coins);
end $$;
