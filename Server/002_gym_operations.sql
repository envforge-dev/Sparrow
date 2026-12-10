BEGIN;
CREATE TABLE walk_in_sales (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 gym_id text NOT NULL REFERENCES gyms,
 stock_id bigint NOT NULL REFERENCES stock,
 staff_id text NOT NULL,
 quantity integer NOT NULL CHECK (quantity BETWEEN 1 AND 20),
 total_paise bigint NOT NULL CHECK (total_paise > 0),
 receipt_reference text NOT NULL CHECK (length(receipt_reference) BETWEEN 1 AND 100),
 request_key uuid NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE (gym_id, receipt_reference),
 UNIQUE (staff_id, request_key)
);
CREATE TABLE gym_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 gym_id text NOT NULL REFERENCES gyms,
 staff_id text NOT NULL,
 paused boolean NOT NULL,
 reason text NOT NULL CHECK (length(reason) BETWEEN 1 AND 200),
 created_at timestamptz NOT NULL DEFAULT now()
);

CREATE FUNCTION record_walk_in(
 p_gym text, p_recipe text, p_staff text, p_quantity integer,
 p_receipt text, p_key uuid
) RETURNS walk_in_sales LANGUAGE plpgsql AS $$
DECLARE sale walk_in_sales; pack stock; price integer; old_hold orders;
BEGIN
 IF p_quantity NOT BETWEEN 1 AND 20 OR length(p_receipt) NOT BETWEEN 1 AND 100 THEN
   RAISE EXCEPTION 'Invalid sale quantity or receipt' USING ERRCODE='P0001';
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('walk-in:' || p_staff || ':' || p_key::text, 0));
 SELECT * INTO sale FROM walk_in_sales WHERE staff_id=p_staff AND request_key=p_key;
 IF FOUND THEN
   IF sale.gym_id<>p_gym OR sale.quantity<>p_quantity OR sale.receipt_reference<>p_receipt
      OR NOT EXISTS(SELECT 1 FROM stock WHERE id=sale.stock_id AND recipe_id=p_recipe) THEN
     RAISE EXCEPTION 'Sale key already used' USING ERRCODE='P0001';
   END IF;
   RETURN sale;
 END IF;
 PERFORM 1 FROM gyms WHERE id=p_gym AND NOT paused FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Gym pickup is paused or unavailable' USING ERRCODE='P0001'; END IF;
 SELECT price_paise INTO price FROM recipes WHERE id=p_recipe AND approved;
 IF NOT FOUND THEN RAISE EXCEPTION 'Meal unavailable' USING ERRCODE='P0001'; END IF;
 FOR old_hold IN
   SELECT o.* FROM orders o JOIN stock s ON s.id=o.stock_id
   WHERE o.gym_id=p_gym AND s.recipe_id=p_recipe AND o.status='pending'
     AND o.expires_at<=now()
   ORDER BY o.id FOR UPDATE OF o SKIP LOCKED
 LOOP
   UPDATE stock SET held=held-old_hold.quantity WHERE id=old_hold.stock_id;
   UPDATE orders SET status='expired' WHERE id=old_hold.id;
 END LOOP;
 SELECT * INTO pack FROM stock
 WHERE gym_id=p_gym AND recipe_id=p_recipe AND NOT quarantined
   AND use_by>now() AND on_hand-held>=p_quantity
 ORDER BY use_by,id LIMIT 1 FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Insufficient eligible stock' USING ERRCODE='P0001'; END IF;
 INSERT INTO walk_in_sales(gym_id,stock_id,staff_id,quantity,total_paise,receipt_reference,request_key)
 VALUES(p_gym,pack.id,p_staff,p_quantity,price::bigint*p_quantity,p_receipt,p_key) RETURNING * INTO sale;
 UPDATE stock SET on_hand=on_hand-p_quantity WHERE id=pack.id;
 INSERT INTO stock_events(stock_id,actor,action,quantity) VALUES(pack.id,p_staff,'walk_in',p_quantity);
 RETURN sale;
END $$;

CREATE FUNCTION set_gym_pause(p_gym text,p_staff text,p_paused boolean,p_reason text)
 RETURNS gyms LANGUAGE plpgsql AS $$
DECLARE gym gyms;
BEGIN
 UPDATE gyms SET paused=p_paused WHERE id=p_gym AND paused IS DISTINCT FROM p_paused RETURNING * INTO gym;
 IF FOUND THEN
   INSERT INTO gym_events(gym_id,staff_id,paused,reason) VALUES(p_gym,p_staff,p_paused,p_reason);
 ELSE
   SELECT * INTO gym FROM gyms WHERE id=p_gym;
   IF NOT FOUND THEN RAISE EXCEPTION 'Gym unavailable' USING ERRCODE='P0001'; END IF;
 END IF;
 RETURN gym;
END $$;
COMMIT;
