-- The last made-up venue (owner: "remove the fake places"). Its menu, trial bookings and the
-- App Review owner's membership go with it; all are in private.backup_20261220_demo_* and
-- private.backup_20261221_*.
delete from public.places where id = 'rooftop-zayouna' and is_demo;
