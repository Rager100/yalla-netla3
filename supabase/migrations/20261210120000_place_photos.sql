-- Photo gallery per place + starter photos for the seeded places.
-- Photos are from Unsplash (free to use under the Unsplash License) and are
-- placeholders until each venue uploads its own pictures.

alter table public.places add column if not exists gallery text[] not null default '{}';

-- Venue staff may manage their own gallery (RLS still limits rows to their place).
grant update (gallery) on public.places to authenticated;

update public.places set
  cover_url = 'https://images.unsplash.com/photo-1599487488170-d11ec9c172f0',
  gallery = array[
    'https://images.unsplash.com/photo-1599487488170-d11ec9c172f0',
    'https://images.unsplash.com/photo-1603360946369-dc9bb6258143',
    'https://images.unsplash.com/photo-1555939594-58d7cb561ad1'
  ]
where id = 'grill-karrada';

update public.places set
  cover_url = 'https://images.unsplash.com/photo-1559339352-11d035aa65de',
  gallery = array[
    'https://images.unsplash.com/photo-1559339352-11d035aa65de',
    'https://images.unsplash.com/photo-1495474472287-4d71bcdd2085',
    'https://images.unsplash.com/photo-1501339847302-ac426a4a7cbb'
  ]
where id = 'tigris-cafe';

update public.places set
  cover_url = 'https://images.unsplash.com/photo-1561651823-34feb02250e4',
  gallery = array[
    'https://images.unsplash.com/photo-1561651823-34feb02250e4',
    'https://images.unsplash.com/photo-1592861956120-e524fc739696',
    'https://images.unsplash.com/photo-1555396273-367ea4eb4db5'
  ]
where id = 'sham-restaurant';

update public.places set
  name = 'صالة ألعاب',
  type_label = 'ألعاب وترفيه',
  tags = '{مجموعات,"ألعاب إلكترونية",عائلي}',
  moods = '{youth,family,night}',
  cover_url = 'https://images.unsplash.com/photo-1511882150382-421056c89033',
  gallery = array[
    'https://images.unsplash.com/photo-1511882150382-421056c89033',
    'https://images.unsplash.com/photo-1550745165-9bc0b252726f',
    'https://images.unsplash.com/photo-1542751371-adc38448a05e'
  ]
where id = 'escape-mansour';

update public.places set
  cover_url = 'https://images.unsplash.com/photo-1521017432531-fbd92d768814',
  gallery = array[
    'https://images.unsplash.com/photo-1521017432531-fbd92d768814',
    'https://images.unsplash.com/photo-1497935586351-b67a49e012bf',
    'https://images.unsplash.com/photo-1453614512568-c4024d13c247'
  ]
where id = 'study-cafe-arasat';

update public.places set
  cover_url = 'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4',
  gallery = array[
    'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4',
    'https://images.unsplash.com/photo-1544025162-d76694265947',
    'https://images.unsplash.com/photo-1529692236671-f1f6cf9683ba'
  ]
where id = 'rooftop-zayouna';

update public.places set photo_count = coalesce(array_length(gallery, 1), 0) where cardinality(gallery) > 0;
