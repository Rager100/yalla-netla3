-- Only venues the owner added (owner: "the places I didn't add"). The 29 Zayouna places imported
-- from OpenStreetMap on 2026-12-11 leave the app. Hidden, not deleted: one has a registered
-- owner, and any of them can be shown again from "Hidden places".
update public.places set is_active = false where is_active and id in (
  'nara-zayouna', 'mandi-hadramout-zayouna', 'lees-zayouna', 'faleh-abu-al-amba-zayouna',
  'fried-chicken-zayouna', 'al-ibtisam-zayouna', 'casper-gambinis-zayouna', 'kfc-zayouna',
  'tannourine-zayouna', 'alali-lebanon-zayouna', 'jad-zayouna', 'vibes-zayouna',
  'chef-hassan-steakhouse-zayouna', 'lahm-bi-ajeen-rubaie', 'picasso-zayouna', '99-grill-zayouna',
  'mandi-bawabat-alyaman-zayouna', 'bab-baghdad-zayouna', 'gus-walia-zayouna', 'mandi-alwaha-zayouna',
  'falafel-abu-qamja-zayouna', 'shawarma-alabdali-zayouna', 'super-sauce-zayouna', 'baghdad-land-zayouna',
  'zayouna-mall', 'iraqi-cinema-zayouna-mall', 'dream-city-mall-zayouna', 'iraqi-cinema-dream-city',
  'discovery-club-zayouna');
