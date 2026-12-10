BEGIN;
CREATE TABLE gyms (
 id text PRIMARY KEY, name text NOT NULL, address text NOT NULL,
 hours text NOT NULL, members_only boolean NOT NULL DEFAULT false,
 paused boolean NOT NULL DEFAULT false
);
CREATE TABLE recipes (
 id text PRIMARY KEY, name text NOT NULL, collection text NOT NULL,
 diet text NOT NULL, portion_grams integer CHECK(portion_grams > 0),
 price_paise integer NOT NULL CHECK(price_paise > 0),
 approved boolean NOT NULL DEFAULT false
);
CREATE TABLE stock (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 gym_id text NOT NULL REFERENCES gyms, recipe_id text NOT NULL REFERENCES recipes,
 lot text NOT NULL, use_by timestamptz NOT NULL,
 on_hand integer NOT NULL CHECK(on_hand >= 0),
 held integer NOT NULL DEFAULT 0 CHECK(held >= 0 AND held <= on_hand),
 quarantined boolean NOT NULL DEFAULT false, UNIQUE(gym_id, recipe_id, lot)
);
CREATE INDEX stock_allocation ON stock(gym_id, recipe_id, use_by, id);
CREATE TABLE orders (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), customer text NOT NULL,
 gym_id text NOT NULL REFERENCES gyms, stock_id bigint NOT NULL REFERENCES stock,
 quantity integer NOT NULL CHECK(quantity BETWEEN 1 AND 20),
 total_paise bigint NOT NULL CHECK(total_paise > 0),
 expires_at timestamptz NOT NULL, pickup_at timestamptz NOT NULL,
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','expired','paid','collected','refund_required')),
 checkout_key uuid NOT NULL, pickup_code uuid UNIQUE,
 provider_link text UNIQUE, checkout_url text, provider_payment text UNIQUE,
 UNIQUE(customer, checkout_key)
);
CREATE TABLE stock_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, stock_id bigint NOT NULL REFERENCES stock,
 actor text NOT NULL, action text NOT NULL, quantity integer NOT NULL,
 recorded_at timestamptz NOT NULL DEFAULT now()
);
CREATE FUNCTION reserve_pack(p_customer text, p_gym text, p_recipe text,
 p_quantity integer, p_pickup timestamptz, p_key uuid) RETURNS orders
 LANGUAGE plpgsql AS $$
DECLARE pack stock; item recipes; result orders; expired_order orders;
BEGIN
 IF p_quantity NOT BETWEEN 1 AND 20 OR p_pickup <= now() OR p_pickup > now() + interval '1 day' THEN
   RAISE EXCEPTION 'Invalid quantity or pickup time' USING ERRCODE = 'P0001';
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(p_customer || ':' || p_key::text, 0));
 SELECT * INTO result FROM orders WHERE customer=p_customer AND checkout_key=p_key;
 IF FOUND THEN
   IF result.gym_id <> p_gym OR result.quantity <> p_quantity OR result.pickup_at <> p_pickup
      OR NOT EXISTS (SELECT 1 FROM stock WHERE id=result.stock_id AND recipe_id=p_recipe) THEN
     RAISE EXCEPTION 'Checkout key already used' USING ERRCODE='P0001';
   END IF;
   RETURN result;
 END IF;
 PERFORM 1 FROM gyms WHERE id=p_gym AND NOT paused FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Gym unavailable' USING ERRCODE='P0001'; END IF;
 SELECT * INTO item FROM recipes WHERE id=p_recipe AND approved;
 IF NOT FOUND THEN RAISE EXCEPTION 'Meal unavailable' USING ERRCODE='P0001'; END IF;
 FOR expired_order IN
   SELECT o.* FROM orders o JOIN stock s ON s.id=o.stock_id
    WHERE o.gym_id=p_gym AND s.recipe_id=p_recipe AND o.status='pending'
      AND o.expires_at <= now() ORDER BY o.id FOR UPDATE OF o SKIP LOCKED
 LOOP
   UPDATE stock SET held=held-expired_order.quantity WHERE id=expired_order.stock_id;
   UPDATE orders SET status='expired' WHERE id=expired_order.id;
 END LOOP;
 SELECT * INTO pack FROM stock
 WHERE gym_id=p_gym AND recipe_id=p_recipe AND NOT quarantined
   AND use_by > p_pickup + interval '15 minutes' AND on_hand-held >= p_quantity
 ORDER BY use_by,id LIMIT 1 FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Insufficient eligible stock' USING ERRCODE='P0001'; END IF;
 UPDATE stock SET held=held+p_quantity WHERE id=pack.id;
 INSERT INTO orders(customer,gym_id,stock_id,quantity,total_paise,expires_at,pickup_at,checkout_key)
 VALUES(p_customer,p_gym,pack.id,p_quantity,item.price_paise::bigint*p_quantity,
        least(now()+interval '10 minutes', p_pickup),p_pickup,p_key) RETURNING * INTO result;
 INSERT INTO stock_events(stock_id,actor,action,quantity) VALUES(pack.id,p_customer,'reserve',p_quantity);
 RETURN result;
END $$;
CREATE FUNCTION redeem_pack(p_code uuid, p_gym text, p_actor text) RETURNS orders
 LANGUAGE plpgsql AS $$
DECLARE result orders; pack stock;
BEGIN
 SELECT * INTO result FROM orders WHERE pickup_code=p_code AND gym_id=p_gym FOR UPDATE;
 IF NOT FOUND OR result.status <> 'paid' OR now() < result.pickup_at
    OR now() >= result.pickup_at + interval '15 minutes' THEN
   RAISE EXCEPTION 'Pickup unavailable' USING ERRCODE='P0001';
 END IF;
 PERFORM 1 FROM gyms WHERE id=p_gym AND NOT paused FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Gym unavailable' USING ERRCODE='P0001'; END IF;
 SELECT * INTO pack FROM stock WHERE id=result.stock_id FOR UPDATE;
 IF pack.quarantined OR pack.use_by <= now() THEN
   RAISE EXCEPTION 'Batch unavailable' USING ERRCODE='P0001';
 END IF;
 UPDATE stock SET on_hand=on_hand-result.quantity, held=held-result.quantity WHERE id=pack.id;
 UPDATE orders SET status='collected', pickup_code=NULL WHERE id=result.id RETURNING * INTO result;
 INSERT INTO stock_events(stock_id,actor,action,quantity) VALUES(pack.id,p_actor,'pickup',result.quantity);
 RETURN result;
END $$;
CREATE FUNCTION accept_payment(p_order uuid,p_link text,p_payment text,p_amount bigint)
 RETURNS text LANGUAGE plpgsql AS $$
DECLARE purchase orders; batch stock; gym_open boolean;
BEGIN
 SELECT * INTO purchase FROM orders WHERE id=p_order FOR UPDATE;
 IF NOT FOUND OR purchase.total_paise<>p_amount OR purchase.provider_link IS DISTINCT FROM p_link THEN
   RAISE EXCEPTION 'Payment reconciliation required' USING ERRCODE='P0001';
 END IF;
 IF purchase.provider_payment=p_payment THEN RETURN purchase.status; END IF;
 IF purchase.provider_payment IS NOT NULL THEN
   RAISE EXCEPTION 'Unexpected additional payment' USING ERRCODE='P0001';
 END IF;
 SELECT NOT paused INTO gym_open FROM gyms WHERE id=purchase.gym_id FOR SHARE;
 SELECT * INTO batch FROM stock WHERE id=purchase.stock_id FOR UPDATE;
 IF purchase.status='pending' AND purchase.expires_at>now() AND gym_open
    AND NOT batch.quarantined AND batch.use_by>purchase.pickup_at+interval '15 minutes' THEN
   UPDATE orders SET status='paid',provider_payment=p_payment,pickup_code=gen_random_uuid() WHERE id=p_order;
   RETURN 'paid';
 END IF;
 IF purchase.status='pending' THEN
   UPDATE stock SET held=held-purchase.quantity WHERE id=batch.id;
 END IF;
 UPDATE orders SET status='refund_required',provider_payment=p_payment WHERE id=p_order;
 RETURN 'refund_required';
END $$;
COMMIT;
