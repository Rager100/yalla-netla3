-- The existing admin role can already assign venues. Allow the same operations
-- directly without inserting a permanent owner row for every venue.
create or replace function private.is_place_member(p_place_id text)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from public.place_members where place_id=p_place_id and user_id=auth.uid())
 or (exists(select from public.profiles where id=auth.uid() and is_admin)
     and exists(select from public.places where id=p_place_id and is_active))
$$;
create function public.management_summary() returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 perform private.require_admin();
 return jsonb_build_object(
 'users',(select count(*) from public.profiles),
 'new_users',(select count(*) from public.profiles where created_at>=now()-interval '7 days'),
 'places',(select count(*) from public.places where is_active),
 'unassigned',(select count(*) from public.places p where is_active and not exists(select from public.place_members m where m.place_id=p.id and m.role='owner')),
 'pending',(select count(*) from public.bookings where status='pending'),
 'today',(select count(*) from public.bookings where booking_date=(now() at time zone 'Asia/Baghdad')::date and status<>'cancelled'),
 'redeemed',(select count(*) from public.redemptions where redeemed_at>=now()-interval '7 days'),
 'reports',(select count(*) from public.content_reports where status='open'),
 'urgent',(select count(*) from public.content_reports where status='open' and created_at<=now()-interval '20 hours'),
 'by_place',(select coalesce(jsonb_object_agg(place_id,n),'{}'::jsonb) from
 (select place_id,count(*) n from public.bookings where status='pending' group by place_id) as counts));
end $$;
revoke all on function public.management_summary() from public,anon;
grant execute on function public.management_summary() to authenticated;

-- Supabase Storage requires SELECT as well as DELETE to remove one's uploads.
create policy list_own_media on storage.objects for select to authenticated using
 (bucket_id='review-media' and (storage.foldername(name))[1]=(select auth.uid())::text);
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid();
begin
 if uid is null then raise exception 'not authorized' using errcode='42501'; end if;
 delete from public.review_replies where author_id=uid;
 delete from auth.users where id=uid;
end $$;
