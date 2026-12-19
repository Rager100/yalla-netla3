-- Run against the disposable migrated test database. No persistent accounts.
begin;
set local plpgsql.check_asserts=on;
select set_config('test.a',gen_random_uuid()::text,true),
       set_config('test.s',gen_random_uuid()::text,true),
       set_config('test.g',gen_random_uuid()::text,true);
insert into auth.users(id,raw_user_meta_data,email_confirmed_at)
  select current_setting(k)::uuid,'{}',now() from unnest(array['test.a','test.s','test.g']) k;
update public.profiles set is_admin=true where id=current_setting('test.a')::uuid;
update public.profiles set points=300 where id=current_setting('test.g')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.a'),true);
do $$ declare pid text; begin
 pid:=public.admin_add_place('Local cafe','Baghdad','cafe',33,44,2,null);
 perform set_config('test.pid',pid,true);
 assert not private.is_place_member(pid);
 assert not (select public.accepts_bookings(p) from public.places p where id=pid);
 update public.places set phone='07700000001' where id=pid;
 assert found, 'admin can maintain directory';
 perform public.admin_set_member(current_setting('test.s')::uuid,pid,'staff');
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.g'),true);
do $$ declare pid text:=current_setting('test.pid'); begin
 assert (select public.accepts_bookings(p) from public.places p where id=pid);
 insert into public.bookings(place_id,booking_date,booking_time,people) values(pid,current_date+2,'20:00',2);
 begin
   insert into public.bookings(place_id,booking_date,booking_time,people) values('nara-zayouna',current_date+2,'20:00',2);
   assert false,'unattended booking';
 exception when raise_exception then assert sqlerrm like '%غير متاح%';end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.s'),true);
do $$ declare pid text:=current_setting('test.pid'); begin
 assert private.is_place_member(pid) and not private.owns_venue(pid);
 begin perform public.place_stats(pid);assert false,'staff insights';
 exception when raise_exception then assert sqlerrm like '%صلاحية%';end;
 update public.bookings set status='confirmed' where place_id=pid;
 assert found,'staff confirmation';
 update public.places set name='Wrong' where id=pid;
 assert not found,'staff cannot edit listing';
 begin insert into public.offers(place_id,title) values(pid,'Unauthorized'); assert false;
 exception when insufficient_privilege then null;end;
 begin perform public.management_summary();assert false;
 exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.a'),true);
do $$ declare pid text:=current_setting('test.pid');begin
 assert not exists(select from public.bookings where place_id=pid);
 assert not exists(select from public.booking_guest_names(pid));
 perform public.admin_set_member(current_setting('test.s')::uuid,pid,'owner');
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.s'),true);
do $$ declare pid text:=current_setting('test.pid');begin
 assert private.owns_venue(pid);
 assert public.place_stats(pid)->>'bookings'='1';
 update public.bookings set status='cancelled' where place_id=pid;
 begin update public.bookings set status='confirmed' where place_id=pid; assert false,'cancelled booking revived';
 exception when raise_exception then assert sqlerrm like '%ملغي%';end;
 insert into public.offers(place_id,title) values(pid,'Authorized');
 update public.places set name='Own cafe' where id=pid;
 assert found;
 assert not private.owns_venue('nara-zayouna');
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.a'),true);
select public.admin_remove_member(current_setting('test.s')::uuid,current_setting('test.pid'));
select set_config('request.jwt.claim.sub',current_setting('test.s'),true);
do $$ declare pid text:=current_setting('test.pid');begin
 assert not private.is_place_member(pid);
 assert not (select public.accepts_bookings(p) from public.places p where id=pid);
 assert not exists(select from public.bookings where place_id=pid);
end $$;
rollback;
