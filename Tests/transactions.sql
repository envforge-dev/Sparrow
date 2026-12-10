-- Run on a disposable database after schema.sql and demo.sql.
BEGIN;
DO $$
DECLARE first_order orders; replay orders; code uuid; state text;
 pickup timestamptz:= now()+interval '20 minutes';
 key uuid:=gen_random_uuid();
 other_order orders;
BEGIN
 first_order:=reserve_pack('customer-1','indiranagar','paneer',1,pickup,key);
 replay:=reserve_pack('customer-1','indiranagar','paneer',1,pickup,key);
 IF first_order.id<>replay.id OR first_order.total_paise<>24900 THEN
   RAISE EXCEPTION 'Reservation replay or price mismatch';
 END IF;
 BEGIN
   PERFORM reserve_pack('customer-2','indiranagar','paneer',1,pickup,gen_random_uuid());
   RAISE EXCEPTION 'Last pack was double-reserved' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 UPDATE orders SET provider_link='test-link' WHERE id=first_order.id;
 BEGIN
   PERFORM accept_payment(first_order.id,'test-link','test-payment',1);
   RAISE EXCEPTION 'Incorrect amount was accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 state:=accept_payment(first_order.id,'test-link','test-payment',24900);
 IF state<>'paid' OR accept_payment(first_order.id,'test-link','test-payment',24900)<>'paid' THEN
   RAISE EXCEPTION 'Payment replay failed';
 END IF;
 SELECT pickup_code INTO code FROM orders WHERE id=first_order.id;
 UPDATE orders SET pickup_at=now()-interval '1 minute' WHERE id=first_order.id;
 BEGIN
   PERFORM redeem_pack(code,'koramangala','staff-2');
   RAISE EXCEPTION 'Incorrect gym was accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 replay:=redeem_pack(code,'indiranagar','staff-1');
 IF replay.status<>'collected' OR (SELECT on_hand FROM stock WHERE lot='DEMO-1')<>0
    OR (SELECT on_hand FROM stock WHERE lot='DEMO-2')<>4 THEN
   RAISE EXCEPTION 'Handover or location stock mismatch';
 END IF;
 BEGIN
   PERFORM redeem_pack(code,'indiranagar','staff-1');
   RAISE EXCEPTION 'Duplicate handover accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 other_order:=reserve_pack('customer-2','koramangala','paneer',1,pickup,gen_random_uuid());
 UPDATE orders SET provider_link='late-link',expires_at=now()-interval '1 second'
   WHERE id=other_order.id;
 IF accept_payment(other_order.id,'late-link','late-payment',24900)<>'refund_required'
    OR (SELECT held FROM stock WHERE lot='DEMO-2')<>0 THEN
   RAISE EXCEPTION 'Late payment must release its hold and require refund';
 END IF;
 UPDATE stock SET use_by=now()-interval '1 second' WHERE lot='DEMO-2';
 BEGIN
    PERFORM reserve_pack('customer-2','koramangala','paneer',1,pickup,gen_random_uuid());
    RAISE EXCEPTION 'Expired stock was reserved' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
END $$;
ROLLBACK;
