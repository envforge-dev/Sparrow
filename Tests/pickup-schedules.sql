BEGIN;
DO $$
DECLARE slot record; purchase orders; replay orders;
 key uuid:=gen_random_uuid();
BEGIN
 SELECT * INTO slot FROM gym_pickup_slots('indiranagar','2026-12-14 05:40+05:30') LIMIT 1;
 IF slot.start_at IS DISTINCT FROM TIMESTAMPTZ '2026-12-14 06:00+05:30'
 OR slot.end_at IS DISTINCT FROM TIMESTAMPTZ '2026-12-14 06:15+05:30' THEN
   RAISE EXCEPTION 'Pickup slot does not use the configured Bengaluru start and duration';
 END IF;
 IF EXISTS(SELECT 1 FROM gym_pickup_slots('indiranagar','2026-12-14 21:45+05:30')
   WHERE start_at < TIMESTAMPTZ '2026-12-15 00:00+05:30') THEN
   RAISE EXCEPTION 'A slot was offered after gym pickup closed';
 END IF;
 BEGIN
   PERFORM set_pickup_hours('indiranagar',1,361,1320);
   RAISE EXCEPTION 'Nonaligned hours were accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 PERFORM set_pickup_hours('indiranagar',day,0,1440) FROM generate_series(1,7) AS days(day);
 SELECT * INTO slot FROM gym_pickup_slots('indiranagar') LIMIT 1;
 BEGIN
   PERFORM reserve_scheduled_cart('schedule-test','indiranagar','{"paneer":1}',
      slot.start_at+interval '1 minute',gen_random_uuid());
   RAISE EXCEPTION 'Off-grid checkout succeeded' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 purchase:=reserve_scheduled_cart('schedule-test','indiranagar','{"paneer":1}',slot.start_at,key);
 PERFORM set_gym_pause('indiranagar','operator',true,'Fridge maintenance');
 IF EXISTS(SELECT 1 FROM gym_pickup_slots('indiranagar')) THEN
   RAISE EXCEPTION 'A paused gym showed pickup times';
 END IF;
 replay:=reserve_scheduled_cart('schedule-test','indiranagar','{"paneer":1}',slot.start_at,key);
 IF replay.id<>purchase.id THEN RAISE EXCEPTION 'Identical checkout replay lost its order'; END IF;
 BEGIN
   PERFORM reserve_scheduled_cart('other-customer','indiranagar','{"oats":1}',slot.start_at,gen_random_uuid());
   RAISE EXCEPTION 'New checkout at paused gym succeeded' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
END $$;
ROLLBACK;
