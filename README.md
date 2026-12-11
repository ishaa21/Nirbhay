# NIRBHAY

NIRBHAY is a full-stack women's personal safety mobile application built with Flutter, native Android (Kotlin), Node.js, Express.js, and PostgreSQL (Neon). It combines instant emergency response (with offline Android SIM SMS fallback) with proactive safety tools such as a cloud-backed Safety Timer, Live Journey Sharing, a Community Safety Heatmap, and nearby emergency service discovery.

---

## Key Features

### Emergency Response
- **One-Tap and Hold SOS:** Trigger an emergency alert from the Dashboard SOS button or a 2-second hold on the Live Tracking map. Acquires GPS within a 4-second timeout (with cached location fallback) and dispatches alerts.
- **Offline Direct SIM SMS Fallback:** When mobile data is unavailable or the backend request times out, the app falls back to cached emergency contacts in encrypted storage (`FlutterSecureStorage`) and sends multipart SMS directly from the user's Android SIM via `SmsManager`.
- **Shake-to-SOS:** A background Android foreground service (`ShakeDetectionService`) monitors the accelerometer (`ShakeDetector`) even when the screen is locked. Detecting a shake opens a 15-second cancellable countdown (`ShakeCountdownActivity`) before automatically triggering SOS.
- **Public Live Tracking Map (`/track/:token`):** Online SOS and Journey sessions generate a unique tracking URL served by the backend (`backend/src/views/tracking.html`). Contacts can view live movement on a Leaflet + OpenStreetMap page in any browser without installing the app. Coordinates are hidden automatically once the session ends.

### Proactive and Preventive Safety
- **Safety Timer Watchdog:** Users set a 1 to 1,440-minute check-in timer backed by PostgreSQL. A server cron job checks every 60 seconds and automatically creates an SOS incident if the timer expires without a check-in.
- **Live Journey Sharing and Route Deviation:** Share a timed (12-hour expiry) live trip link manually or with selected contacts. The backend monitors perpendicular cross-track drift against a configurable threshold (default 150 meters) and supports instant link revocation (`REVOKED`).
- **Community Safety Hub and Thermal Heatmap:** Users can post local safety alerts, upvote, comment, and report abusive content (auto-flagged at 3 reports). The backend clusters active reports within 250 meters using Haversine distance (`hotspotScoringService.js`), scores risk (`GREEN`, `YELLOW`, `ORANGE`, `RED`), and renders a thermal heatmap layer. Users can confirm or mark hazards resolved (auto-resolved at 3 confirmations).
- **Proactive Route Alerts:** Continuously monitors GPS proximity against nearby safety hotspots and triggers tiered Android heads-up notifications (`EARLY`, `APPROACHING`, `INSIDE`) with a 15-minute cooldown.
- **Nearby Emergency Services:** Displays nearby police stations, hospitals, pharmacies, and fire stations within 5 km using OpenStreetMap Overpass API (with Nominatim fallback) and opens Google Maps directions or `112` calls.
- **Fake Call:** Simulates an incoming call with caller presets, looping ringtone audio, vibration, and answer/decline screens for discreetly exiting unsafe situations.
- **Regional Helplines Directory:** Detects the user's state via GPS reverse geocoding and provides one-tap calling, clipboard copy, and NCW WhatsApp SOS access.
- **Daily Safety Tips:** Schedules offline daily safety notifications on Android via `AlarmManager` (`DailyTipReceiver`).
- **Multilingual Support:** Instant runtime switching between English (`en`), Hindi (`hi`), and Gujarati (`gu`), synced across Flutter UI, encrypted local storage, native Android notifications (`LocaleHelper`), and the user's PostgreSQL profile.

---

## Architecture and Tech Stack

| Layer | Technology | Purpose |
|---|---|---|
| Mobile Frontend | Flutter, Dart (`^3.10.0`) | Cross-platform UI, `ValueNotifier` state management, `flutter_secure_storage`, `flutter_map`, `geolocator` |
| Native Android | Kotlin (`MethodChannel` / `EventChannel`) | Direct SIM SMS (`SmsManager`), foreground shake sensor service, lockscreen countdown, `AlarmManager` tips, share sheet, photo picker |
| Backend API | Node.js, Express (`^5.2.1`) | REST API, JWT authentication, rate limiting, 60-second timer cron, 24-hour location retention cleanup |
| Security | `bcrypt`, `jsonwebtoken` | 10-round salted password hashing, 7-day Bearer JWT tokens, parameterized SQL queries |
| Database | PostgreSQL (Neon) via `pg` | Relational persistence across 13 tables with UUID keys, `CHECK` constraints, triggers, and partial unique indexes |
| Maps and Geo | OpenStreetMap, CartoDB, Overpass, Nominatim | Map tiles, nearby emergency place search, and reverse geocoding without paid map API keys |

---

## Project Structure

```text
.
├── android/
│   └── app/src/main/kotlin/com/ishaa21/nirbhay/   # Native Android plugins, shake service, SMS, receivers
├── assets/
│   ├── audio/                                   # Fake call ringtone
│   └── images/                                  # App logos and profile assets
├── backend/
│   ├── database/                                # Base schema.sql and timer/tracking migrations
│   ├── migrations/                              # Incremental SQL migrations (004 through 009)
│   ├── src/
│   │   ├── config/db.js                         # PostgreSQL connection pool
│   │   ├── controllers/                         # Route handlers (auth, sos, tracking, timer, journey, community, nearby, contacts, users)
│   │   ├── middleware/                          # JWT auth, optionalAuth, sliding-window rateLimiter
│   │   ├── routes/                              # Express route definitions
│   │   ├── services/                            # SMS dispatch, Overpass nearby search, hotspot scoring
│   │   ├── validators/                          # Request payload validation
│   │   ├── views/tracking.html                  # Public Leaflet live tracking web view
│   │   └── server.js                            # Express entry point and background cron jobs
│   ├── tests/                                   # Backend Node.js test suites
│   ├── .env.example                             # Environment variable template
│   └── package.json
├── lib/
│   ├── data/                                    # Regional helplines and curated safety tips data
│   ├── l10n/                                    # Localization delegate, translations (en, hi, gu), ARB files
│   ├── models/                                  # Dart data models
│   ├── screens/                                 # 15 Flutter application screens
│   ├── services/                                # API clients, GPS tracking, SMS, shake, route alerts, storage
│   ├── theme/                                   # Light and dark Material 3 themes
│   ├── utils/                                   # Phone number normalization utilities
│   ├── widgets/                                 # Reusable sheets, dialogs, and UI components
│   └── main.dart                                # Application entry point
├── test/                                        # Flutter unit and widget tests
└── pubspec.yaml
```

---

## Getting Started

### Prerequisites
- Flutter SDK (Dart `^3.10.0`)
- Node.js (v18+ recommended) and npm
- PostgreSQL database (local PostgreSQL or Neon cloud PostgreSQL)
- Android SDK / physical Android device (for testing SIM SMS, accelerometer shake detection, and `AlarmManager` notifications)

### 1. Backend Setup

```bash
cd backend
npm install
```

Create a `.env` file in `backend/` based on `backend/.env.example`:

```env
PORT=5000
BACKEND_BASE_URL=http://localhost:5000
DATABASE_URL=postgresql://user:password@hostname:5432/dbname?sslmode=require
JWT_SECRET=replace_with_a_strong_secret
SMS_DISPATCH_MODE=DEVICE
SMS_TEST_MODE=false
```

Apply the database schema and migrations (`backend/database/schema.sql`, `backend/database/migrate_safety_timer.sql`, and `backend/migrations/004_*.sql` through `009_*.sql`), or use the provided setup scripts in `backend/`.

Start the backend server:

```bash
# Production
npm start

# Development with auto-reload
npm run dev
```

Verify the server and database connection:
- `GET http://localhost:5000/health`
- `GET http://localhost:5000/health/db`

### 2. Flutter Frontend Setup

From the repository root:

```bash
flutter pub get
```

By default, `lib/services/api_config.dart` points to the production Render deployment. To point debug builds to a local backend server, set `_localDevUrl` in `lib/services/api_config.dart` (for example, `http://<your-lan-ip>:5000/api`).

Run the app:

```bash
flutter run
```

---

## Running Tests

### Flutter Tests
```bash
flutter test
```

### Backend Tests
```bash
cd backend
npm test
```

---

## API Overview

| Prefix | Auth | Description |
|---|---|---|
| `/api/auth` | Public (Rate-limited) | User registration and login (`POST /register`, `POST /login`) |
| `/api/users` | JWT Required | Get, update, or delete authenticated user profile (`/me`) |
| `/api/contacts` | JWT Required | CRUD for emergency contacts and `auto_alert` preferences |
| `/api/sos` | Mixed (Public track + JWT) | Trigger, resolve, cancel SOS; upload GPS breadcrumbs; report SIM SMS results; public `GET /track/:token` |
| `/api/timer` | JWT Required | Create, check in, extend, cancel, and update location for Safety Timers |
| `/api/journey` | Mixed (Public track + JWT) | Start, update GPS, end, revoke, and configure deviation alarm for live journeys |
| `/api/nearby` | Public (Rate-limited) | Nearby emergency places via Overpass/Nominatim and reverse geocoding |
| `/api/community` | Optional / JWT | Safety feed posts, upvotes, comments, abuse reports, 250m hotspots, feedback, and route checks |
| `/track/:token` | Public | Serves the standalone Leaflet live tracking webpage |
| `/health`, `/health/db` | Public | Server and PostgreSQL health checks |

---

## Database Schema Summary

The PostgreSQL schema consists of 13 relational tables:
- **Core & Contacts:** `users`, `emergency_contacts`
- **SOS & Tracking:** `sos_incidents`, `sos_location_updates`, `sos_notifications`
- **Watchdog & Trips:** `safety_timers`, `journeys`, `journey_locations`
- **Community & Hotspots:** `community_posts`, `community_comments`, `community_upvotes`, `community_reports`, `community_post_feedback`

Partial unique indexes enforce at the database level that a user can have at most one `ACTIVE` SOS incident, one `ACTIVE` journey, and one `ACTIVE` safety timer at a time.

---

## Native Android Channels

Registered in `android/app/src/main/kotlin/com/ishaa21/nirbhay/MainActivity.kt`:
- `com.ishaa21.nirbhay/sms` (+ `sms_events`): Direct SIM SMS sending and delivery status callbacks (`NirbhaySmsPlugin.kt`)
- `com.ishaa21.nirbhay/shake_sos` (+ `shake_events`): Background shake detection service, sensitivity, permissions, and 15-second countdown events (`NirbhayShakePlugin.kt`)
- `com.ishaa21.nirbhay/route_alerts`: High-priority hotspot proximity notifications (`NirbhayRouteAlertPlugin.kt`)
- `com.ishaa21.nirbhay/daily_tips`: Offline daily tip scheduling via `AlarmManager` (`NirbhayDailyTipPlugin.kt`)
- `com.ishaa21.nirbhay/share`: Native Android share sheet (`NirbhaySharePlugin.kt`)
- `com.ishaa21.nirbhay/profile_photo`: EXIF-aware gallery/camera avatar picker (`NirbhayProfilePhotoPlugin.kt`)
