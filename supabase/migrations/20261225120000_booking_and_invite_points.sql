-- Points for a booking the guest showed up for, and for inviting a friend.
-- * booking: +20 once the venue marks the guest as arrived. One award per guest,
--   venue and day, never for a member of the venue's own team.
-- * invite: a new member enters a friend's code; the friend gets +20 when that
--   member first earns points of their own. At most 10 rewarded invites a month.

alter table public.bookings add column attended_at timestamptz;

-- Only public.booking_attended() sets the mark, and a finished booking stays finished.
create function private.lock_attended() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.attended_at := null;
  elsif old.attended_at is not null and new.status <> old.status then
    raise exception 'الزبون وصل، والحجز مكتمل';
  end if;
  return new;
end;
$$;
create trigger bookings_attended_lock before insert or update on public.bookings
  for each row execute function private.lock_attended();

create function public.booking_attended(p_id uuid) returns integer
language plpgsql security definer set search_path = '' as $$
declare
  b public.bookings;
  today date := (now() at time zone 'Asia/Baghdad')::date;
begin
  select * into b from public.bookings where id = p_id for update;
  if not found or not private.is_place_member(b.place_id) then
    raise exception 'ما عندك صلاحية على هذا الحجز';
  end if;
  if b.attended_at is not null then
    return 0;
  end if;
  if b.status <> 'confirmed' then
    raise exception 'أكّد الحجز أول';
  end if;
  -- Yesterday too: a late table is often marked after midnight.
  if b.booking_date > today or b.booking_date < today - 1 then
    raise exception 'تأكيد الوصول يكون بيوم الحجز';
  end if;
  update public.bookings set attended_at = now() where id = b.id;
  -- The guest's row is the lock that keeps two bookings from both paying.
  perform 1 from public.profiles where id = b.user_id for update;
  if exists (select 1 from public.place_members m where m.place_id = b.place_id and m.user_id = b.user_id)
     or exists (select 1 from public.bookings o where o.user_id = b.user_id and o.place_id = b.place_id
                 and o.booking_date = b.booking_date and o.id <> b.id and o.attended_at is not null) then
    return 0;
  end if;
  insert into public.points_ledger (user_id, amount, reason) values (b.user_id, 20, 'booking');
  update public.profiles set points = points + 20 where id = b.user_id;
  return 20;
end;
$$;

-- The venue's list keeps last night's guests until they are marked, so it needs their names.
create or replace function private.booking_guest_names(p_place text)
returns table(id uuid, display_name text)
language sql stable security definer set search_path = '' as $$
  select distinct p.id, p.display_name from public.bookings b join public.profiles p on p.id = b.user_id
  where b.place_id = p_place and private.is_place_member(p_place)
    and b.booking_date >= (now() at time zone 'Asia/Baghdad')::date - 1;
$$;

-- ================================================================ invites
create table private.invites (
  invitee_id uuid primary key references public.profiles (id) on delete cascade,
  inviter_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  rewarded_at timestamptz,
  check (invitee_id <> inviter_id)
);
create index invites_inviter_idx on private.invites (inviter_id, rewarded_at);
alter table private.invites enable row level security;
revoke all on private.invites from public, anon, authenticated;

create function private.reward_inviter(p_invitee uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  inviter uuid;
begin
  select inviter_id into inviter from private.invites where invitee_id = p_invitee and rewarded_at is null;
  if not found then
    return;
  end if;
  perform 1 from public.profiles where id = inviter for update;
  if (select count(*) from private.invites where inviter_id = inviter
        and rewarded_at >= date_trunc('month', now())) >= 10 then
    return;
  end if;
  update private.invites set rewarded_at = now() where invitee_id = p_invitee and rewarded_at is null;
  if not found then
    return;
  end if;
  insert into public.points_ledger (user_id, amount, reason) values (inviter, 20, 'invite');
  update public.profiles set points = points + 20 where id = inviter;
end;
$$;

create function private.points_earned() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.reward_inviter(new.user_id);
  return new;
end;
$$;
create trigger points_ledger_invite after insert on public.points_ledger
  for each row when (new.reason <> 'invite' and new.amount > 0) execute function private.points_earned();

create function public.use_invite(p_code text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me public.profiles;
  friend public.profiles;
begin
  select * into me from public.profiles where id = auth.uid();
  if not found then
    raise exception 'سجّل دخول أول';
  end if;
  if exists (select 1 from private.invites where invitee_id = me.id) then
    raise exception 'استعملت كود دعوة قبل';
  end if;
  if me.created_at < now() - interval '14 days' then
    raise exception 'كود الدعوة للحسابات الجديدة بس';
  end if;
  select * into friend from public.profiles where friend_code = upper(btrim(p_code));
  if not found or not private.can_connect(friend.id) then
    raise exception 'ما لگينا أحد بهالكود';
  end if;
  if friend.id = me.id then
    raise exception 'هذا كودك إنت';
  end if;
  -- The friend was here first, so two accounts cannot invite each other.
  if friend.created_at >= me.created_at then
    raise exception 'الدعوة لازم من عضو أقدم منك';
  end if;
  insert into private.invites (invitee_id, inviter_id) values (me.id, friend.id) on conflict do nothing;
  if exists (select 1 from public.points_ledger where user_id = me.id and amount > 0 and reason <> 'invite') then
    perform private.reward_inviter(me.id);
  end if;
end;
$$;

-- What the invite sheet shows: friends who joined, how many paid, and whether I may still enter a code.
create function public.invite_status() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'joined', (select count(*) from private.invites where inviter_id = auth.uid()),
    'rewarded', (select count(*) from private.invites where inviter_id = auth.uid() and rewarded_at is not null),
    'can_enter', exists (select 1 from public.profiles p where p.id = auth.uid()
        and p.created_at >= now() - interval '14 days')
      and not exists (select 1 from private.invites where invitee_id = auth.uid()));
$$;

revoke all on function private.lock_attended(), private.reward_inviter(uuid), private.points_earned(),
  public.booking_attended(uuid), public.use_invite(text), public.invite_status() from public, anon, authenticated;
grant execute on function public.booking_attended(uuid), public.use_invite(text), public.invite_status()
  to authenticated;
notify pgrst, 'reload schema';
