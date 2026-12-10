BEGIN;
CREATE TABLE order_allocations (
 order_id uuid NOT NULL REFERENCES orders,
 stock_id bigint NOT NULL REFERENCES stock,
 quantity integer NOT NULL CHECK(quantity BETWEEN 1 AND 20),
 unit_price_paise bigint NOT NULL CHECK(unit_price_paise>0),
 PRIMARY KEY(order_id,stock_id)
);
CREATE INDEX order_allocations_stock ON order_allocations(stock_id,order_id);
INSERT INTO order_allocations(order_id,stock_id,quantity,unit_price_paise)
 SELECT id,stock_id,quantity,total_paise/quantity FROM orders;

CREATE FUNCTION release_order_inventory(p_order uuid,p_actor text,p_action text)
 RETURNS void LANGUAGE plpgsql AS $$
DECLARE line order_allocations;
BEGIN
 -- Call only after locking the order and confirming it still has a hold.
 FOR line IN SELECT * FROM order_allocations WHERE order_id=p_order ORDER BY stock_id LOOP
   UPDATE stock SET held=held-line.quantity WHERE id=line.stock_id;
   INSERT INTO stock_events(stock_id,actor,action,quantity)
    VALUES(line.stock_id,p_actor,p_action,line.quantity);
 END LOOP;
END $$;

CREATE FUNCTION expire_gym_orders(p_gym text)
 RETURNS void LANGUAGE plpgsql AS $$
DECLARE expired_order orders;
BEGIN
 FOR expired_order IN SELECT * FROM orders WHERE gym_id=p_gym AND status='pending'
    AND expires_at<=now() ORDER BY id FOR UPDATE SKIP LOCKED
 LOOP
   PERFORM release_order_inventory(expired_order.id,expired_order.customer,'expire');
   UPDATE orders SET status='expired' WHERE id=expired_order.id;
 END LOOP;
END $$;

CREATE FUNCTION reserve_cart(p_customer text,p_gym text,p_items jsonb,p_pickup timestamptz,p_key uuid)
 RETURNS orders LANGUAGE plpgsql AS $$
DECLARE pack stock; item recipes; result orders; entry record;
 needed integer; take_count integer; pack_count integer; first_pack bigint;
 total bigint:=0; allocations jsonb:='[]'::jsonb; existing jsonb;
BEGIN
 IF jsonb_typeof(p_items) IS DISTINCT FROM 'object' THEN
   RAISE EXCEPTION 'Invalid cart' USING ERRCODE='P0001';
 END IF;
 FOR entry IN SELECT key,value FROM jsonb_each(p_items) LOOP
   IF entry.key !~ '^[a-z0-9-]{1,64}$' OR jsonb_typeof(entry.value)<>'number'
      OR entry.value::text !~ '^([1-9]|1[0-9]|20)$' THEN
     RAISE EXCEPTION 'Invalid item or quantity' USING ERRCODE='P0001';
   END IF;
 END LOOP;
 SELECT COALESCE(sum(value::integer),0)::integer INTO pack_count FROM jsonb_each_text(p_items);
 IF pack_count NOT BETWEEN 1 AND 20 THEN
   RAISE EXCEPTION 'Cart must contain 1 to 20 packs' USING ERRCODE='P0001';
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(p_customer || ':' || p_key::text,0));
 SELECT * INTO result FROM orders WHERE customer=p_customer AND checkout_key=p_key;
 IF FOUND THEN
   SELECT jsonb_object_agg(recipe_id,quantity) INTO existing FROM (
     SELECT s.recipe_id,sum(a.quantity)::integer AS quantity FROM order_allocations a
       JOIN stock s ON s.id=a.stock_id WHERE a.order_id=result.id GROUP BY s.recipe_id
   ) items;
   IF result.gym_id<>p_gym OR result.pickup_at<>p_pickup OR existing IS DISTINCT FROM p_items THEN
     RAISE EXCEPTION 'Checkout key already used' USING ERRCODE='P0001';
   END IF;
   RETURN result;
 END IF;
 IF p_pickup<=now() OR p_pickup>now()+interval '1 day' THEN
   RAISE EXCEPTION 'Invalid pickup time' USING ERRCODE='P0001';
 END IF;
 PERFORM 1 FROM gyms WHERE id=p_gym AND NOT paused FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Gym unavailable' USING ERRCODE='P0001'; END IF;
 PERFORM expire_gym_orders(p_gym);
 -- Lock candidate rows in a stable order before allocating earliest expiry.
 PERFORM id FROM stock WHERE gym_id=p_gym AND p_items ? recipe_id AND NOT quarantined
   AND use_by>p_pickup+interval '15 minutes' ORDER BY id FOR UPDATE;
 FOR entry IN SELECT key,value FROM jsonb_each_text(p_items) ORDER BY key LOOP
   needed:=entry.value::integer;
   SELECT * INTO item FROM recipes WHERE id=entry.key AND approved;
   IF NOT FOUND THEN RAISE EXCEPTION 'Meal unavailable' USING ERRCODE='P0001'; END IF;
   FOR pack IN SELECT * FROM stock WHERE gym_id=p_gym AND recipe_id=item.id
       AND NOT quarantined AND use_by>p_pickup+interval '15 minutes' AND on_hand>held
       ORDER BY use_by,id
   LOOP
     take_count:=least(needed,pack.on_hand-pack.held);
     UPDATE stock SET held=held+take_count WHERE id=pack.id;
     first_pack:=COALESCE(first_pack,pack.id);
     allocations:=allocations || jsonb_build_array(jsonb_build_object(
       'stock_id',pack.id,'quantity',take_count,'unit_price_paise',item.price_paise));
     total:=total+take_count::bigint*item.price_paise;
     needed:=needed-take_count;
     EXIT WHEN needed=0;
   END LOOP;
   IF needed>0 THEN RAISE EXCEPTION 'Insufficient eligible stock' USING ERRCODE='P0001'; END IF;
 END LOOP;
 INSERT INTO orders(customer,gym_id,stock_id,quantity,total_paise,expires_at,pickup_at,checkout_key)
 VALUES(p_customer,p_gym,first_pack,pack_count,total,least(now()+interval '10 minutes',p_pickup),p_pickup,p_key)
 RETURNING * INTO result;
 INSERT INTO order_allocations(order_id,stock_id,quantity,unit_price_paise)
 SELECT result.id,a.stock_id,a.quantity,a.unit_price_paise
 FROM jsonb_to_recordset(allocations) AS a(stock_id bigint,quantity integer,unit_price_paise bigint);
 INSERT INTO stock_events(stock_id,actor,action,quantity)
 SELECT a.stock_id,p_customer,'reserve',a.quantity FROM order_allocations a WHERE a.order_id=result.id;
 RETURN result;
END $$;

CREATE OR REPLACE FUNCTION reserve_pack(p_customer text,p_gym text,p_recipe text,
 p_quantity integer,p_pickup timestamptz,p_key uuid)
 RETURNS orders LANGUAGE sql AS $$
 SELECT reserve_cart(p_customer,p_gym,jsonb_build_object(p_recipe,p_quantity),p_pickup,p_key)
$$;

CREATE OR REPLACE FUNCTION accept_payment(p_order uuid,p_link text,p_payment text,p_amount bigint)
 RETURNS text LANGUAGE plpgsql AS $$
DECLARE purchase orders; gym_open boolean; invalid_batch boolean;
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
 PERFORM s.id FROM stock s JOIN order_allocations a ON a.stock_id=s.id
   WHERE a.order_id=p_order ORDER BY s.id FOR UPDATE OF s;
 SELECT EXISTS(SELECT 1 FROM stock s JOIN order_allocations a ON a.stock_id=s.id
   WHERE a.order_id=p_order AND (s.quarantined OR s.use_by<=purchase.pickup_at+interval '15 minutes'))
   INTO invalid_batch;
 IF purchase.status='pending' AND purchase.expires_at>now() AND gym_open AND NOT invalid_batch THEN
   UPDATE orders SET status='paid',provider_payment=p_payment,pickup_code=gen_random_uuid() WHERE id=p_order;
   RETURN 'paid';
 END IF;
 IF purchase.status='pending' THEN
   PERFORM release_order_inventory(p_order,purchase.customer,'release_after_payment');
 END IF;
 UPDATE orders SET status='refund_required',provider_payment=p_payment WHERE id=p_order;
 RETURN 'refund_required';
END $$;

CREATE OR REPLACE FUNCTION redeem_pack(p_code uuid,p_gym text,p_actor text)
 RETURNS orders LANGUAGE plpgsql AS $$
DECLARE result orders; line record;
BEGIN
 SELECT * INTO result FROM orders WHERE pickup_code=p_code AND gym_id=p_gym FOR UPDATE;
 IF NOT FOUND OR result.status<>'paid' OR now()<result.pickup_at
   OR now()>=result.pickup_at+interval '15 minutes' THEN
   RAISE EXCEPTION 'Pickup unavailable' USING ERRCODE='P0001';
 END IF;
 PERFORM 1 FROM gyms WHERE id=p_gym AND NOT paused FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Gym unavailable' USING ERRCODE='P0001'; END IF;
 FOR line IN SELECT s.id,s.quarantined,s.use_by,a.quantity FROM stock s JOIN order_allocations a ON a.stock_id=s.id
    WHERE a.order_id=result.id ORDER BY s.id FOR UPDATE OF s
 LOOP
   IF line.quarantined OR line.use_by<=now() THEN
     RAISE EXCEPTION 'Batch unavailable' USING ERRCODE='P0001';
   END IF;
   UPDATE stock SET on_hand=on_hand-line.quantity,held=held-line.quantity WHERE id=line.id;
   INSERT INTO stock_events(stock_id,actor,action,quantity) VALUES(line.id,p_actor,'pickup',line.quantity);
 END LOOP;
 UPDATE orders SET status='collected',pickup_code=NULL WHERE id=result.id RETURNING * INTO result;
 RETURN result;
END $$;
CREATE OR REPLACE FUNCTION record_walk_in(
 p_gym text, p_recipe text, p_staff text, p_quantity integer,
 p_receipt text, p_key uuid
) RETURNS walk_in_sales LANGUAGE plpgsql AS $$
DECLARE sale walk_in_sales; pack stock; price integer;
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
 PERFORM 1 FROM gyms WHERE id=p_gym AND NOT paused FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Gym pickup is paused or unavailable' USING ERRCODE='P0001'; END IF;
 SELECT price_paise INTO price FROM recipes WHERE id=p_recipe AND approved;
 IF NOT FOUND THEN RAISE EXCEPTION 'Meal unavailable' USING ERRCODE='P0001'; END IF;
 PERFORM expire_gym_orders(p_gym);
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

COMMIT;
