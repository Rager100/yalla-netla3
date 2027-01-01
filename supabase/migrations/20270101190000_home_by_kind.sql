-- Home page grouped by kind (arrangement A, approved by the owner). Each venue shows once.
-- The "plans" and "offers" rows stay as the owner saved them. Old layout in the backup below.
create table if not exists private.backup_20270101_home_layout as select * from public.app_settings;
alter table private.backup_20270101_home_layout enable row level security;

update public.app_settings s set updated_at = now(), data = jsonb_set(s.data, '{sections}', (
  select jsonb_agg(coalesce(n.row, (select o from jsonb_array_elements(s.data->'sections') o where o->>'id' = n.id),
                            jsonb_build_object('id', n.id, 'visible', true)) order by n.pos)
  from (values
    (1, 'plans', null::jsonb),
    (2, 'top', '{"id":"top","visible":true,"title":"أكل وقهوة","title_en":"Food and coffee","cards":[{"place_id":"mulino-yarmouk"},{"place_id":"0186a490-25e8-4171-af43-d35f7e431f86"}]}'),
    (3, 'nearby', '{"id":"nearby","visible":true,"title":"رياضة ولعب","title_en":"Sports and play","cards":[{"place_id":"41d587fa-8872-4438-b02a-1b8e244d7da1"},{"place_id":"c3773433-a44d-46b5-b504-f4cd996d838c"}]}'),
    (4, 'areas', '{"id":"areas","visible":true,"title":"صحة وعناية","title_en":"Health and care","columns":2,"cards":[{"place_id":"yas-studio"},{"place_id":"6e13c9ab-19a3-4444-9d55-cfeba878d785"}]}'),
    (5, 'banners', null), (6, 'events', null), (7, 'offers', null),
    (8, 'recent', null), (9, 'ask', null), (10, 'moods', null)
  ) n(pos, id, row)))
where s.id = 1;
