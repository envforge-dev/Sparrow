BEGIN;
ALTER TABLE stock_events ADD COLUMN reason text;

CREATE FUNCTION control_stock(
 p_stock bigint, p_actor text, p_action text, p_quantity integer, p_reason text
) RETURNS stock LANGUAGE plpgsql AS $$
DECLARE batch stock;
BEGIN
 IF p_reason IS NULL OR length(trim(p_reason)) NOT BETWEEN 1 AND 200 THEN
   RAISE EXCEPTION 'A reason is required' USING ERRCODE='P0001';
 END IF;
 SELECT * INTO batch FROM stock WHERE id=p_stock FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Batch unavailable' USING ERRCODE='P0001'; END IF;
 IF p_action='recall' THEN
   IF batch.quarantined THEN RETURN batch; END IF;
   UPDATE stock SET quarantined=true WHERE id=batch.id RETURNING * INTO batch;
   p_quantity:=0;
 ELSIF p_action='waste' THEN
   IF p_quantity IS NULL OR p_quantity<1 OR p_quantity>batch.on_hand-batch.held THEN
     RAISE EXCEPTION 'Only unreserved packs can be recorded as waste' USING ERRCODE='P0001';
   END IF;
   UPDATE stock SET on_hand=on_hand-p_quantity WHERE id=batch.id RETURNING * INTO batch;
 ELSE
   RAISE EXCEPTION 'Unknown stock action' USING ERRCODE='P0001';
 END IF;
 INSERT INTO stock_events(stock_id,actor,action,quantity,reason)
 VALUES(batch.id,p_actor,p_action,p_quantity,trim(p_reason));
 RETURN batch;
END $$;
COMMIT;
