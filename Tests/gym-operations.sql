-- Run on a disposable database with both migrations and demo.sql applied.
BEGIN;
DO $$
DECLARE purchase orders; sale walk_in_sales; replay walk_in_sales;
 started timestamptz:=now()+interval '20 minutes'; key uuid:=gen_random_uuid(); affected gyms;
BEGIN
 purchase:=reserve_pack('customer','indiranagar','paneer',1,started,gen_random_uuid());
 BEGIN
   PERFORM record_walk_in('indiranagar','paneer','staff-a',1,'RECEIPT-1',key);
   RAISE EXCEPTION 'Reserved pack was sold at walk-in' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 UPDATE orders SET expires_at=now()-interval '1 second' WHERE id=purchase.id;
 sale:=record_walk_in('indiranagar','paneer','staff-a',1,'RECEIPT-1',key);
 replay:=record_walk_in('indiranagar','paneer','staff-a',1,'RECEIPT-1',key);
 IF sale.id<>replay.id OR sale.total_paise<>24900
    OR (SELECT on_hand FROM stock WHERE lot='DEMO-1')<>0
    OR (SELECT on_hand FROM stock WHERE lot='DEMO-2')<>4
    OR (SELECT status FROM orders WHERE id=purchase.id)<>'expired' THEN
   RAISE EXCEPTION 'Walk-in inventory isolation or idempotency failed';
 END IF;
 affected:=set_gym_pause('koramangala','staff-b',true,'Fridge temperature inspection');
 IF NOT affected.paused THEN RAISE EXCEPTION 'Fridge was not paused'; END IF;
 BEGIN
   PERFORM record_walk_in('koramangala','paneer','staff-b',1,'RECEIPT-2',gen_random_uuid());
   RAISE EXCEPTION 'Sale accepted at paused gym' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 PERFORM set_gym_pause('koramangala','staff-b',false,'Inspection finished');
 PERFORM record_walk_in('koramangala','paneer','staff-b',1,'RECEIPT-2',gen_random_uuid());
 BEGIN
   PERFORM record_walk_in('koramangala','paneer','staff-b',1,'RECEIPT-2',gen_random_uuid());
   RAISE EXCEPTION 'Duplicate receipt accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN unique_violation THEN NULL;
 END;
 IF (SELECT on_hand FROM stock WHERE lot='DEMO-2')<>3
    OR (SELECT count(*) FROM gym_events WHERE gym_id='koramangala')<>2 THEN
   RAISE EXCEPTION 'Fridge audit or receipt protection failed';
 END IF;
END $$;
ROLLBACK;
