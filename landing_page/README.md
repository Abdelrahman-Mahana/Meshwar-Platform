# RAFEEQAK (رفيقك السعودية — KSA) Public-First Landing Page

Bilingual (**Arabic RTL / English LTR**) public-first website and executive partner room for **RAFEEQAK Saudi Arabia**, showcasing intercity shared rides, same-day route parcels, and Vision 2030 worksite supply across Saudi Arabia's flagship highway corridors.

## Architecture (10 Sections)
1. **Sticky Glassmorphic Header** — Navigation links (including Guest Parcel Tracking & Partners/Investors pill), AR/EN toggle, and live app launch CTA.
2. **Hero Section** — 5-second Saudi Arabia value proposition, dual CTAs, floating iPhone showcase (`assets/mobile/app_home_hero.png`), and 4 platform scale KPI cards (13 Regions, 45 Geo-Hubs, 18 Corridors, 70% Savings).
3. **Interactive RAFEEQAK Live Map & SAR Route Calculator (`#corridors`)** — Embeds `maps/mashwar_live_map.html` with 4 RAFEEQAK themes (`standard`, `light`, `satellite`, `night`), 5 flagship Saudi corridors (`Riyadh ↔ Dammam`, `Jeddah ↔ Makkah`, `Riyadh ↔ Jeddah`, `Dammam ↔ Jubail Industrial`, `Riyadh 2nd Industrial ↔ KAFD/Diriyah`), trips/month slider (`1–22`), and Rider/Contractor Savings vs. Driver/Runner Earnings toggle in SAR.
4. **3 Core Services (`#services`)** — Full-bleed editorial photography (`assets/services/service_{rides,parcels,worksite}.jpg`) with SAR pricing and benefit bullets.
5. **How RAFEEQAK Works (`#how-it-works`)** — 3-step visual timeline from 30-second posting to Dual-OTP handover.
6. **Everyday Saudi Stories (`#stories`)** — Grounded scenarios from KAFD/Diriyah, Dammam–Jubail Industrial, and Jeddah–Makkah.
7. **Consumer App Walkthrough (`#showcase`)** — Interactive 5-screen consumer gallery (`app_home_hero`, `app_live_map_picker`, `app_ride_details`, `app_parcel_otp`, `app_worksite_supply`).
8. **Trust, Safety & Neutral Market Comparison (`#safety`)** — Inline SVG RAFEEQAK Trust Shield, 4 human safety pillars (National ID / Iqama KYC, Dual-OTP, Saudi 911 SOS, mada / STC Pay / Apple Pay), neutral category comparison matrix, and Driver/Runner partner band.
9. **Executive Room (`#investors`)** — Tabbed dark-executive section with 36-Month Financial Model (`js/charts.js` in USD/SAR @ 3.75), Operations Command Portal (`assets/web/admin_command_live.png`), and 12-Month Riyadh & KSA Launch Roadmap & Founder profile.
10. **Universal Live Firebase Contact Form (`#contact`)** — Connected to `js/firebase-contact.js` across 4 onboarding tracks.

## Local Preview
```powershell
npx serve -l tcp://127.0.0.1:8088 --no-port-switching -n landing_page
```
Then open `http://127.0.0.1:8088`.
