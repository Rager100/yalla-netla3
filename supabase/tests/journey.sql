-- Disposable local database only. One guest, one venue owner and one passer-by, from sign-up to
-- account deletion, each acting with their own permissions.
begin;
set local plpgsql.check_asserts = on;
select set_config('t.guest',gen_random_uuid()::text,true), set_config('t.owner',gen_random_uuid()::text,true),
       set_config('t.other',gen_random_uuid()::text,true);
insert into auth.users(id,email,email_confirmed_at,raw_user_meta_data) values
 (current_setting('t.guest')::uuid,'guest@example.com',now(),'{"display_name":"Guest"}'),
 (current_setting('t.owner')::uuid,'owner@example.com',now(),'{"display_name":"Owner"}'),
 (current_setting('t.other')::uuid,'other@example.com',now(),'{"display_name":"Other"}');
insert into public.place_members(place_id,user_id,role) values('nara-zayouna',current_setting('t.owner')::uuid,'owner');

-- A visitor without an account reads places and reviews, and writes nothing.
set local role anon;
do $$ begin
 assert (select count(*) from public.places)>0 and not exists(select from public.places where is_demo), 'visitor sees only real venues';
 begin insert into public.reviews(place_id,rating,body) values('nara-zayouna',5,'Without an account'); assert false,'visitor review';
 exception when insufficient_privilege or not_null_violation then null; end;
end $$;

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('t.guest'),true);
do $$ declare p text; n int:=0; tomorrow date:=(now() at time zone 'Asia/Baghdad')::date+1; begin
 begin insert into public.bookings(place_id,booking_date,booking_time,people) values('nara-zayouna',tomorrow,'20:00',2); assert false;
 exception when raise_exception then assert sqlerrm like '%250%','new member is told what booking needs'; end;
 insert into public.favorites(user_id,place_id) values(auth.uid(),'nara-zayouna');
 for p in select id from public.places where id<>'nara-zayouna' order by id limit 9 loop
   n:=n+1; insert into public.reviews(place_id,rating,body,photo_path) values(p,4,'Good food here',auth.uid()||'/p.jpg');
   assert (select points from public.profiles where id=auth.uid())=30*n, 'points for a review with a photo';
 end loop;
 begin insert into public.reviews(place_id,rating,body) select id,5,'Trying it again' from public.places where id<>'nara-zayouna' order by id limit 1; assert false,'second review';
 exception when unique_violation then null; end;
 insert into public.bookings(place_id,booking_date,booking_time,people) values('nara-zayouna',tomorrow-1,'23:30',2);
 begin perform public.booking_attended((select id from public.bookings where user_id=auth.uid())); assert false,'guest marks own visit';
 exception when raise_exception then null; end;
end $$;

-- Someone else sees neither the booking nor the code.
select set_config('request.jwt.claim.sub',current_setting('t.other'),true);
do $$ begin assert not exists(select from public.bookings), 'bookings are private'; end $$;

select set_config('request.jwt.claim.sub',current_setting('t.owner'),true);
do $$ declare b uuid; begin
 select id into b from public.bookings where place_id='nara-zayouna';
 assert b is not null, 'owner sees the request';
 assert (select display_name from public.booking_guest_names('nara-zayouna'))='Guest';
 update public.bookings set status='confirmed' where id=b;
end $$;

-- Confirmed is not visited yet: no badge.
select set_config('request.jwt.claim.sub',current_setting('t.guest'),true);
do $$ begin
 assert (select status from public.bookings)='confirmed', 'guest sees the confirmation';
 insert into public.reviews(place_id,rating,body) values('nara-zayouna',5,'Written before the visit');
 assert not (select verified from public.reviews where place_id='nara-zayouna' and user_id=auth.uid()), 'no badge before the visit';
 delete from public.reviews where place_id='nara-zayouna' and user_id=auth.uid();
end $$;

select set_config('request.jwt.claim.sub',current_setting('t.owner'),true);
do $$ declare b uuid:=(select id from public.bookings where place_id='nara-zayouna'); begin
 assert public.booking_attended(b)=20 and public.booking_attended(b)=0, 'arrival pays once';
 insert into public.offers(place_id,title) values('nara-zayouna','Free tea');
end $$;

select set_config('request.jwt.claim.sub',current_setting('t.guest'),true);
do $$ declare c text; before int:=(select points from public.profiles where id=auth.uid()); begin
 c:=(public.claim_offer((select id from public.offers where place_id='nara-zayouna' and active))).code;
 assert length(c)=6; perform set_config('t.code',c,true);
 begin perform public.redeem_code(c); assert false,'guest redeems own code'; exception when raise_exception then null; end;
 insert into public.reviews(place_id,rating,body) values('nara-zayouna',5,'Lovely evening there');
 assert (select verified from public.reviews where place_id='nara-zayouna' and user_id=auth.uid()), 'badge after the visit';
 assert (select points from public.profiles where id=auth.uid())=before, 'the same venue pays for one review only';
end $$;

select set_config('request.jwt.claim.sub',current_setting('t.owner'),true);
do $$ declare rid uuid:=(select id from public.reviews where place_id='nara-zayouna'); begin
 assert public.peek_code(current_setting('t.code'))->>'offer'='Free tea';
 assert public.redeem_code(current_setting('t.code'))->>'customer'='Guest';
 begin perform public.redeem_code(current_setting('t.code')); assert false,'code used twice'; exception when raise_exception then null; end;
 insert into public.review_replies(review_id,body) values(rid,'Thank you');
 update public.reviews set rating=1 where id=rid; assert not found,'owner cannot change a review';
 delete from public.reviews where id=rid; assert not found,'owner cannot delete a review';
end $$;

select set_config('request.jwt.claim.sub',current_setting('t.other'),true);
do $$ begin
 assert (select body from public.review_replies)='Thank you', 'everyone reads the reply';
 assert (select rating=5 and review_count=1 from public.places where id='nara-zayouna'), 'rating comes from real reviews';
 insert into public.content_reports(review_id,reason) select id,'spam' from public.reviews where place_id='nara-zayouna';
end $$;

select set_config('request.jwt.claim.sub',current_setting('t.guest'),true);
select public.delete_my_account();
reset role;
do $$ begin
 assert not exists(select from public.profiles where id=current_setting('t.guest')::uuid), 'account gone';
 assert not exists(select from public.reviews) and not exists(select from public.bookings), 'their content gone';
 assert (select review_count=0 and coalesce(rating,0)=0 from public.places where id='nara-zayouna'), 'rating corrected';
end $$;
rollback;
