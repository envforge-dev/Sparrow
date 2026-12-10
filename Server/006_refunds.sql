BEGIN;
ALTER TABLE orders ADD COLUMN refund_id text UNIQUE,
 ADD COLUMN refund_status text CHECK(refund_status IN ('pending','processed','failed')),
 ADD COLUMN refund_attempts integer NOT NULL DEFAULT 0,
 ADD COLUMN refund_next_at timestamptz NOT NULL DEFAULT now();
CREATE INDEX orders_refund_queue ON orders(refund_next_at,id) WHERE status='refund_required';
COMMIT;
