#!/usr/bin/env bash
# Run only against a fresh development database with demo data.
set -euo pipefail
: "${DATABASE_URL:?Set DATABASE_URL to a disposable test database}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At >"$tmp/online" 2>&1 <<'SQL' &
BEGIN;
SELECT id FROM reserve_pack('race-customer','indiranagar','paneer',1,
 now()+interval '20 minutes',gen_random_uuid());
SELECT pg_sleep(1);
COMMIT;
SQL
online=$!
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -At >"$tmp/walk" 2>&1 <<'SQL' &
SELECT id FROM record_walk_in('indiranagar','paneer','race-staff',1,'RACE-RECEIPT',gen_random_uuid());
SQL
walk=$!
online_status=0
walk_status=0
wait "$online" || online_status=$?
wait "$walk" || walk_status=$?
if [[ $online_status -eq 0 && $walk_status -ne 0 ]]; then
  rg -q 'Insufficient eligible stock' "$tmp/walk" || grep -q 'Insufficient eligible stock' "$tmp/walk"
elif [[ $walk_status -eq 0 && $online_status -ne 0 ]]; then
  rg -q 'Insufficient eligible stock' "$tmp/online" || grep -q 'Insufficient eligible stock' "$tmp/online"
else
  cat "$tmp/online" "$tmp/walk"
  echo "Expected exactly one successful sale or reservation." >&2
  exit 1
fi
echo "Online reservation and walk-in sale did not double-claim the last pack."
