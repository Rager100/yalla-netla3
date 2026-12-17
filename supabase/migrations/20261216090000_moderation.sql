create table public.user_blocks(
 blocker_id uuid default auth.uid() references auth.users on delete cascade,
 blocked_id uuid references auth.users on delete cascade,
 created_at timestamptz not null default now(),
 primary key(blocker_id,blocked_id), check(blocker_id<>blocked_id));
create index blocks_target on public.user_blocks(blocked_id);
create table public.content_reports(
 id uuid primary key default gen_random_uuid(),
 reporter_id uuid not null default auth.uid() references auth.users on delete cascade,
 review_id uuid references public.reviews on delete set null,
 target text not null default 'review' check(target in ('review','reply')),
 reason text not null check(reason in ('spam','offensive','false','other')),
 details text check(length(details)<=500),
 status text not null default 'open' check(status in ('open','actioned','dismissed')),
 created_at timestamptz not null default now(), handled_at timestamptz,
 unique(reporter_id,review_id,target));
create index reports_queue on public.content_reports(status,created_at);
create index reports_review on public.content_reports(review_id);
alter table public.user_blocks enable row level security;
alter table public.content_reports enable row level security;
revoke all on public.user_blocks,public.content_reports from public,anon,authenticated;
grant select,delete,insert(blocked_id) on public.user_blocks to authenticated;
grant select,insert(review_id,target,reason,details) on public.content_reports to authenticated;
create policy own_blocks on public.user_blocks for all to authenticated using(blocker_id=auth.uid()) with check(blocker_id=auth.uid());
create policy own_reports on public.content_reports for select to authenticated using(reporter_id=auth.uid());
create policy submit_report on public.content_reports for insert to authenticated with check(
 reporter_id=auth.uid() and status='open' and
 case when target='review' then exists(select from public.reviews r where r.id=review_id and r.user_id<>auth.uid())
 else exists(select from public.review_replies a where a.review_id=content_reports.review_id and a.author_id<>auth.uid()) end);
create policy blocked_reviews on public.reviews as restrictive for select to authenticated
 using(user_id not in (select blocked_id from public.user_blocks));
create policy blocked_replies on public.review_replies as restrictive for select to authenticated
 using(author_id is null or author_id not in (select blocked_id from public.user_blocks));

create function private.unlink_block() returns trigger language plpgsql security definer set search_path='' as $$
begin
 delete from public.follows where (follower_id,followee_id) in ((new.blocker_id,new.blocked_id),(new.blocked_id,new.blocker_id));
 return new;
end $$;
create trigger unlink_block after insert on public.user_blocks for each row execute function private.unlink_block();
create function private.can_connect(other_id uuid) returns boolean language sql stable security definer set search_path='' as $$
 select not exists(select from public.user_blocks where (blocker_id,blocked_id) in ((auth.uid(),other_id),(other_id,auth.uid())))
$$;
revoke all on function private.can_connect(uuid) from public,anon;
grant execute on function private.can_connect(uuid) to authenticated;
create policy prevent_refollow on public.follows as restrictive for insert to authenticated with check(private.can_connect(followee_id));
create function public.blocked_users() returns table(id uuid,display_name text) language sql stable security definer set search_path='' as $$
 select p.id,p.display_name from public.user_blocks b join public.profiles p on p.id=b.blocked_id where blocker_id=auth.uid() order by b.created_at desc
$$;

create table private.posting_bans(user_id uuid primary key references auth.users on delete cascade,created_at timestamptz not null default now());
alter table private.posting_bans enable row level security;
revoke all on private.posting_bans from public,anon,authenticated;
-- Reject common abusive terms and spam before publication, including older clients.
create function private.check_submission() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if exists(select from private.posting_bans where user_id=auth.uid()) then
  raise exception 'posting_disabled' using errcode='42501';
 end if;
 if regexp_replace(lower(new.body),'[ـًٌٍَُِّْ]','','g') ~ '(\m(fuck|shit|bitch|كسختك|قحبة|منيوك|كسمك|شرموطة)\M|https?://.*https?://)' then
  raise exception 'content_rejected' using errcode='23514';
 end if;
 return new;
end $$;
create trigger filter_body before insert or update on public.reviews for each row execute function private.check_submission();
create trigger filter_reply before insert or update on public.review_replies for each row execute function private.check_submission();

create function public.admin_reports() returns table(id uuid,reporter text,reason text,details text,body text,photo_path text,video_path text,target text,created_at timestamptz)
 language plpgsql stable security definer set search_path='' as $$
begin
 perform private.require_admin();
 return query select c.id,p.display_name,c.reason,c.details,case when c.target='reply' then a.body else r.body end,
 case when c.target='review' then r.photo_path end,case when c.target='review' then r.video_path end,c.target,c.created_at
 from public.content_reports c join public.profiles p on p.id=c.reporter_id left join public.reviews r on r.id=c.review_id
 left join public.review_replies a on a.review_id=r.id where c.status='open' order by c.created_at;
end $$;
create function public.admin_handle_report(p_id uuid,p_action text) returns void language plpgsql security definer set search_path='' as $$
declare item public.content_reports;
begin
 perform private.require_admin();
 select * into strict item from public.content_reports where id=p_id and status='open' for update;
 if p_action='dismiss' then
 update public.content_reports set status='dismissed',handled_at=now() where id=p_id;
 elsif p_action in ('remove','suspend') and item.review_id is not null then
 if p_action='suspend' then
  insert into private.posting_bans(user_id)
  select case when item.target='reply' then a.author_id else r.user_id end
  from public.reviews r left join public.review_replies a on a.review_id=r.id
  where r.id=item.review_id on conflict do nothing;
 end if;
 update public.content_reports set status='actioned',handled_at=now() where review_id=item.review_id and status='open' and (item.target='review' or target='reply');
 if item.target='review' then delete from public.reviews where id=item.review_id;
 else delete from public.review_replies where review_id=item.review_id; end if;
 else raise exception 'invalid action'; end if;
end $$;
revoke all on function public.admin_reports(),public.admin_handle_report(uuid,text),public.blocked_users() from public,anon;
grant execute on function public.admin_reports(),public.admin_handle_report(uuid,text),public.blocked_users() to authenticated;
create or replace function private.friend_by_code(p_code text)
returns table(id uuid, display_name text, points integer)
language sql stable security definer set search_path = '' as $$
  select p.id,p.display_name,p.points from public.profiles p
  where (select auth.uid()) is not null and p.friend_code = upper(btrim(p_code))
    and char_length(btrim(p_code))=6 and private.can_connect(p.id);
$$;
create or replace function public.leaderboard_month()
returns table (user_id uuid, display_name text, points bigint, rank bigint)
language sql stable security definer set search_path = '' as $$
  with m as (
    select l.user_id, sum(l.amount)::bigint as pts
      from public.points_ledger l
     where l.created_at >= date_trunc('month', now())
     group by l.user_id
  ), ranked as (
    select m.user_id, m.pts, rank() over (order by m.pts desc) as rnk from m
  )
  select r.user_id, p.display_name, r.pts, r.rnk
    from ranked r join public.profiles p on p.id = r.user_id
   where (r.rnk <= 10 or r.user_id = auth.uid()) and not exists(select from public.user_blocks b where b.blocker_id=auth.uid() and b.blocked_id=r.user_id)
   order by r.rnk, p.display_name;
$$;
