BEGIN;
CREATE TABLE gym_pickup_hours (
 gym_id text NOT NULL REFERENCES gyms,
 weekday integer NOT NULL CHECK(weekday BETWEEN 1 AND 7),
 open_minute integer NOT NULL CHECK(open_minute BETWEEN 0 AND 1425),
 close_minute integer NOT NULL CHECK(close_minute BETWEEN 15 AND 1440),
 CHECK (open_minute % 15=0 AND close_minute % 15=0 AND close_minute-open_minute>=15),
 PRIMARY KEY(gym_id,weekday)
);

CREATE FUNCTION gym_pickup_slots(p_gym text,p_as_at timestamptz DEFAULT now())
 RETURNS TABLE(start_at timestamptz,end_at timestamptz) LANGUAGE sql STABLE AS $$
 SELECT candidate,candidate+interval '15 minutes'
 FROM generate_series(
   date_bin(interval '15 minutes',p_as_at+interval '15 minutes',TIMESTAMPTZ '2000-01-01 00:00:00+05:30'),
   p_as_at+interval '1 day',interval '15 minutes'
 ) AS slots(candidate)
 CROSS JOIN LATERAL (
   SELECT candidate AT TIME ZONE 'Asia/Kolkata' AS local_start
 ) local_clock
 JOIN gym_pickup_hours h ON h.gym_id=p_gym AND h.weekday=extract(isodow FROM local_start)
 JOIN gyms g ON g.id=h.gym_id AND NOT g.paused
 WHERE candidate>=p_as_at+interval '15 minutes'
   AND extract(hour FROM local_start)*60+extract(minute FROM local_start)>=h.open_minute
   AND extract(hour FROM local_start)*60+extract(minute FROM local_start)+15<=h.close_minute
 ORDER BY candidate
$$;

CREATE FUNCTION set_pickup_hours(p_gym text,p_weekday integer,p_open integer,p_close integer)
 RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 PERFORM 1 FROM gyms WHERE id=p_gym FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Gym unavailable' USING ERRCODE='P0001'; END IF;
 IF p_weekday IS NULL OR p_weekday NOT BETWEEN 1 AND 7
   OR ((p_open IS NULL) <> (p_close IS NULL))
   OR (p_open IS NOT NULL AND (p_open<0 OR p_close>1440 OR p_close-p_open<15
       OR p_open%15<>0 OR p_close%15<>0)) THEN
   RAISE EXCEPTION 'Use 15-minute boundaries and an end after the start' USING ERRCODE='P0001';
 END IF;
 IF p_open IS NULL THEN
   DELETE FROM gym_pickup_hours WHERE gym_id=p_gym AND weekday=p_weekday;
 ELSE
   INSERT INTO gym_pickup_hours VALUES(p_gym,p_weekday,p_open,p_close)
   ON CONFLICT(gym_id,weekday) DO UPDATE SET open_minute=EXCLUDED.open_minute,close_minute=EXCLUDED.close_minute;
 END IF;
END $$;

CREATE FUNCTION reserve_scheduled_cart(
 p_customer text,p_gym text,p_items jsonb,p_pickup timestamptz,p_key uuid
) RETURNS orders LANGUAGE plpgsql AS $$
BEGIN
 -- Keep lock order consistent with reserve_cart and allow an identical retry
 -- to recover an existing payment link even after its slot is no longer listed.
 PERFORM pg_advisory_xact_lock(hashtextextended(p_customer || ':' || p_key::text,0));
 IF EXISTS(SELECT 1 FROM orders WHERE customer=p_customer AND checkout_key=p_key) THEN
   RETURN reserve_cart(p_customer,p_gym,p_items,p_pickup,p_key);
 END IF;
 PERFORM 1 FROM gyms WHERE id=p_gym FOR UPDATE;
 IF NOT FOUND OR NOT EXISTS(SELECT 1 FROM gym_pickup_slots(p_gym) WHERE start_at=p_pickup)
 THEN RAISE EXCEPTION 'That pickup slot is unavailable. Choose another time.' USING ERRCODE='P0001'; END IF;
 RETURN reserve_cart(p_customer,p_gym,p_items,p_pickup,p_key);
END $$;
COMMIT;
