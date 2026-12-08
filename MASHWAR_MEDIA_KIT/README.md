# MASHWAR Media & Brand Kit (v2.5.0 — December 2026) | حقيبة الهوية البصرية والإعلامية لمشوار

> Official **v2.5.0 (December 2026)** press, partner, and investor visual package for **MASHWAR (مشوار)** — Qatar's unified platform for intercity shared rides, route-based parcels, worksite supply & errands, WhatsApp-grade in-app chat, and real-time in-app WebRTC HD voice calling across verified QID-checked members.
>
> الحقيبة البصرية الرسمية لإصدار **v2.5.0 (ديسمبر 2026)** لمنصة **مشوار (MASHWAR)** في قطر — المنصة الموحدة للرحلات التشاركية بين المدن، وطرود المسار الفورية، وتوريد مواقع العمل والمشتريات، مع محادثات فورية واتصال صوتي عالي الجودة داخل التطبيق عبر أعضاء موثّقين بالبطاقة القطرية (QID).

---

## Platform Overview | نبذة عن المنصة (v2.5.0 Current State)

**MASHWAR** connects everyday travelers, commuters, and fulfillment runners already driving along Qatar's **8 municipalities, 38 geo-hubs, and 14 active corridors** — including **Doha, Lusail, Al Khor, Al Wakrah, Al Rayyan, West Bay, and the Industrial Area** — with people and site engineers who need reliable rides, direct hand-to-hand parcel delivery, or urgent worksite supplies.

- **Three Core Pillars:**
  1. **Intercity Shared Rides (الرحلات التشاركية بين المدن):** Verified seat sharing cutting daily intercity commute spend by up to 70%, with instant booking support, automatic time-expiry/full-capacity delisting, and a dedicated Ladies-Only option.
  2. **Route-Based Parcels (طرود المسار الفورية):** Same-hour (35–90 min) direct corridor delivery for contracts, keys, and urgent packages with zero warehouse sorting delays and a public zero-PII guest tracking portal (`/track/`).
  3. **Worksite Supply & Errands (توريد مواقع العمل والمشتريات):** On-demand electrical, plumbing, HVAC, tools, and PPE delivered from Industrial Area suppliers straight to Lusail and Doha project sites with live store receipt photos and 6-character QR/OTP handover verification.

- **Flagship Product & UX Upgrades (v2.5.0):**
  - **Full-Bleed Doha Skyline Home & Progressive Disclosure:** Edge-to-edge Doha sunset skyline hero (`doha_skyline_hero.jpg`), below-hero dual-mode switcher (**أحتاج خدمة / Request** | **أقدم خدمة / Provide**), progressive disclosure across the 3 core service cards, interactive user location picker, animated promo posters carousel, and unified **5-tab navigation** (`الرئيسية`, `استكشف`, `نشاطي`, `الرسائل`, `حسابي`).
  - **Single Flagship Boot Preloader:** Instant inline SVG MASHWAR pin-emblem animated preloader transitioning directly into the live app with zero duplicate splash delay.
  - **In-App WebRTC HD Voice Calling (`اتصال بالسائق`):** Direct real-time voice calling over Firestore signaling (`voice_calls`), global incoming call ringing overlay across all screens, live call timer, mute/speaker/minimize-to-pill controls, and runtime TURN server configuration.
  - **WhatsApp-Grade In-App Chat:** Recipient-verified read receipts (`✓` sent / blue `✓✓` read via `isRead` & `readAt`), secure photo & file attachments with fast fallback, and zero clutter.
  - **14-Module Enterprise Admin Command Portal (`/admin/`):** 5-role RBAC (`superAdmin`, `reviewAdmin`, `supportAdmin`, `financeAdmin`, `devopsAdmin`), strict zero-auto-verify manual KYC gate with cross-listing `isVerified` propagation, real-time Admin-to-Consumer config sync (`platform_config/global`), and live corridor operations map.

- **Trust, Security & Verification Milestones (Verified December 2026):**
  - **Zero-Auto-Verify KYC Gate:** 11-digit Qatar ID (QID), `+974` phone, and vehicle plate manual review before provider/driver activation.
  - **Isolated Secret Stores & Server-Side Verification:** Sensitive OTPs and handover codes isolated in `parcel_secrets` and `work_request_secrets`, backed by Cloud Functions v2 (`verifyParcelOtp`, `setUserAccountStatus` with Firebase Auth token revocation).
  - **Direct Transparent Settlement:** Upfront fee and receipt breakdown settled directly on handover (Cash, Fawran, QPay, or SkipCash) with zero fund freezing or custodial wallet holds.
  - **Automated Verification Suite:** **299/299** Flutter unit/widget tests, **15/15** Cloud Functions security tests, **10/10** live Firebase Emulator Firestore + Storage security rules tests, and **0** `flutter analyze` (`flutter_lints`) issues.

---

## Folder Summary | ملخص المجلدات

| Folder | Files | Formats & Resolution | Best Used For |
| :--- | :---: | :--- | :--- |
| `01_Logos/` | **16** | Transparent/Framed PNG (`@3x`, up to `1024×1024`), Vector SVG, Web/PWA Icons | Pitch decks, press headers, app stores, partner co-branding |
| `02_Banners_and_Posters/` | **5** | 16:9 UHD Retina PNG (`3840×2160`, rendered from `1920×1080 @ 2x`) | Investor slide covers, press features, brand guidelines reference |
| `03_Service_Illustrations_Assets/` | **8** | High-Resolution Editorial Photography (JPG, incl. Doha Skyline Hero) | Press articles, editorial headers, web cards, partner decks |
| `04_App_Screens_Mobile/` | **9** | Mobile 2x Retina PNG (`780×1688` from `390×844 @ 2x`, strictly portrait) | Consumer app product walkthroughs, App Store previews, demos |
| `05_Web_and_Admin_Screens/` | **9** | Desktop 2x Retina PNG (`2880×1800`) & Mobile Web (`780×1688`) | Public website showcases, `/track/`, live corridor calculator, v2.5.0 Admin NOC |
| **Total Package** | **48** | **47 curated visual assets + `README.md`** | **Press- and investor-ready v2.5.0 release (December 2026)** |

---

## Official Brand Color Palette | لوحة الألوان الرسمية

| Role | Token Name | Hex | Usage |
| :--- | :--- | :--- | :--- |
| **Dark Canvas** | Deep Obsidian Navy | `#061320` | Public website hero, preloader, voice call UI, dark NOC operations mode |
| **Primary Brand** | Midnight Navy | `#0F2A43` | Wordmark, headings, primary app CTAs, navigation surfaces |
| **Trust & Verification** | Signature Teal | `#0F766E` | QID verification badges, Dual-OTP milestones, route parcels |
| **Active Telemetry** | Brand Emerald | `#1B7F79` | Success states, active calls, live corridor indicators |
| **Brand Accent** | Warm Amber Gold | `#F5A524` | Signature MASHWAR pin drop tail, worksite supply highlights, primary CTAs |
| **Editorial Surface** | Alabaster Canvas | `#F8FAF9` | Consumer app background, clean card layouts, light brand sheets |

---

## Typography System | نظام الخطوط

- **Arabic Primary (`AR`):** `Cairo` — Weights `400` Regular, `600` SemiBold, `700` Bold, `800` ExtraBold, `900` Black (with `Noto Sans Arabic`, `Segoe UI`, `Tahoma`, `Arial` fallback chain).
- **English Primary (`EN`):** `Plus Jakarta Sans` (UI & body, weights `400–700`) paired with `Outfit` (display headings & numerals, weights `600–800`).
- **Numerals:** Always enable `tabular-nums` for fares (`QAR` / `ر.ق`), distances (`km`), ETAs, call timers, and KPI dashboards.

---

## Complete Asset Inventory | الفهرس الكامل للملفات

### 1. `01_Logos/` (16 Files)

- **Wordmarks & Lockups (PNG `@3x`):**
  - `01_Logos/mashwar_logo_dark_on_white.png` — Primary dark wordmark on white canvas.
  - `01_Logos/mashwar_logo_dark_transparent.png` — Primary dark wordmark on transparent background.
  - `01_Logos/mashwar_logo_light_on_navy.png` — Light wordmark framed on Midnight Navy (`#0F2A43`).
  - `01_Logos/mashwar_logo_light_transparent.png` — Light wordmark on transparent background for dark surfaces.
  - `01_Logos/mashwar_logo_arabic_only_dark.png` — Arabic-only lockup (dark).
  - `01_Logos/mashwar_logo_arabic_only_light.png` — Arabic-only lockup (light).
- **Pin Symbol & App Icon:**
  - `01_Logos/mashwar_pin_icon.svg` — Vector pin mark (Midnight Navy + Warm Amber Gold tail).
  - `01_Logos/mashwar_pin_icon_light.svg` — Vector pin mark for dark surfaces (White + Warm Amber Gold tail).
  - `01_Logos/mashwar_pin_icon_navy.png` — High-res pin mark on white/transparent.
  - `01_Logos/mashwar_pin_icon_light_on_navy.png` — High-res light pin mark on Midnight Navy.
  - `01_Logos/mashwar_app_icon_1024.png` — Official `1024×1024` iOS & Android launcher icon.
- **Web & PWA Icons (`01_Logos/web_icons/`):**
  - `01_Logos/web_icons/favicon.png`
  - `01_Logos/web_icons/Icon-192.png`
  - `01_Logos/web_icons/Icon-512.png`
  - `01_Logos/web_icons/Icon-maskable-192.png`
  - `01_Logos/web_icons/Icon-maskable-512.png`

### 2. `02_Banners_and_Posters/` (5 Files — `3840×2160` 16:9 UHD)

- `02_Banners_and_Posters/01_mashwar_brand_cover_16x9.png` — Executive brand cover combining the MASHWAR mark, Lusail backdrop, mobile app hero frame, and core corridor proof points.
- `02_Banners_and_Posters/02_three_core_pillars_16x9.png` — Three-column overview of Intercity Shared Rides, Route-Based Parcels, and Worksite Supply & Errands with real editorial photography.
- `02_Banners_and_Posters/03_live_gps_map_and_corridors_16x9.png` — Live MASHWAR Map showcase featuring GPS beacon, interactive pin picker, 4 adaptive map styles, and Qatar's core corridors.
- `02_Banners_and_Posters/04_trust_qid_dual_otp_16x9.png` — Trust, safety, and direct settlement architecture (QID verification, Dual-OTP handshake, live GPS/999 SOS, and direct transparent settlement).
- `02_Banners_and_Posters/05_brand_guidelines_palette_typography.png` — Single-page brand specification sheet with official hex swatches, bilingual typography specimens, and logo clearspace rules.

### 3. `03_Service_Illustrations_Assets/` (8 Files — Editorial Photography)

- `03_Service_Illustrations_Assets/doha_skyline_hero.jpg` — **[NEW v2.5.0]** Signature golden-hour Doha West Bay skyline and traditional dhow backdrop used in the full-bleed Consumer Home hero.
- `03_Service_Illustrations_Assets/pillar_route_parcels.jpg` — **[NEW v2.5.0]** Editorial route-based parcel handoff photography for direct intercity courier runs.
- `03_Service_Illustrations_Assets/service_rides.jpg` — Modern sedan along the Doha Corniche at golden hour (Intercity Shared Rides).
- `03_Service_Illustrations_Assets/service_parcels.jpg` — Friendly trunk-side parcel handoff along a shared route (Route-Based Parcels).
- `03_Service_Illustrations_Assets/service_worksite.jpg` — Site engineer receiving equipment from a supply van with the Lusail skyline in view (Worksite Supply).
- `03_Service_Illustrations_Assets/pillar_shared_trips.jpg` — Commuters loading travel bags into a shared SUV before departure.
- `03_Service_Illustrations_Assets/pillar_smart_supply.jpg` — Organized supply parcels, digital checklist, and delivery van ready for dispatch.
- `03_Service_Illustrations_Assets/cat_tools_ppe.jpg` — Hard hat, safety gloves, laser distance meter, drill, and fasteners arranged over architectural blueprints.

### 4. `04_App_Screens_Mobile/` (9 Files — `780×1688` Portrait 2x Retina)

- `04_App_Screens_Mobile/01_home_hero.png` — **[UPDATED v2.5.0]** Live Consumer Home screen (`780×1688` portrait) showcasing the full-bleed Doha Skyline hero, below-hero dual-mode switcher (`أحتاج خدمة` / `أقدم خدمة`), 3 progressive-disclosure service cards, live upcoming trip card, and unified 5-tab navigation (`الرئيسية`, `استكشف`, `نشاطي`, `الرسائل`, `حسابي`).
- `04_App_Screens_Mobile/02_live_gps_map_picker.png` — Interactive MASHWAR Live Map pickup picker with live GPS beacon, traffic toggle, and tap-to-pin confirmation.
- `04_App_Screens_Mobile/03_ride_details_route.png` — Intercity ride details (Doha ↔ Al Khor) with embedded live traffic map, rider/driver perspective switch, chat/voice call bar, and seat/parcel booking actions.
- `04_App_Screens_Mobile/04_parcels_dual_otp.png` — Direct route-parcel dispatch flow with verified traveler details, corridor summary, and 3-step Dual-OTP progression.
- `04_App_Screens_Mobile/05_worksite_supply.png` — Worksite supply and errands marketplace with category/municipality filters, receipt-backed 6-character QR/OTP handover, and active requests.
- `04_App_Screens_Mobile/06_welcome_auth.png` — Clean bilingual onboarding & welcome authentication screen introducing MASHWAR's 3 core services.
- `04_App_Screens_Mobile/07_account_verified_profile.png` — Verified member profile screen displaying QID verification status, activity counters, and provider shortcuts.
- `04_App_Screens_Mobile/08_settings_clean.png` — Clean settings view featuring QID status, vehicle records, direct payment methods (Fawran, QPay, SkipCash, Cash), emergency contacts, and notification controls.
- `04_App_Screens_Mobile/09_live_map_fullscreen_nav.png` — Fullscreen live corridor navigation view along Al Khor Coastal Road with live traffic colors, GPS beacon, and route recenter controls.

### 5. `05_Web_and_Admin_Screens/` (9 Files — Desktop `2880×1800` & Mobile `780×1688`)

- `05_Web_and_Admin_Screens/01_landing_hero_ar_desktop.png` — **[UPDATED v2.5.0]** Public-first Arabic desktop landing hero (`2880×1800`) with Doha skyline backdrop and v2.5.0 portrait phone mockup.
- `05_Web_and_Admin_Screens/02_landing_hero_en_desktop.png` — **[UPDATED v2.5.0]** Public-first English desktop landing hero (`2880×1800`).
- `05_Web_and_Admin_Screens/03_landing_corridors_calculator.png` — Interactive Qatar corridor map (Lusail ↔ Industrial Area) and monthly/annual savings calculator.
- `05_Web_and_Admin_Screens/04_landing_investor_room.png` — Partners, Contractors & Investors section highlighting Qatar TAM/SAM/SOM and 36-month financial modeling controls.
- `05_Web_and_Admin_Screens/05_landing_mobile_ar.png` — **[UPDATED v2.5.0]** Responsive Arabic mobile web landing hero (`780×1688`).
- `05_Web_and_Admin_Screens/06_admin_command_dashboard_ar.png` — **[UPDATED v2.5.0]** MASHWAR 14-module Admin Command Portal in Arabic with `v2.5.0` badge, 5-role RBAC pill (`مشرف أول`), and 4-card Platform Readiness Strip.
- `05_Web_and_Admin_Screens/07_admin_command_dashboard_en.png` — **[UPDATED v2.5.0]** MASHWAR Admin Command Portal in English with `Super Admin` RBAC pill and live telemetry.
- `05_Web_and_Admin_Screens/08_admin_live_corridors_map.png` — Admin Corridors & Geo operations view managing active Qatar routes, provider density, and live traffic telemetry.
- `05_Web_and_Admin_Screens/09_public_parcel_tracking.png` — **[NEW v2.5.0]** Zero-PII public guest parcel tracking portal (`/track/`).

---

## Brand Usage Permissions | إرشادات الاستخدام الإعلامي

- **Clearspace:** Maintain a minimum clearspace equal to `1x` the height of the MASHWAR pin mark on all four sides of any logo lockup.
- **Color Integrity:** Use only the official light or dark logo files from `01_Logos/` on high-contrast backgrounds. Do not stretch, rotate, add drop shadows, or recolor the Warm Amber Gold pin tail.
- **Editorial & Press Use:** Journalists, startup accelerators, partners, and investors may use these assets directly for editorial coverage, evaluation decks, and official event profiles without alteration.
- **Contact:** For custom print vectors, press inquiries, or partnership requests, contact **info@mashwar.qa**.
