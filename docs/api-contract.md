# API contract

The contract the Flutter parent app and the on-device child agent rely on.
Both clients live under `apps/`; the backend is the Django project under
`backend/`.

## Base URL

| Client | Default | Override |
|---|---|---|
| Parent app | `http://127.0.0.1:8000` | `--dart-define=API_BASE_URL=...` |
| Child agent | `http://10.0.2.2:8000` (Android emulator host) | `--dart-define=API_BASE_URL=http://<lan-ip>:8000` |

## Authentication

| Caller | Header |
|---|---|
| Parent app | `Authorization: Bearer <access token>` |
| Child agent | `Authorization: Device <device id>.<secret>` |

Parent tokens come from `POST /api/auth/login/` (`access` + `refresh`). When an
access token expires the parent app refreshes once with
`POST /api/auth/token/refresh/` and retries the request. The pair is stored on
the device, so reopening the app resumes the session by calling
`GET /api/auth/me/` with the saved access token. A child credential is issued
once by `POST /api/pairing/redeem/` and stored on the device; a revoked
credential answers `401`/`403`, and the child returns to pairing.

Developers may set `DISABLE_AUTH=1` in `backend/.env` to treat requests
without an `Authorization` header as a shared demo user. Device credentials and
parent Bearer tokens are still checked first, so a signed-in parent sees their
own family and child uploads keep their device attribution. Test runs always use
real permissions.

## Lists and pagination

All list endpoints use page-number pagination (25 per page, `?page_size=` up to
100) and return:

```json
{ "count": 2, "next": null, "previous": null, "results": [ ... ] }
```

Both clients unwrap `results` and follow `next` until it is `null`, so the UI
never silently stops at the first 25 items. The parent client rewrites absolute
`next` URLs to the configured base URL.

## Parent endpoints

| Method | Path | Purpose |
|---|---|---|
| `POST` | `/api/auth/register/` | Create the parent account |
| `POST` | `/api/auth/login/` | Issue the JWT pair and return the user |
| `POST` | `/api/auth/token/refresh/` | Refresh an access token |
| `GET`/`PATCH` | `/api/auth/me/` | Read or update name, email, phone, `push_notifications_enabled`, `email_summary_enabled` and `email_summary_frequency` (`daily`/`weekly`) |
| `POST` | `/api/auth/change-password/` | Change the password (min 8 characters) |
| `POST` | `/api/auth/password-reset/` | Email a single-use reset code (`{"email": "..."}`) |
| `POST` | `/api/auth/password-reset/confirm/` | Redeem `{email, token, new_password}` |
| `POST` | `/api/auth/delete-account/` | Delete the account after `{password}` confirmation |
| `GET` | `/api/devices/` | List the family's devices |
| `POST` | `/api/devices/monitoring/` | Pause/resume all active devices with `{"enabled": false\|true}` |
| `POST` | `/api/devices/<id>/revoke/` | Unlink a device |
| `POST` | `/api/pairing/codes/` | Issue a `GL-XXXX-XXXX` code (10 min TTL), its QR payload and remaining seconds |
| `GET`/`PATCH` | `/api/devices/<id>/rule/` | Read or update the monitoring rule |
| `GET` | `/api/events/` | Event history (`category`, `risk_level`, `device`) |
| `GET` | `/api/alerts/` | Alerts (`status`, `risk_level`, `device`) |
| `GET`/`PATCH` | `/api/alerts/<id>/` | Read an alert or set `status: "resolved"` |

## Child endpoints

| Method | Path | Purpose |
|---|---|---|
| `POST` | `/api/pairing/redeem/` | Exchange a code for a device credential |
| `GET` | `/api/device/rule/` | Fetch the rule that applies to this device |
| `POST` | `/api/device/rule/ack/` | Record the applied rule `version` |
| `POST` | `/api/events/` | Upload a moderation decision |

### Redeem

```json
{ "code": "GL-ABCD-EFGH", "name": "Alex phone", "platform": "android" }
```

The response is `{ "device": { ... }, "credential": "<id>.<secret>" }`. The
plaintext secret is shown once. Code issuance returns `id`, `code`,
`qr_payload` (the same code, rendered as a QR image by the parent app),
`expires_at`, `expires_in_seconds` and `created_at`. The parent shows a live
countdown and progress bar, and can retry issuance at any time.

### Monitoring rule

```json
{
  "sensitivity": "standard",
  "sample_interval_seconds": 7,
  "monitored_packages": ["com.google.android.youtube"],
  "app_controls": {
    "com.google.android.youtube": {
      "start_minute": 960,
      "end_minute": 1200,
      "daily_limit_minutes": 90
    }
  },
  "version": 4,
  "acknowledged_version": 3,
  "needs_acknowledgement": true,
  "control_explanations": [
    "com.google.android.youtube: checks this app from 4:00 PM to 8:00 PM; pauses after 1 hour 30 minutes a day."
  ],
  "monitoring_enabled": true
}
```

`monitoring_enabled` mirrors the device's pause state. When it is `false`, the
child stops sampling and ignores local start requests until the parent resumes
monitoring with `POST /api/devices/monitoring/`.

`sensitivity` is `low`, `standard` or `strict`; the parent UI labels these Low,
Balanced and Strict. The child maps them to a local decision threshold
(0.60, 0.40 and 0.25) and clamps the sample interval to 5–10 seconds. After
applying a rule the child POSTs `{ "version": 4 }` to the ack endpoint.

The child polls the rule every minute while running, so parent changes take
effect without restarting the app.

#### Per-app controls

`app_controls` is keyed by monitored package and validated by the backend:

| Field | Meaning |
|---|---|
| `start_minute` / `end_minute` | Optional allowed window, in minutes from midnight (`0`–`1440`); both must be present and `start_minute < end_minute`. |
| `daily_limit_minutes` | Optional monitoring budget, `1`–`1440` minutes per calendar day. |

A control is ignored (not rejected) when its package is no longer in
`monitored_packages`, so turning an app off does not require deleting its
preferences. `control_explanations` is a read-only, plain-language summary both
apps display instead of re-deriving the wording.

The child checks these controls every 15 seconds, counts sampled time against
the foreground app, and stops protection outside a window or once a daily limit
is reached. When Android Usage access is not granted (or on desktop), time is
counted against every configured app so limits fail closed. The child can open
Usage access settings from the app; unpairing clears saved app usage along with
the queued events and cached rule.

### Event upload

```json
{
  "event_id": "11111111-1111-4111-8111-111111111111",
  "occurred_at": "2026-11-18T10:30:00Z",
  "category": "sexual",
  "risk_level": "high",
  "probability": 0.93,
  "threshold": 0.4,
  "decision_reason": "visual",
  "warning_shown": true,
  "details": { "model": "moderator_int8", "label": "unsafe" }
}
```

`event_id` is a client-generated UUID and makes the upload idempotent; a repeat
returns `200` instead of `201`. Uploading an event also creates the matching
alert, which the parent app lists and can mark resolved.

## Offline and resilience

The child writes each event to `SharedPreferences` **before** calling
`POST /api/events/`. If the request fails, the event stays queued with an
exponential backoff (30 seconds to 5 minutes) and is replayed automatically.
Rules are cached too: when `GET /api/device/rule/` is unreachable the child
keeps applying the last saved rule and shows an offline banner with the number
of queued reports. Unpairing clears both the queue and the cached rule.

The parent retries failed `GET` requests once (network errors and HTTP 5xx) and
exposes a `ApiSyncStatus` snapshot to the UI. The dashboard shows the last
successful sync time, an offline state, and a **Retry** action. No mutation is
retried automatically, so writes are never duplicated.

## Email summaries

`email_summary_enabled` controls whether a parent receives a digest;
`email_summary_frequency` selects `daily` (last 24 hours) or `weekly` (last 7
days). Digests are produced by `python manage.py send_email_summaries`, which
accepts `--frequency daily|weekly`, `--user-id <id>` and `--dry-run`. Schedule it
with cron or Windows Task Scheduler; no in-process worker is required. Empty
windows send no email. See `docs/scheduling.md` for example schedules.
