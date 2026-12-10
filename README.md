# Sparrowspoon

Native SwiftUI customers on iPhone, native SwiftUI inventory on Mac,
and gym pickup on mobile web. All use one versioned PostgreSQL API.

## Local setup

Create a disposable PostgreSQL database and load the schema and optional
development fixtures.

```sh
createdb sparrowspoon_dev
psql -X -v ON_ERROR_STOP=1 sparrowspoon_dev -f Server/schema.sql
psql -X -v ON_ERROR_STOP=1 sparrowspoon_dev -f Server/002_gym_operations.sql
psql -X -v ON_ERROR_STOP=1 sparrowspoon_dev -f Server/003_customer_accounts.sql
psql -X -v ON_ERROR_STOP=1 sparrowspoon_dev -f Server/004_stock_controls.sql
psql -X -v ON_ERROR_STOP=1 sparrowspoon_dev -f Server/demo.sql
psql -X -v ON_ERROR_STOP=1 sparrowspoon_dev -f Tests/transactions.sql
psql -X -v ON_ERROR_STOP=1 sparrowspoon_dev -f Tests/gym-operations.sql
psql -X -v ON_ERROR_STOP=1 sparrowspoon_dev -f Tests/stock-controls.sql
cd Server
npm install
cp .env.example .env
node --env-file=.env api.mjs
```

Use Node 20.6 or later for the environment-file switch. The migration
applies once on a new database. Demo gyms and approved demo meals are
fixtures. Never apply demo.sql to a production database.

Install XcodeGen from its official distribution, then run
`xcodegen generate` from the repository root. Open Sparrowspoon.xcodeproj.
Select scheme Sparrowspoon with an iPhone simulator or SparrowspoonOps
with My Mac. Both build from the SwiftUI sources in Apple/. Configure
the API URL using the Connection button. For the simulator and Mac use
http://localhost:8080. For a physical iPhone use a reachable HTTPS
staging URL. Keep merchant credentials out of the Apple targets.

## Pilot credentials and test payments

For isolated development, generate random 32-byte access tokens with
`openssl rand -hex 32`. Hash each complete token without a newline using
SHA-256. Set ACCESS_TOKENS_JSON to a JSON object keyed by each token hash.
Values contain an id and role. Gym staff also need a gyms array.
Provision a kitchen operator with role kitchen and a gym worker with role
staff and gyms containing indiranagar. Customers register or sign in from
the iPhone Account screen. Customer sessions expire after seven days.
Email verification and account recovery still need to be implemented.

Configure test-mode Razorpay keys and a webhook secret in Server/.env.
Point the provider's signed payment_link.paid webhook to the HTTPS
staging endpoint /v1/razorpay/webhook. The API only starts payment links
with test keys. Payment is accepted only when the signed webhook has
the matching order reference, link, INR amount and captured payment
status. A browser redirect alone cannot mark an order paid.

Create a customer account in the iPhone app. Choose a gym,
add an available pack and request a pickup time. Refresh Orders after
sandbox payment to get the pickup code. At the pickup time, open /staff,
enter the staff token, select an assigned gym and enter the pickup code. The API scopes
redemption to that gym and consumes the code atomically. The Mac inventory view shows on-hand and reserved stock after refresh.
Use Receive stock with an approved recipe ID, gym ID, lot and expiry to
record incoming packs, for example paneer at indiranagar.

## Verification and limits

Tests/transactions.sql covers duplicate reservation requests, last-pack
contention in sequence, incorrect amounts, wrong gym, duplicate
redemption, inventory isolation, expired stock and late-payment status.
Use a disposable development database. The additional gym-operations assertions cover receipt deduplication and
fridge holds. DATABASE_URL must point to a disposable fixture database
when running bash Tests/last-pack.sh, which exercises two concurrent
PostgreSQL sessions and consumes the test pack.

Profile launch and gym menu with Product → Profile. The SwiftUI app
registers MetricKit and logs report counts. On a supported device use
Debug → MetricKit → Simulate MetricKit Payloads to check registration.
Create local archives with Product → Archive, then inspect Organizer.
Track local Instruments results separately from field reports.

This is a pilot foundation. Staff operations provide inventory, receipt of incoming packs, manual code handover,
recording of paid in-person sales and location pause or resume with an audit reason.
The walk-in screen records an existing payment receipt. It does not collect payment.
In Mac Inventory, select a batch and open Batch controls for waste, recall
and affected-order lookup. Recalled batches immediately block sale and
handover. Staff must handle paid affected orders until automated refunds
and notifications are available. Remaining work
includes staff stock transfers, recipe review, availability schedules,
multi-product checkout, email verification, password recovery, full nutrition and
recipe seeds, recall notifications, automatic refunds
for refund_required orders, and reporting. No live payments or App Store
release are enabled. Use a supported Xcode and signed staging release to
verify native builds, field telemetry and the provider sandbox end to end.
