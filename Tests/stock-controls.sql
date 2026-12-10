BEGIN;
DO $$
DECLARE batch stock; blocked orders; code uuid; pickup timestamptz:=now()+interval '20 minutes';
BEGIN
 SELECT * INTO batch FROM stock WHERE lot='DEMO-2';
 batch:=control_stock(batch.id,'operator','waste',1,'Damaged package');
 IF batch.on_hand<>3 THEN RAISE EXCEPTION 'Waste did not reduce inventory'; END IF;
 blocked:=reserve_pack('test-customer','koramangala','paneer',1,pickup,gen_random_uuid());
 UPDATE orders SET provider_link='recall-test-link' WHERE id=blocked.id;
 IF accept_payment(blocked.id,'recall-test-link','recall-test-payment',24900)<>'paid' THEN
   RAISE EXCEPTION 'Test payment not accepted';
 END IF;
 SELECT pickup_code INTO code FROM orders WHERE id=blocked.id;
 UPDATE orders SET pickup_at=now()-interval '1 minute' WHERE id=blocked.id;
 BEGIN
   PERFORM control_stock(batch.id,'operator','waste',3,'Test reserved stock');
   RAISE EXCEPTION 'Waste consumed a paid reserved pack' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 batch:=control_stock(batch.id,'operator','recall',0,'Supplier recall');
 IF NOT batch.quarantined THEN RAISE EXCEPTION 'Recall failed'; END IF;
 BEGIN
   PERFORM redeem_pack(code,'koramangala','staff');
   RAISE EXCEPTION 'Recalled pack was handed over' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 BEGIN
   PERFORM reserve_pack('other-customer','koramangala','paneer',1,pickup,gen_random_uuid());
   RAISE EXCEPTION 'Recalled stock was reserved' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
END $$;
ROLLBACK;
