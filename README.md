# NIRBHAY

NIRBHAY is a women's personal safety mobile application built with Flutter, native Android (Kotlin), Node.js, Express, and PostgreSQL (Neon). It combines emergency SOS alerts and offline SIM SMS fallback with proactive safety tools, live location sharing, and community hazard mapping.

## Core Features

- **Emergency SOS and Offline SIM SMS:** One-tap SOS, 2-second map hold SOS, and background accelerometer Shake-to-SOS with a 15-second cancellable lockscreen countdown. Falls back to direct Android SIM SMS (`SmsManager`) using cached contacts when offline.
- **Public Live Tracking (`/track/:token`):** Generates a shareable web map (Leaflet + OpenStreetMap) accessible in any browser without installing the app; hides coordinates automatically once the session ends.
- **Safety Timer Watchdog:** Cloud-backed check-in timer (1–1,440 minutes) monitored by a 60-second server cron job that triggers an SOS incident on expiry.
- **Live Journey Sharing:** Timed 12-hour trip sharing with route-deviation monitoring (150m default threshold) and instant link revocation.
- **Community Safety Hub and Heatmap:** Crowdsourced safety reports clustered within 250 meters into risk zones (`GREEN`, `YELLOW`, `ORANGE`, `RED`), with community verification and proactive proximity alerts.
- **Nearby Emergency Services:** Finds nearby police stations, hospitals, pharmacies, and fire stations via OpenStreetMap Overpass/Nominatim.
- **Preventive Tools and Localization:** Simulated Fake Call, GPS-matched Regional Helplines, offline Daily Safety Tips (`AlarmManager`), and English/Hindi/Gujarati language support.

## Tech Stack

| Layer | Technologies |
|---|---|
| Mobile | Flutter, Dart (`^3.10.0`), `flutter_map`, `geolocator`, `flutter_secure_storage`, `audioplayers` |
| Android Native | Kotlin (`MethodChannel` / `EventChannel`), `SmsManager`, `SensorManager`, `AlarmManager` |
| Backend | Node.js, Express (`^5.2.1`), `jsonwebtoken`, `bcrypt`, `pg` |
| Database & Geo | PostgreSQL (Neon), OpenStreetMap Overpass & Nominatim |

## Project Structure

```text
├── android/app/src/main/kotlin/com/ishaa21/nirbhay/   # Native SMS, shake service, alarms, share, avatar
├── backend/
│   ├── database/ & migrations/                        # PostgreSQL schema and SQL migrations (004–009)
│   ├── src/                                           # Express server, routes, controllers, middleware, services
│   └── tests/                                         # Node.js backend tests
├── lib/
│   ├── data/                                          # Regional helplines and safety tips
│   ├── l10n/                                          # English, Hindi, and Gujarati translations
│   ├── models/                                        # Data models
│   ├── screens/                                       # Application UI screens
│   ├── services/                                      # API clients, GPS tracking, SMS, shake, storage
│   └── widgets/                                       # Reusable UI components
└── test/                                              # Flutter unit and widget tests
```

## Setup

### Backend
```bash
cd backend
npm install
cp .env.example .env   # Configure DATABASE_URL, JWT_SECRET, PORT, and SMS_DISPATCH_MODE
```
Apply `backend/database/schema.sql`, `backend/database/migrate_safety_timer.sql`, and `backend/migrations/004_*.sql` through `009_*.sql` to your PostgreSQL database, then start the server:
```bash
npm start              # or: npm run dev
```

### Frontend
```bash
flutter pub get
flutter run
```
By default, `lib/services/api_config.dart` targets the production Render API. To test against a local backend in debug mode, set `_localDevUrl` in `lib/services/api_config.dart`.

## Tests

```bash
# Flutter tests
flutter test

# Backend tests
cd backend && npm test
```
