# RAFEEQAK Saudi Arabia (`رفيقك`)

**One unified mobility and logistics marketplace built for Saudi Arabia's intercity corridors and Vision 2030 mega-projects.**

RAFEEQAK connects verified intercity travelers, route-based parcel couriers, and field worksite suppliers across the Kingdom — combining **Intercity Shared Rides**, **Route-Based Parcels with Dual OTP/QR**, and **Smart Worksite Supply & Procurement** in a single Flutter + Firebase + WebRTC platform.

---

## Executive Overview: Three Core Pillars

1. **Intercity Shared Rides**
   - Verified drivers publish seats (`1–6`) across key Saudi corridors (`Riyadh ↔ Dammam`, `Riyadh ↔ Jeddah`, `Makkah ↔ Madinah`, `Jeddah ↔ Makkah`, `Khobar ↔ Jubail`, `Riyadh ↔ Qassim`).
   - Built-in **Ladies-Only (`سيدات فقط`)** filtering, boarding OTP verification, live route tracking, in-app WebRTC voice calling, and Saudi emergency SOS (`911` / `999`) quick-access.
   - Clean-slate onboarding for every new user (`0.00 SAR` balance, zero synthetic notifications or mock orders).

2. **Route-Based Parcels with Dual OTP / QR**
   - Travelers monetize spare trunk capacity by carrying envelopes, small boxes, or urgent business documents along their existing intercity route.
   - Protected by **dual 4-digit OTP codes** (pickup handover OTP + recipient delivery OTP) and privacy-safe public tracking links (`/track/?t=<token>`) with zero PII exposure.

3. **Worksite Supply & Procurement**
   - Project engineers and site contractors (KAFD, Diriyah Gate, Qiddiya, Jubail Industrial, Khobar Waterfront, Jeddah Islamic Port) post urgent material or equipment requests.
   - KYC-verified providers submit competing bids, capture tax invoices (`ZATCA`), and close deliveries with a **one-time 6-character salted SHA-256 handover code / QR** (max 5 attempts, 24-hour expiry).
   - Transparent direct settlement in **SAR (`MoneyMinor`: `1 SAR = 100 halalas`)** via Cash on Delivery (`cash_on_delivery`) or verified bank transfer proof (`bank_transfer_manual`).

---

## Architecture & Live Surfaces

| Surface | Route | Purpose |
| :--- | :--- | :--- |
| **Consumer Marketplace App** | `/` | End-user Flutter Web & Mobile app (Rides, Parcels, Worksite Supply, Community Board, Real-Time Chat, WebRTC Voice Calls, Wallet, Profile). |
| **Admin Command Center** | `/admin/` | Dedicated operations console protected by Firebase Auth custom claims + `admin_staff/{uid}` RBAC (`superAdmin`, `opsAdmin`, `financeAdmin`, `supportAdmin`, `devopsAdmin`), featuring real-time KPIs, Provider KYC review, Disputes & SOS triage, Escrow Ledger, Worksite Supply Ops, Investor Inquiries, and the Admin Notification Center. |
| **Bilingual Landing & Investor Portal** | `/landing` | Public Arabic/English product showcase with live corridor telemetry, investor inquiry intake (`investor_inquiries`), and pre-launch waitlist (`early_access_waitlist`). |
| **Guest Parcel Tracking** | `/track/` | Unauthenticated, privacy-safe parcel status and live map view backed by `parcel_tracking_public/{trackingToken}`. |

---

## Tech Stack

- **Frontend (Web & Mobile):** Flutter `3.x` (Dart), Provider state management, responsive RTL/LTR Arabic & English UI.
- **Backend & Real-Time Data:** Firebase Authentication (custom claims + RBAC), Cloud Firestore (strict schema-validated security rules across 30+ collections), Cloud Storage (KYC & invoice uploads <= 10 MB), Firebase Cloud Functions v2 (TypeScript / Node 20).
- **Real-Time Communications:** Peer-to-peer **WebRTC** in-app voice calling signaled over Firestore (`voice_calls` + ICE candidate subcollections) and canonical direct/context-scoped live chat (`conversations/{id}/messages`).
- **Live Maps & Routing:** Embedded Leaflet `1.9.4` live map engine (`web/maps/mashwar_uber_map.html`) with OSRM real-road routing, animated vehicle markers, live traffic overlays, and dark/satellite/Uber-style themes.
- **Hosting & CI/CD:** Vercel static/SPA deployment for `/`, `/admin/`, `/landing`, and `/track/`.

---

## Repository Layout

```text
├── lib/
│   ├── main.dart                  # Consumer App entry point (/)
│   ├── admin_main.dart            # Admin Command Center entry point (/admin/)
│   ├── core/                      # Theme, environment flags, KSA city normalizer, maps & shared widgets
│   ├── data/                      # Models, Firebase & dev repositories, map service
│   ├── features/ & screens/       # Home, Rides, Parcels, Worksite Supply, Chat, Calls, Profile, Admin
│   └── state/                     # AuthProvider, RidesProvider, ParcelsProvider, WorksiteProvider, CallProvider, AdminProvider
├── web/maps/                      # Embedded Leaflet 1.9.4 + OSRM live route map engine
├── functions/                     # Firebase Cloud Functions v2 (TypeScript / Node 20)
├── landing_page/                  # Bilingual public landing & investor portal (/landing)
├── scripts/                       # Platform build scripts, emulator tests, and KSA demo seeder
├── test/                          # Automated Flutter unit, widget, repository, map & admin tests
├── firestore.rules                # Schema-validated Firestore security rules
├── storage.rules                  # Cloud Storage access & size-limit rules
└── .env.example                   # Template for required environment & dart-define variables
```

---

## Local Development

### Prerequisites

- **Flutter SDK** `3.x`
- **Node.js** `20+`
- **Firebase CLI** (`npm install -g firebase-tools` and `firebase login`)
- **OpenJDK 21 LTS** (required for local Firebase Emulator security rule tests)

### Environment Variables

Copy `.env.example` to `.env` (never commit `.env` or real secrets) and populate your project-specific values:

```powershell
Copy-Item .env.example .env
```

Key variables defined in [`.env.example`](.env.example):

- `APP_ENV` (`development` | `staging` | `production`)
- `USE_FIREBASE` (`true` | `false`)
- `USE_DEV_MOCKS` (`true` | `false`, honored only when `APP_ENV=development` and `USE_FIREBASE=false`)
- `FIREBASE_PROJECT_ID`, `FIREBASE_REGION`
- `FIREBASE_WEB_API_KEY`, `FIREBASE_ANDROID_API_KEY`, `FIREBASE_IOS_API_KEY`
- `GOOGLE_MAPS_API_KEY`

### Install & Run

```powershell
flutter pub get
Push-Location functions; npm install; Pop-Location

# Run Consumer App against live Firebase
flutter run -d chrome --dart-define-from-file=.env

# Run Admin Command Center (/admin/)
flutter run -t lib/admin_main.dart -d chrome --dart-define-from-file=.env

# Run offline with local development mocks (no Firebase connection)
flutter run -d chrome --dart-define=APP_ENV=development --dart-define=USE_FIREBASE=false --dart-define=USE_DEV_MOCKS=true
```

---

## Demo Data Seeding (Saudi Arabia Marketplace)

The repository includes an idempotent, environment-secured seeder (`scripts/seed_ksa_demo.mjs`) that provisions 12 realistic Saudi marketplace personas (Super Admin, verified captains, corporate logistics manager, express courier, worksite suppliers, customers, suspended moderation test account, and a strictly clean-slate new user) along with rides, bookings, parcels, worksite supply requests, offers, chat threads, voice call logs, notifications, disputes, escrow holds, investor inquiries, and waitlist entries.

**No passwords are ever hardcoded in the repository.** Supply credentials via environment variables at runtime:

```powershell
# Set required passwords in your shell session (never commit these values)
$env:SEED_ADMIN_EMAIL = "ops.admin@mashwar.sa"   # optional; defaults to ops.admin@mashwar.sa
$env:SEED_ADMIN_PASSWORD = "<strong-admin-password>"
$env:SEED_USER_PASSWORD  = "<strong-demo-user-password>"

# Seed & verify all 12 KSA accounts + full marketplace dataset
node scripts/seed_ksa_demo.mjs

# Optional: export a private credentials summary OUTSIDE the git repository
node scripts/seed_ksa_demo.mjs --out-credentials C:\path\outside\repo\DEMO_CREDENTIALS.md

# Optional: remove legacy non-KSA demo Auth accounts before seeding
node scripts/seed_ksa_demo.mjs --wipe-auth

# Read-only verification (no passwords required)
node scripts/seed_ksa_demo.mjs --verify-only
```

---

## Security & Privacy Highlights

- **Zero Hardcoded Secrets:** All API keys, signing configs, service accounts, and demo seed passwords are excluded from version control via `.gitignore` and injected via environment variables.
- **Role-Based Access Control (RBAC):** Admin access requires both Firebase Auth custom claims (`admin: true`, `role`) and an active `admin_staff/{uid}` record verified by Firestore rules.
- **Cryptographic Handover Verification:** Worksite supply delivery codes are stored as salted SHA-256 hashes in `work_request_secrets/{requestId}` with brute-force attempt limits and 24-hour expiration.
- **PII Isolation:** Parcel OTP secrets (`parcel_secrets/{parcelId}`) and user private addresses (`users/{uid}/private/*`) are owner-scoped, while guest tracking (`/track/`) exposes only sanitized status and corridor telemetry.

---

## Testing & Deployment

### Verification Suite

```powershell
# Static analysis
flutter analyze --no-pub

# Flutter unit, widget, map & admin tests
flutter test --no-pub

# Cloud Functions TypeScript build & security tests
Push-Location functions; npm run build; npm test; Pop-Location

# Firestore & Storage rules tests (Firebase Emulators)
powershell -ExecutionPolicy Bypass -File scripts/run_emulators_tests.ps1

# Seeder syntax check
node --check scripts/seed_ksa_demo.mjs
```

### Production Build & Deployment

```powershell
# Build Consumer App (build/web) + Admin Command Center (build/web/admin)
powershell -ExecutionPolicy Bypass -File scripts/build_platform.ps1 -AppEnv production
```

Deploy the compiled output (`build/web`, including `/admin/`, `/landing`, and `/track/`) to **Vercel** via the configured `vercel.json` rewrites.

---

© 2026 **RAFEEQAK (`رفيقك`)** — All rights reserved.
