# TYLO Backend — Phase 1 (Driver Pre-Registration)

NestJS + Prisma + PostgreSQL. Serves the driver app and the admin panel.

Everything here survives into Phase 2 — the schema, the auth stack, the
storage layer and the notification layer are the MVP's, not a throwaway.

## Run it

No client credentials are needed. `SMS_PROVIDER=console` prints OTP codes to
the log and MinIO stands in for S3, so the whole flow works offline.

```bash
cp .env.example .env
npm install
npm run db:up          # postgres + redis + minio
npm run prisma:migrate
npm run prisma:seed    # 2 cities + an admin user
npm run start:dev
```

- API — `http://localhost:3000/api/v1`
- Swagger — `http://localhost:3000/api/docs`
- MinIO console — `http://localhost:9001` (minioadmin / minioadmin)

Sign in as a driver: `POST /api/v1/auth/otp/request`, read the six-digit code
from the server log, then `POST /api/v1/auth/otp/verify`.

## Endpoints

| Area | Route |
|---|---|
| Auth | `POST auth/otp/request` · `auth/otp/verify` · `auth/refresh` · `auth/logout` |
| Application | `GET preregistration/me` · `PUT personal-info` · `PUT vehicle` · `POST submit` |
| Documents | `GET documents` · `POST documents/:type/upload-url` · `POST documents/:type/complete` |
| Referrals | `GET referrals/me` |
| Devices | `POST devices` · `DELETE devices/:token` |
| Account | `GET account/me` · `PATCH account/locale` · `DELETE account` |
| Cities | `GET cities` (public) |
| Admin | `POST admin/auth/login` · `GET admin/preregistrations[/export/:id]` · review · analytics · broadcasts |
| Ops | `GET /health` · `GET /health/ready` |

`GET preregistration/me` is the contract the mobile client routes off. It
returns `status` and `nextStep`, and the client obeys them rather than
tracking its own position — drivers abandon onboarding mid-upload and return
days later from a push notification.

## Decisions worth knowing

**OTP codes are stored as SHA-256 digests** and compared in constant time.
Attempts are capped per challenge and issuance is capped per destination,
independently of the IP throttler, so one phone number cannot be used to burn
SMS credit from many addresses.

**Waitlist positions come from a Postgres sequence**, not `MAX()+1`.
Concurrent submits cannot collide, and a number is never reused — a driver who
sees `#1,247` keeps it.

**Documents never transit the API.** The client PUTs directly to S3 with a
presigned URL whose signature pins content-length, so a client cannot presign
a 2MB upload and stream 2GB. Admin views are presigned GETs expiring in five
minutes, so a shared screenshot does not leak a permanent URL.

**Refresh tokens are opaque and rotated.** Only their digest is stored, and
the presented token is revoked as its replacement is issued.

**Admin role is read from the database on every request**, never trusted from
the token, so a demotion takes effect before the 8-hour token expires.

**Account deletion is mandatory** (App Store 5.1.1(v)) and two-phase: sessions
and push die immediately, data purges after `ACCOUNT_PURGE_DAYS`, and S3
objects are deleted explicitly because the database does not know about them.

**Config fails fast.** The process refuses to boot in production with console
messaging stubs or an S3 endpoint override.

## Tests

```bash
npm test
```

Covers the two pieces where a subtle bug is expensive and invisible: the
onboarding step machine (must never rewind a driver's position or duplicate a
completed step) and CSV escaping (a driver can put `=HYPERLINK(...)` in their
surname, and Excel will execute it when the client opens the export).

## Open items

- **No SMS provider is chosen.** Not named in the SOW, the estimate or either
  project plan, yet OTP gates every registration. Twilio is wired behind
  `SMS_PROVIDER=twilio`; the account and its recurring cost are the client's.
- `EMAIL_PROVIDER=ses` is not implemented — only the console adapter.
- Cron jobs run on every replica. With more than one ECS task, move them
  behind an advisory lock or a scheduled task definition.
