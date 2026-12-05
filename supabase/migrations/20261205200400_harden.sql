-- Trigger functions must not be callable through the REST API (/rest/v1/rpc/...).
-- Triggers still fire: Postgres checks EXECUTE only when the trigger is created.
revoke execute on function
  public.handle_new_user(),
  public.reviews_before_insert(),
  public.reviews_after_insert(),
  public.reviews_after_update(),
  public.reviews_after_delete(),
  public.set_owner(),
  public.bookings_guard()
from public, anon, authenticated;

-- RLS helper lives in a schema the API does not expose. Policies follow the function by OID.
create schema if not exists private;
grant usage on schema private to anon, authenticated;
alter function public.is_place_member(text) set schema private;
revoke execute on function private.is_place_member(text) from public;
grant execute on function private.is_place_member(text) to anon, authenticated;

create or replace function public.bookings_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.status := 'pending';
    if new.booking_date < current_date then
      raise exception 'لا يمكن الحجز بتاريخ سابق';
    end if;
  elsif tg_op = 'UPDATE' then
    if not private.is_place_member(old.place_id) then
      -- the guest may only cancel; nothing else changes
      if new.status <> 'cancelled' then
        raise exception 'تگدر بس تلغي الحجز';
      end if;
      new := old;
      new.status := 'cancelled';
    else
      -- venue staff may only change the status
      new.user_id := old.user_id;
      new.place_id := old.place_id;
    end if;
  end if;
  return new;
end;
$$;
revoke execute on function public.bookings_guard() from public, anon, authenticated;

-- Covering indexes for foreign keys.
create index if not exists favorites_place_idx on public.favorites (place_id);
create index if not exists points_ledger_review_idx on public.points_ledger (review_id);
create index if not exists saved_list_places_place_idx on public.saved_list_places (place_id);
