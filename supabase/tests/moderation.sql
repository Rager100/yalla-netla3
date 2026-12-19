-- Disposable local database only. Run after all migrations and seeds.
begin;
set local plpgsql.check_asserts = on;
select set_config('test.guest',gen_random_uuid()::text,true),
       set_config('test.member',gen_random_uuid()::text,true),
       set_config('test.other',gen_random_uuid()::text,true),
       set_config('test.offer',gen_random_uuid()::text,true);
insert into auth.users(id,raw_user_meta_data) values
 (current_setting('test.guest')::uuid,'{"display_name":"  Dana  ","is_admin":true,"points":500}'),
 (current_setting('test.member')::uuid,jsonb_build_object('full_name',repeat('س',60))),
 (current_setting('test.other')::uuid,'{"display_name":"  "}');
update public.profiles set is_admin=true where id=current_setting('test.other')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.guest'),true);
insert into public.reviews(place_id,rating,body) values('grill-karrada',5,'Excellent visit');
select set_config('test.review',id::text,true) from public.reviews where user_id=auth.uid();
do $$ begin
 begin update public.reviews set body='two https://a https://b' where user_id=auth.uid();assert false;
 exception when check_violation then null;end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.member'),true);
do $$ declare rid uuid:=current_setting('test.review')::uuid; author uuid:=current_setting('test.guest')::uuid;
begin
 insert into public.content_reports(review_id,reason) values(rid,'spam');
 begin insert into public.content_reports(review_id,reason) values(rid,'spam');assert false;
 exception when unique_violation then null;end;
 begin perform public.management_summary();assert false;exception when insufficient_privilege then null;end;
 assert not private.is_place_member('unknown');
 begin perform public.admin_reports();assert false;exception when insufficient_privilege then null;end;
 begin perform public.admin_handle_report(gen_random_uuid(),'remove');assert false;exception when insufficient_privilege then null;end;
 begin insert into public.user_blocks(blocked_id) values(auth.uid());assert false;exception when check_violation then null;end;
 insert into public.follows(followee_id) values(author);
 insert into public.user_blocks(blocked_id) values(author);
 assert not exists(select from public.reviews where id=rid);
 assert not exists(select from public.followed_profiles());
 assert exists(select from public.blocked_users() where id=author);
 assert not exists(select from public.leaderboard_month() where user_id=author);
 begin insert into public.follows(followee_id) values(author);assert false;exception when insufficient_privilege then null;end;
 delete from public.user_blocks where blocked_id=author;
 assert exists(select from public.reviews where id=rid);
 insert into public.user_blocks(blocked_id) values(author);
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.other'),true);
do $$ begin
 assert not exists(select from public.content_reports);
 assert exists(select from public.reviews where id=current_setting('test.review')::uuid);
 assert not private.is_place_member('nara-zayouna'), 'administrator has no implicit membership';
 assert (public.management_summary()->>'reports')::int=1;
 perform public.admin_handle_report((select id from public.admin_reports()),'suspend');
 assert not exists(select from public.reviews where id=current_setting('test.review')::uuid);
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.member'),true);
do $$ begin assert exists(select from public.content_reports where status='actioned' and handled_at is not null);end $$;
select set_config('request.jwt.claim.sub',current_setting('test.guest'),true);
do $$ begin
 begin insert into public.reviews(place_id,rating,body) values('grill-karrada',5,'Excellent visit');assert false;
 exception when insufficient_privilege then assert sqlerrm='posting_disabled';end;
end $$;
rollback;
