-- Launch rules:
-- * booking a table needs the «مستكشف» level: 250 points or more;
-- * an offer code stays valid for 30 minutes (was 10), so a customer who
--   opens it at the door still has it at the cashier.

create or replace function public.bookings_guard()
returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.status := 'pending';
    if new.booking_date < (now() at time zone 'Asia/Baghdad')::date then
      raise exception 'لا يمكن الحجز بتاريخ سابق';
    end if;
    -- bookings_guard runs before bookings_set_owner fills user_id
    if coalesce((select points from public.profiles where id = coalesce(new.user_id, auth.uid())), 0) < 250 then
      raise exception 'الحجز لأعضاء «مستكشف» وفوق: تحتاج 250 نقطة' using errcode = 'P0001';
    end if;
  elsif tg_op = 'UPDATE' then
    if not private.is_place_member(old.place_id) then
      if new.status <> 'cancelled' then
        raise exception 'تگدر بس تلغي الحجز';
      end if;
      new := old;
      new.status := 'cancelled';
    else
      new.user_id := old.user_id;
      new.place_id := old.place_id;
    end if;
  end if;
  return new;
end;
$$;

alter table public.redemptions alter column expires_at set default now() + interval '30 minutes';
