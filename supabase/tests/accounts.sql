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
do $$
begin
  assert (select count(*)=0 from auth.users u left join public.profiles p on p.id=u.id where p.id is null), 'profile coverage';
  assert (select bool_and(friend_code is not null) and count(distinct friend_code)=count(*) from public.profiles), 'codes';
  assert (select display_name='Dana' and points=0 and not is_admin from public.profiles where id=current_setting('test.guest')::uuid), 'identity defaults';
  assert (select length(display_name)=40 from public.profiles where id=current_setting('test.member')::uuid), 'long Apple name';
  assert (select display_name='ضيف' from public.profiles where id=current_setting('test.other')::uuid), 'blank name';
  assert not has_table_privilege('anon','public.profiles','SELECT'), 'visitor profile privacy';
  assert not has_function_privilege('anon','public.friend_by_code(text)','EXECUTE'), 'visitor contact privacy';
  assert not has_column_privilege('authenticated','public.profiles','is_admin','UPDATE'), 'admin flag';
  assert not has_column_privilege('authenticated','public.profiles','points','UPDATE'), 'points immutability';
  assert not has_column_privilege('authenticated','public.profiles','friend_code','UPDATE'), 'code immutability';
end;
$$;
update public.profiles set points=250 where id=current_setting('test.guest')::uuid;
select set_config('test.friend_code',friend_code,true) from public.profiles where id=current_setting('test.member')::uuid;
update auth.users set email_confirmed_at=now() where id=current_setting('test.member')::uuid;
insert into public.place_members(place_id,user_id,role) values('nara-zayouna',current_setting('test.member')::uuid,'owner');
insert into public.offers(id,place_id,title) values(current_setting('test.offer')::uuid,'nara-zayouna','Visit');
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.guest'),true);
do $$
begin
  assert (select count(*)=1 and bool_and(id=auth.uid()) from public.profiles), 'self only';
  update public.profiles set display_name='Dana A',notifications=false where id=auth.uid();
  assert (select display_name='Dana A' and not notifications from public.profiles), 'own preferences';
  update public.profiles set display_name='No' where id=current_setting('test.member')::uuid;
  assert not found, 'other profile immutable';
  begin
    update public.profiles set display_name='   ';
    assert false, 'empty edit';
  exception when check_violation then null; end;
  begin
    perform public.admin_members();
    assert false, 'member admin access';
  exception when insufficient_privilege then null; end;
  assert (select count(*)=1 from public.friend_by_code(' '||lower(current_setting('test.friend_code'))||' ')), 'exact code';
  assert not exists(select from public.friend_by_code('')), 'empty code';
  assert not exists(select from public.followed_profiles()), 'initial contacts';
  insert into public.follows(followee_id) values(current_setting('test.member')::uuid);
  assert (select count(*)=1 and bool_and(id=current_setting('test.member')::uuid) from public.followed_profiles()), 'followed contact';
  insert into public.favorites(place_id) values('nara-zayouna');
  insert into public.saved_lists(name) values('weekend');
  perform public.create_trip('route',current_date+1,array['mandi-hadramout-zayouna','nara-zayouna']);
  assert (select count(*)=2 from public.trip_stops), 'trip stops';
  assert public.ask_quota()=1, 'initial quota';
  assert public.ask_quota()=2, 'quota increments';
  insert into public.bookings(place_id,booking_date,booking_time,people) values('nara-zayouna',current_date+1,'20:00',2);
  assert (select status='pending' from public.bookings where place_id='nara-zayouna'), 'booking at threshold';
  assert not exists(select from public.booking_guest_names('nara-zayouna')), 'nonstaff guest privacy';
  insert into public.reviews(place_id,rating,body) values('nara-zayouna',5,'Excellent visit');
  assert (select points=270 from public.profiles), 'review credit';
  assert (select author_name='Dana A' from public.reviews where user_id=auth.uid()), 'public review name';
  perform set_config('test.code',(public.claim_offer(current_setting('test.offer')::uuid)).code,true);
  assert (public.claim_offer(current_setting('test.offer')::uuid)).code=current_setting('test.code'), 'reuse active code';
end;
$$;
select set_config('request.jwt.claim.sub',current_setting('test.other'),true);
do $$
begin
  assert not exists(select from public.bookings), 'unrelated bookings';
  assert not exists(select from public.favorites), 'unrelated favorites';
  assert not exists(select from public.trips), 'unrelated trips';
  assert not exists(select from public.saved_lists), 'unrelated lists';
  assert not exists(select from public.points_ledger), 'unrelated ledger';
  assert not exists(select from public.followed_profiles()), 'unrelated contacts';
  begin
    insert into public.bookings(user_id,place_id,booking_date,booking_time,people)
      values(current_setting('test.guest')::uuid,'nara-zayouna',current_date+1,'20:00',2);
    assert false, 'eligibility must follow actual guest';
  exception when raise_exception then
    assert sqlerrm like '%250%', 'wrong booking error';
  end;
end;
$$;
select set_config('request.jwt.claim.sub',current_setting('test.member'),true);
do $$
begin
  insert into public.menu_items(place_id,name,price) values ('nara-zayouna','Lunch',15000);
  assert exists(select from public.menu_items where place_id='nara-zayouna' and name='Lunch'), 'venue menu';
  insert into public.events(place_id,title,starts_at) values('nara-zayouna','Music night',now()+interval '1 day');
  assert exists(select from public.events where title='Music night' and place_id='nara-zayouna'), 'venue events';
  assert (select display_name='Dana A' from public.booking_guest_names('nara-zayouna') where id=current_setting('test.guest')::uuid), 'staff name';
  assert not exists(select from public.booking_guest_names('mandi-hadramout-zayouna')), 'other venue';
  update public.bookings set status='confirmed' where user_id=current_setting('test.guest')::uuid;
  assert found, 'staff confirmation';
  assert public.peek_code(current_setting('test.code'))->>'customer'='Dana A', 'preview code';
  perform public.redeem_code(current_setting('test.code'));
  begin
    perform public.redeem_code(current_setting('test.code'));
    assert false, 'double credit';
  exception when raise_exception then null; end;
end;
$$;
select set_config('request.jwt.claim.sub',current_setting('test.guest'),true);
do $$
begin
  assert (select points=290 from public.profiles), 'single visit credit';
  assert (select sum(amount)=40 from public.points_ledger), 'ledger';
  assert (select status='confirmed' from public.bookings), 'confirmed booking';
  assert (select points=40 from public.leaderboard_month() where user_id=auth.uid()), 'monthly points';
  perform public.delete_my_account();
end;
$$;
reset role;
do $$
begin
  assert not exists(select from public.profiles where id=current_setting('test.guest')::uuid), 'delete profile';
  assert not exists(select from public.bookings where user_id=current_setting('test.guest')::uuid), 'delete bookings';
  assert not exists(select from public.favorites where user_id=current_setting('test.guest')::uuid), 'delete favorites';
  assert not exists(select from public.points_ledger where user_id=current_setting('test.guest')::uuid), 'delete points';
  assert exists(select from public.profiles where id=current_setting('test.member')::uuid), 'keep other profiles';
end;
$$;
update public.profiles set is_admin=true where id=current_setting('test.other')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('test.other'),true);
do $$
begin
  perform public.admin_set_member(current_setting('test.member')::uuid,'mandi-hadramout-zayouna','owner');
  assert exists(select from public.admin_members() where user_id=current_setting('test.member')::uuid and place_id='mandi-hadramout-zayouna' and role='owner'), 'admin appoint';
  perform public.admin_remove_member(current_setting('test.member')::uuid,'mandi-hadramout-zayouna');
  assert not exists(select from public.admin_members() where user_id=current_setting('test.member')::uuid and place_id='mandi-hadramout-zayouna'), 'admin remove';
end;
$$;
rollback;
