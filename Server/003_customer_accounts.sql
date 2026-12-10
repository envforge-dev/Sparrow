BEGIN;
CREATE TABLE customers (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 email text UNIQUE NOT NULL CHECK (length(email) BETWEEN 3 AND 254),
 password_hash text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE customer_sessions (
 token_hash text PRIMARY KEY,
 customer_id uuid NOT NULL REFERENCES customers ON DELETE CASCADE,
 expires_at timestamptz NOT NULL
);
CREATE INDEX customer_sessions_expiry ON customer_sessions(expires_at);
CREATE TABLE auth_rate (
 key text NOT NULL,
 bucket timestamptz NOT NULL,
 attempts integer NOT NULL CHECK(attempts>0),
 PRIMARY KEY(key,bucket)
);
COMMIT;
