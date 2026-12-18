# GuardianLens

**On-device, AI-assisted screen-content moderation for child online safety on Android.**

GuardianLens is an end-to-end parental-safety system made up of a Flutter parent application, a Flutter + native Android child-agent application, and a shared Django REST backend. The child agent samples the screen only in parent-approved applications, classifies frames on-device with a compact TensorFlow Lite model, warns the child when harmful visual content is detected, and reports only minimal safety-event metadata to the parent.

> **Privacy by design:** screen frames are processed on the child's device. Frames and raw screen content are never uploaded to the backend.

---

## Table of Contents

- [Problem Statement](#problem-statement)
- [Proposed Solution](#proposed-solution)
- [Key Features](#key-features)
- [System Architecture](#system-architecture)
- [End-to-End Workflow](#end-to-end-workflow)
- [Technology Stack](#technology-stack)
- [Repository Structure](#repository-structure)
- [Getting Started](#getting-started)
  - [Prerequisites](#prerequisites)
  - [Backend Setup](#backend-setup)
  - [Parent Application Setup](#parent-application-setup)
  - [Child Agent Setup](#child-agent-setup)
- [Configuration](#configuration)
- [API Overview](#api-overview)
- [Testing](#testing)
- [Deployment](#deployment)
- [Security and Privacy](#security-and-privacy)
- [Current Limitations](#current-limitations)
- [Documentation](#documentation)
- [License](#license)

---

## Problem Statement

Children increasingly use smartphones for social media, video streaming, messaging and other algorithmically curated services. Conventional parental-control tools mainly operate at the level of applications, websites or screen time: a parent can block an app or limit how long it is used, but has little visibility into what is displayed *inside* an app they have chosen to allow.

This creates a content-level safety gap:

- **Harmful content appears inside permitted apps.** Recommendation feeds, videos, images and messages change continuously, so approving an app does not guarantee that every item shown in it is suitable for a child.
- **Harm is not only visual.** Inappropriate material can be carried as text embedded in images, such as captions, memes, slurs or chat screenshots. A visual-only filter can miss content that looks benign at pixel level.
- **Cloud-dependent moderation misses offline viewing.** Children can watch downloaded content or use apps while mobile data and Wi-Fi are disabled. A moderation service that relies on a live network connection cannot protect those moments.
- **Invasive monitoring creates privacy risks.** Uploading or retaining raw screen content is disproportionate for parental oversight and raises consent, trust and data-protection concerns.
- **Existing on-device filters are narrow.** Platform-provided safety features are typically limited to specific applications or content categories, leaving parents with a difficult choice between blocking an app entirely and trusting it without oversight.

There is therefore a need for an **on-device, transparent and privacy-conscious** system that evaluates the visual content of screens shown in arbitrary permitted Android applications, warns the child in real time, and gives parents minimal, actionable safety alerts even when the device is offline.

---

## Proposed Solution

GuardianLens addresses this gap through three cooperating components:

1. **Child agent (Android)** — pairs with a parent account, runs an authorised screen-capture and monitoring pipeline, classifies sampled frames locally with a TensorFlow Lite model, displays a clear warning when content is flagged, and queues minimal event metadata before uploading it to the backend.
2. **Parent application (Flutter)** — lets a parent or guardian register, manage multiple children, pair child devices using a QR code or manual pairing code, configure monitoring rules and per-app controls, review alerts and activity history, and export reports.
3. **Backend API (Django REST Framework)** — provides authentication, family-scoped access control, secure device pairing, versioned monitoring rules, idempotent event ingestion, alerts, child profiles and optional scheduled email summaries.

The system is designed around four principles:

- **On-device inference** — screen frames stay on the child's device.
- **Explicit authorisation and transparency** — monitoring requires consent and Android permissions, and the child sees warnings and a persistent capture notification.
- **Offline resilience** — detection and warnings continue without connectivity; queued events are synchronised when the network returns.
- **Least-privilege reporting** — the backend stores event metadata and alerts, not raw screenshots or screen recordings.

---

## Key Features

### Parent Application

- Parent registration, login, JWT session refresh, password change, password reset and account deletion.
- **Multi-child management** with dedicated child profiles and an **Add Child / Add Another Child** flow.
- Device pairing using a short-lived `GL-XXXX-XXXX` code with QR display and manual fallback.
- Dashboard showing protection status, alerts, activity trends and sync state.
- Alert list and alert detail views, including monitoring-stopped heartbeat alerts.
- Filterable activity history with CSV export.
- Monitoring controls: pause/resume, sensitivity levels, sampling interval, monitored applications, per-app schedules and daily limits.
- Settings for notifications, privacy, security, children's devices and child profiles.
- Truthful offline/sync indicators with manual retry.

### Child Agent

- Parent-led onboarding and pairing using **QR scan or manual code entry**.
- Android permission flow for screen capture, Usage Access, Accessibility Service and removal protection.
- Native `AccessibilityService` monitor that continues operating when the Flutter activity is closed.
- Periodic screen sampling in parent-selected applications only.
- On-device visual classification using a bundled int8 TensorFlow Lite model.
- Child-visible warning overlay with cooldown and perceptual-hash suppression for unchanged frames.
- Per-app allowed windows and daily usage limits enforced locally.
- Persistent offline event queue with exponential backoff and idempotent upload.
- **Removal protection** through Android Device Administration; Device Owner mode additionally calls `setUninstallBlocked`.
- **Reboot persistence** through a `BOOT_COMPLETED` / package-replaced receiver together with Android's accessibility-service rebinding.

### Backend

- JWT authentication for parents and hashed per-device credentials for child agents (`Authorization: Device <id>.<secret>`).
- Family-scoped data isolation for devices, events and alerts across multiple children.
- Single-use, expiring pairing codes stored as SHA-256 hashes.
- Versioned monitoring rules with acknowledgement tracking.
- Per-app controls validated by the backend, with plain-language control explanations.
- Idempotent moderation-event ingestion keyed by client-generated UUID.
- Derived heartbeat alerts when a monitored device stops checking in.
- Child-profile CRUD scoped to the owning parent.
- Optional daily/weekly email summaries via a Django management command.
- Health endpoint at `/api/health/` for deployment checks.

---

## System Architecture

```mermaid
flowchart LR
    subgraph Child["Child Agent (Android)"]
        UI[Flutter UI / Setup and Settings]
        CAP[MediaProjection Screen Capture]
        MON[Native Accessibility Monitor]
        TFL[TFLite Visual Classifier]
        Q[Offline Event Queue]
        PROT[Device Admin / Boot Receiver]
    end

    subgraph Parent["Parent Application (Flutter)"]
        PUI[Dashboard, Alerts, History, Settings]
        PAIR[QR / Code Pairing]
    end

    subgraph Backend["Django REST Backend"]
        AUTH[Auth and Family Scoping]
        RULES[Monitoring Rules]
        EVENTS[Moderation Events]
        ALERTS[Alerts and Heartbeat Checks]
        PROFILES[Child Profiles]
    end

    UI --> CAP --> TFL
    MON --> TFL
    TFL -->|Flagged event metadata| Q
    Q -->|HTTPS + device credential| EVENTS
    MON -->|Rule polling / heartbeat| RULES
    PROT --> MON
    PAIR -->|Pairing code| AUTH
    PUI -->|HTTPS + JWT| AUTH
    PUI --> ALERTS
    PUI --> PROFILES
    EVENTS --> ALERTS
    RULES --> MON
```

### Component Responsibilities

| Component | Responsibility |
|---|---|
| `apps/child_agent` | Android child agent: pairing, permissions, native monitoring, local inference, warning overlay, offline queue and removal protection. |
| `apps/parent_app` | Parent/guardian app: authentication, child profiles, pairing, monitoring configuration, dashboard, alerts, history and reports. |
| `backend/` | Shared Django REST API: accounts, families, devices, pairing codes, monitoring rules, moderation events, alerts and child profiles. |
| `apps/child_agent/assets/models` | Bundled int8 TFLite visual-moderation model and labels. |

---

## End-to-End Workflow

1. A parent registers or logs in to the parent application.
2. The parent adds a child profile and starts pairing to generate a short-lived `GL-XXXX-XXXX` code and QR payload.
3. The parent sets up the child's phone with the child agent, scanning the QR code or entering the code manually to redeem a device credential.
4. The parent grants the required permissions, enables removal protection, and then hands the phone to the child.
5. The parent selects monitored applications, sensitivity, sample interval, allowed windows and daily limits.
6. The child agent fetches the versioned monitoring rule, acknowledges it and begins authorised sampling.
7. Each sampled frame is classified locally. A flagged frame triggers the child warning and creates a minimal event.
8. The event is stored in the local queue first, then uploaded with a stable UUID and surfaced as an alert to the parent.
9. The child sends periodic heartbeats. If heartbeats stop, the backend can derive a monitoring-stopped alert for the parent.
10. If the device is offline, warnings still work locally and queued events are uploaded automatically when connectivity returns.

---

## Technology Stack

| Layer | Technologies |
|---|---|
| Parent application | Flutter, Dart, `http`, `shared_preferences`, `tflite_flutter` |
| Child agent | Flutter, Dart, Kotlin, Android Accessibility Service, MediaProjection, Device Administration, TensorFlow Lite / LiteRT, `mobile_scanner`, `google_mlkit_text_recognition` dependency, `image`, `uuid` |
| Backend | Python 3.13, Django 6.1, Django REST Framework, Simple JWT, `django-cors-headers`, `dj-database-url`, WhiteNoise, Gunicorn |
| Database | SQLite for local development; PostgreSQL (Amazon RDS) in deployment |
| Deployment | AWS Elastic Beanstalk, AWS CodePipeline / CodeBuild, CloudFront HTTPS ingress, `.ebextensions` |
| Testing and quality | Django test runner, Flutter test, `flutter analyze`, Gradle Kotlin compilation |

---

## Repository Structure

```text
GuardianLens/
├── apps/
│   ├── parent_app/                 # Flutter parent/guardian application
│   │   ├── lib/
│   │   │   ├── config/             # API base URL and paths
│   │   │   ├── models/             # Child profile models
│   │   │   ├── screens/            # Dashboard, pairing, alerts, settings, profiles
│   │   │   ├── services/           # API client, session store, child profiles
│   │   │   └── widgets/            # Shared UI components
│   │   ├── assets/                 # Branding assets
│   │   └── test/                   # Widget and unit tests
│   └── child_agent/                # Flutter + native Android child agent
│       ├── lib/
│       │   ├── config/             # API base URL and paths
│       │   ├── screens/            # Setup, QR scanner, moderation, settings
│       │   ├── services/           # API client, moderator, queue, cache, controls
│       │   └── widgets/            # Warning overlay and shared UI
│       ├── android/app/src/main/
│       │   ├── kotlin/.../         # Monitor service, capture, TFLite, protection
│       │   ├── res/xml/            # Accessibility and device-admin configs
│       │   └── AndroidManifest.xml
│       ├── assets/models/          # Bundled TFLite model and labels
│       └── test/                   # Unit and widget tests
├── backend/
│   ├── accounts/                   # Parent auth, profiles, email summaries
│   ├── alerts/                     # Alerts and monitoring-stopped derivation
│   ├── child_profiles/             # Parent-owned child profiles
│   ├── config/                     # Django settings, URLs and WSGI
│   ├── devices/                    # Device lifecycle, credentials, pause/resume
│   ├── moderation/                 # Moderation events and family scoping
│   ├── monitoring/                 # Rules, acknowledgements, heartbeat
│   ├── pairing/                    # Pairing-code issuance and redemption
│   ├── ensure_database.py          # Idempotent RDS database setup
│   └── manage.py
├── docs/                           # Design, implementation and evaluation reports
├── .ebextensions/                  # Elastic Beanstalk environment configuration
├── buildspec.yml                   # AWS CodeBuild specification
├── Procfile                        # Gunicorn process definition
├── requirements.txt                # Python dependencies
└── README.md
```

---

## Getting Started

### Prerequisites

- **Python 3.13** and `pip`
- **Flutter SDK** compatible with each app's `pubspec.yaml`:
  - Parent app: Dart SDK `^3.12.2`
  - Child agent: Dart SDK `^3.13.1`
- **Android Studio / Android SDK** with an emulator or a physical Android device
- **Android 11 (API 30) or newer** for the child agent
- Git

### Backend Setup

```bash
# From the repository root
python -m venv venv

# Windows PowerShell
.\venv\Scripts\Activate.ps1

# macOS / Linux
source venv/bin/activate

pip install -r requirements.txt

cd backend
cp .env.example .env    # Windows: copy .env.example .env
python manage.py migrate
python manage.py createsuperuser
python manage.py runserver
```

The API is available at `http://127.0.0.1:8000/`, and the health check is at `http://127.0.0.1:8000/api/health/`.

For local development, `backend/.env` may set `DJANGO_DEBUG=1` and optionally `DISABLE_AUTH=1`. The development auth bypass is for local prototyping only; it is automatically disabled during tests and must never be enabled in production.

### Parent Application Setup

```bash
cd apps/parent_app
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

For a physical device on the same network, replace `10.0.2.2` with the host machine's LAN IP address, for example:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
```

Both mobile apps default to the configured hosted HTTPS endpoint when `API_BASE_URL` is omitted.

### Child Agent Setup

```bash
cd apps/child_agent
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

On a physical Android device, use the host machine's LAN address. GuardianLens onboarding is completed by the parent on the child's phone before handing it over. During onboarding, the parent should:

1. Show the pairing QR code or manual `GL-XXXX-XXXX` code in the GuardianLens parent app, then scan it or enter it on the child's phone.
2. Set the child's name so it is easy to recognise in the parent app.
3. Grant screen-capture consent.
4. Enable **Usage Access** so the agent can identify the foreground application.
5. Enable the **GuardianLens Accessibility Service** for background monitoring.
6. Allow notifications so the capture monitor can show its persistent indicator.
7. Enable **Removal protection** when prompted.

For full uninstall blocking, the device can be provisioned as **Device Owner** before first account setup (typically on a dedicated device), after which the app calls `DevicePolicyManager.setUninstallBlocked`. With Device Admin alone, the child must deactivate device administration in Android Settings before a normal uninstall.

---

## Configuration

### Backend Environment Variables

Copy `backend/.env.example` to `backend/.env` for local development.

| Variable | Purpose | Default / Example |
|---|---|---|
| `DJANGO_DEBUG` | Enable debug mode | `0` (`1` locally) |
| `DISABLE_AUTH` | Development-only auth bypass | `0` (`1` locally only) |
| `DJANGO_SECRET_KEY` | Django secret key | Required in production |
| `DJANGO_ALLOWED_HOSTS` | Comma-separated allowed hosts | Hosted environment domain |
| `DJANGO_CSRF_TRUSTED_ORIGINS` | Comma-separated trusted origins | `https://*.elasticbeanstalk.com` when debug is off |
| `DATABASE_URL` | Database connection URL | SQLite fallback locally; PostgreSQL in production |
| `EMAIL_BACKEND` | Email delivery backend | Console in debug; SMTP in production |
| `DEFAULT_FROM_EMAIL` | Sender address for reset and summary emails | Configure for deployment |
| `MONITORING_HEARTBEAT_TIMEOUT_SECONDS` | Seconds before a missed heartbeat is considered stale | `180` |

### Mobile API URL

Both Flutter apps read the API base URL from the `API_BASE_URL` Dart define:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

The default production URL is defined in each app's `lib/config/api_config.dart`.

---

## API Overview

All API routes are under `/api/`. Authentication uses:

- **Parent:** `Authorization: Bearer <access token>`
- **Child device:** `Authorization: Device <device id>.<secret>`

| Method | Endpoint | Caller | Purpose |
|---|---|---|---|
| `GET` | `/api/health/` | Public | Deployment health check |
| `POST` | `/api/auth/register/` | Parent | Create parent account |
| `POST` | `/api/auth/login/` | Parent | Obtain JWT pair |
| `POST` | `/api/auth/token/refresh/` | Parent | Refresh access token |
| `GET`/`PATCH` | `/api/auth/me/` | Parent | Read/update account details and preferences |
| `POST` | `/api/auth/change-password/` | Parent | Change password |
| `POST` | `/api/auth/password-reset/` | Parent | Request password-reset code |
| `POST` | `/api/auth/password-reset/confirm/` | Parent | Complete password reset |
| `POST` | `/api/auth/delete-account/` | Parent | Delete account with password confirmation |
| `GET`/`POST` | `/api/children/` | Parent | List or create child profiles |
| `GET`/`PATCH`/`DELETE` | `/api/children/<id>/` | Parent | Manage a child profile |
| `GET` | `/api/devices/` | Parent | List family devices |
| `GET`/`PATCH` | `/api/devices/<id>/` | Parent | Read or update a device |
| `POST` | `/api/devices/<id>/revoke/` | Parent | Unlink a device |
| `POST` | `/api/devices/monitoring/` | Parent | Pause or resume monitoring for the family |
| `GET`/`PATCH` | `/api/devices/<id>/rule/` | Parent | Read or update a device monitoring rule |
| `POST` | `/api/pairing/codes/` | Parent | Generate a pairing code and QR payload |
| `POST` | `/api/pairing/redeem/` | Child | Redeem a pairing code for a device credential |
| `GET` | `/api/device/profile/` | Child | Read paired device profile |
| `GET` | `/api/device/rule/` | Child | Fetch applicable monitoring rule |
| `POST` | `/api/device/rule/ack/` | Child | Acknowledge applied rule version |
| `POST` | `/api/device/heartbeat/` | Child | Report that monitoring is alive |
| `GET`/`POST` | `/api/events/` | Parent / Child | List events (parent) or upload an event (child) |
| `GET` | `/api/alerts/` | Parent | List alerts, including heartbeat alerts |
| `GET`/`PATCH` | `/api/alerts/<id>/` | Parent | Read an alert or mark it resolved |

List endpoints use page-number pagination and return `count`, `next`, `previous` and `results`.

---

## Testing

### Backend

```bash
cd backend
python manage.py test
```

Or run a specific app's tests:

```bash
python manage.py test moderation.tests alerts.tests monitoring.tests
```

### Parent Application

```bash
cd apps/parent_app
flutter analyze
flutter test
```

### Child Agent

```bash
cd apps/child_agent
flutter analyze

# Verify native Android code compiles
cd android
./gradlew compileDebugKotlin    # Windows: .\gradlew.bat compileDebugKotlin

cd ..
flutter test
```

---

## Deployment

The backend includes configuration for AWS Elastic Beanstalk with automated delivery from GitHub:

- `Procfile` starts Gunicorn with `config.wsgi:application`.
- `.ebextensions/01_django.config` sets the WSGI path, health-check URL, environment variables and container commands for database setup, migrations and static-file collection.
- `backend/ensure_database.py` creates the PostgreSQL database idempotently when it does not already exist.
- `buildspec.yml` installs dependencies and runs Django system checks for AWS CodeBuild.
- WhiteNoise serves collected static files; PostgreSQL is configured through `DATABASE_URL`.

Scheduled email summaries are run by an external scheduler using:

```bash
cd backend
python manage.py send_email_summaries --frequency daily
python manage.py send_email_summaries --frequency weekly
```

Use `--dry-run` to preview recipients and `--user-id <id>` to restrict a run to one parent.

---

## Security and Privacy

- **No raw screen upload:** visual classification happens on-device; only derived event metadata is sent to the backend.
- **Family-scoped access:** parents can only access devices, child profiles, moderation events and alerts belonging to their own family, including when multiple children are registered.
- **Hashed secrets:** pairing codes are stored as SHA-256 hashes and device credentials are stored hashed, never in plaintext.
- **Short-lived pairing:** pairing codes expire after ten minutes and are single use.
- **Least-privilege warnings:** alerts expose what was detected and when, not captured screens or raw content.
- **Offline queue safety:** events are queued locally before upload and deduplicated by UUID, so retries do not create duplicate alerts.
- **Explicit child transparency:** monitoring is visible through the persistent capture notification, onboarding permissions and the warning overlay.
- **Removal protection:** Device Admin and optional Device Owner enforcement discourage or block removal while monitoring is active.

For production, set a strong `DJANGO_SECRET_KEY`, disable `DJANGO_DEBUG` and `DISABLE_AUTH`, restrict `DJANGO_ALLOWED_HOSTS` and `DJANGO_CSRF_TRUSTED_ORIGINS`, and serve the API over HTTPS.

---

## Current Limitations

- The child agent's on-device moderation pipeline currently implements **visual classification** with the bundled TFLite model. The planned OCR/embedded-text moderation stage is not yet active in the runtime pipeline.
- Removal protection through Device Admin prevents ordinary uninstall until the administrator is deactivated in Android Settings. Full uninstall blocking requires Device Owner provisioning.
- Automatic restart after reboot relies on Android rebinding an enabled Accessibility Service and the app's boot receiver; some device manufacturers apply additional battery optimisations that may require user configuration.
- SQLite is used for local development; production deployments should use PostgreSQL.
- No open-source license file is currently included in this repository.

---

## Documentation

Additional project documentation, including design, implementation, testing, privacy and evaluation reports, is maintained in the `docs/` directory.

The API contract is reflected in the backend URL configuration and in each mobile app's `lib/config/api_config.dart`.

---

## License

No license has been specified for this repository. Contact the project maintainers before redistributing or reusing the code.
