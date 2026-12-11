-- Daily question quota for the «اسأل يلا نطلع» assistant (edge function `ask`).
-- The table has RLS on and no policies: only ask_quota() (security definer) touches it.
create table if not exists public.ask_usage (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  count integer not null default 0,
  primary key (user_id, day)
);
alter table public.ask_usage enable row level security;
revoke all on public.ask_usage from anon, authenticated;

-- Counts one question for the caller today (Baghdad date) and returns today's total.
create or replace function public.ask_quota()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  n integer;
begin
  if uid is null then
    raise exception 'not authorized' using errcode = '42501';
  end if;
  insert into public.ask_usage as u (user_id, day, count)
  values (uid, (now() at time zone 'Asia/Baghdad')::date, 1)
  on conflict (user_id, day) do update set count = u.count + 1
  returning u.count into n;
  return n;
end;
$$;

revoke execute on function public.ask_quota() from public, anon;
grant execute on function public.ask_quota() to authenticated;
