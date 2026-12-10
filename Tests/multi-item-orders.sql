BEGIN;
DO $$
DECLARE purchase orders; replica orders; key uuid:=gen_random_uuid(); code uuid;
 pickup timestamptz:=now()+interval '20 minutes';
BEGIN
 INSERT INTO stock(gym_id,recipe_id,lot,use_by,on_hand)
 VALUES('indiranagar','oats','EXTRA-OATS',now()+interval '2 days',2);
 BEGIN
   PERFORM reserve_cart('cart-test','indiranagar','{"oats":4,"paneer":2}',pickup,gen_random_uuid());
   RAISE EXCEPTION 'Invalid cart was accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE 'P0001' THEN NULL;
 END;
 IF EXISTS(SELECT 1 FROM stock WHERE held>0) THEN
   RAISE EXCEPTION 'Partial cart reservation leaked';
 END IF;
 purchase:=reserve_cart('cart-test','indiranagar','{"paneer":1,"oats":4}',pickup,key);
 replica:=reserve_cart('cart-test','indiranagar','{"oats":4,"paneer":1}',pickup,key);
 IF replica.id<>purchase.id OR purchase.quantity<>5 OR purchase.total_paise<>84500
    OR (SELECT count(*) FROM order_allocations WHERE order_id=purchase.id)<>3
    OR (SELECT held FROM stock WHERE lot='DEMO-3')<>3
    OR (SELECT held FROM stock WHERE lot='EXTRA-OATS')<>1 THEN
   RAISE EXCEPTION 'Cart pricing, replay or oldest-first allocation failed';
 END IF;
 UPDATE orders SET provider_link='cart-test-link' WHERE id=purchase.id;
 IF accept_payment(purchase.id,'cart-test-link','cart-test-payment',84500)<>'paid' THEN
   RAISE EXCEPTION 'Cart payment not accepted';
 END IF;
 SELECT pickup_code INTO code FROM orders WHERE id=purchase.id;
 UPDATE orders SET pickup_at=now()-interval '1 minute' WHERE id=purchase.id;
 replica:=redeem_pack(code,'indiranagar','staff');
 IF replica.status<>'collected'
    OR (SELECT on_hand FROM stock WHERE lot='DEMO-1')<>0
    OR (SELECT on_hand FROM stock WHERE lot='DEMO-3')<>0
    OR (SELECT on_hand FROM stock WHERE lot='EXTRA-OATS')<>1
    OR (SELECT on_hand FROM stock WHERE lot='DEMO-2')<>4 THEN
   RAISE EXCEPTION 'Cart handover must consume all allocated stock in the selected gym only';
 END IF;
 purchase:=reserve_cart('late-cart','indiranagar','{"oats":1}',pickup,gen_random_uuid());
 UPDATE orders SET expires_at=now()-interval '1 second',provider_link='late-cart-link' WHERE id=purchase.id;
 IF accept_payment(purchase.id,'late-cart-link','late-cart-payment',14900)<>'refund_required'
    OR EXISTS(SELECT 1 FROM stock WHERE held>0) THEN
   RAISE EXCEPTION 'Late payment did not release the remaining inventory';
 END IF;
END $$;
ROLLBACK;
