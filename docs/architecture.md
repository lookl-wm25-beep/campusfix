# CampusFix implementation

Reference: the supplied 13-slide CampusFix presentation. Flutter implements the student and maintenance staff modules with the blue/white visual treatment, rounded form fields, report cards and bottom navigation shown in the screenshots. Phone hardware frames are not part of the UI.

## Scope and explicit decisions

- Student: university account login, Google login integration, own reports, QR/manual campus location selection, issue submission with photo, pending-report edits, status/history/photos, points and voucher redemption, profile edit and password change.
- Maintenance: staff login, workload dashboard, assigned report search and status filters, report details, progress notes, before/after uploads, completion, profile and password change.
- The deck mentions administrators in the introduction but defines only Student and Maintenance in its navigation and member assignments. No third admin UI is invented. Accounts and location catalog are provisioned through seed/administrative database operations.
- New reports go to the staff member with the fewest unfinished reports. Assignment is serialized inside the submission transaction. This policy is an implementation assumption because the deck does not specify an assignment workflow.
- One accepted report earns 10 points, matching the Rewards screenshot. A stable submission key prevents retrying a request from earning points twice. This does not attempt to detect separate intentionally duplicated reports.
- Pending reports can be edited by their author. In-progress reports are read-only to students. Staff may move pending or in-progress reports to completed only with before/after evidence. Completed reports are immutable.
- Profile name and phone are editable. Email, department, role and university ID remain university-managed to preserve account identity.
- Passwords require 8 characters. Password changes revoke all sessions. No public staff registration or self-service role promotion exists.
- Voucher redemption issues a unique code. Merchant checkout / voucher consumption is outside the screens and scope supplied; codes are stored and displayed but there is no merchant validation portal yet.

## Architecture

Flutter → authenticated HTTPS REST API (Node/Express) → PostgreSQL.
An authenticated WebSocket sends refresh events to the affected student and assigned staff only. The client reconnects automatically and refetches lists after reconnect. REST remains authoritative. A single API process is supported; use shared pub/sub before deploying multiple replicas.

The mobile app contains no database password. Session tokens are random 256-bit values stored with Flutter secure storage; only SHA-256 hashes live in PostgreSQL. Passwords use salted scrypt. Every report and photo request verifies ownership or assignment. Queries use parameter binding. Mutations use row locks and version checks; redemption and report creation have idempotency keys.

Photos are restricted to PNG/JPEG signatures and 5 MB each. For this coursework implementation, PostgreSQL stores photo bytes in `report_photos` so database backups preserve complete reports and access control remains centralized. A larger deployment should move photos to private object storage while retaining authorization in the API.

## ERD

```mermaid
erDiagram
  users ||--o{ sessions : authenticates
  users ||--o{ reports : submits_or_is_assigned
  categories ||--o{ reports : classifies
  locations ||--o{ reports : locates
  reports ||--o{ report_photos : includes
  reports ||--o{ report_history : records
  users ||--o{ report_history : updates
  users ||--o{ point_transactions : earns_or_spends
  reports ||--o| point_transactions : awards
  rewards ||--o{ redemptions : redeemed_as
  users ||--o{ redemptions : owns
  redemptions ||--|| point_transactions : deducts
```

## API

All endpoints except `/health` and login require `Authorization: Bearer <token>`.

| Method | Path | Purpose |
| --- | --- | --- |
| GET | /health | Database connectivity |
| POST | /auth/login | Email, password, role |
| POST | /auth/google | Verify Google ID token against configured client ID and pre-provisioned student |
| POST | /auth/logout | Revoke current session |
| GET/PATCH | /me | Read profile / update name and phone |
| POST | /me/password | Change password and revoke sessions |
| GET | /catalog | Categories and registered campus locations |
| GET | /locations/resolve?code=… | Validate exact registered QR payload |
| GET/POST | /reports | Visible reports / submit multipart report |
| GET/PATCH | /reports/:id | Details and history / edit pending report |
| PATCH | /reports/:id/repair | Multipart status, notes, version, optional before/after photos |
| GET | /reports/:id/photos/:kind | Authenticated image bytes |
| GET | /rewards | Student points, reward catalog and owned vouchers |
| POST | /rewards/:id/redeem | Transactional redemption with request_key |
| WS | /events | First message `{ "token": "…" }`, then connected/refresh events |

## Validation

`npm test` uses PGlite (the PostgreSQL engine compiled to WASM) to exercise real SQL constraints and HTTP handlers without requiring a local PostgreSQL server. It is not a substitute for deployment testing against your configured PostgreSQL instance. Flutter widget tests cover login validation, staff search, reward eligibility and API errors.

`npm run test:postgres` runs the same suite against the PostgreSQL server configured in `.env`. It creates and removes a uniquely named test schema, leaving the application's reports and accounts unchanged.

Real-device camera, operating-system permissions, university Google OAuth, physical QR labels, HTTPS hosting and merchant acceptance must be tested in the target environment.

Implementation references: [node-postgres transactions](https://node-postgres.com/features/transactions), [mobile_scanner](https://pub.dev/packages/mobile_scanner), [image_picker](https://pub.dev/packages/image_picker).
