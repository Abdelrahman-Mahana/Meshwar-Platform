# مشوار السعودية — حسابات العرض التفاعلي | MASHWAR KSA Demo Accounts

> **البيئة المستهدفة / Target Firebase Project:** `mashwar-qatar-2026-ec99d`  
> **أمر التشغيل / Seed Command:** `node scripts/seed_ksa_demo.mjs --wipe-auth`  
> **أمر التحقق / Verify Command:** `node scripts/seed_ksa_demo.mjs --verify-only`  
> **العملة / Currency:** الريال السعودي (SAR / ر.س)

---

## 1. الحسابات الثمانية الجاهزة | The 8 Saudi Arabia Demo Accounts

| # | البريد الإلكتروني (Email) | كلمة المرور (Password) | الاسم (Display Name) | الدور / الشخصية (Role / Persona) | المدينة (City) | الجوال (Phone) | الهوية الوطنية (National ID) | الرصيد (SAR) | حالة المزود / الصلاحيات |
|---|---|---|---|---|---|---|---|---|---|
| 1 | `admin@mashwar.sa` | `set MASHWAR_SEED_KSA_PASSWORD_ADMIN` | عبدالرحمن القحطاني | مشرف عام / مركز القيادة — Super Admin / Command Center | الرياض | `+966500001000` | `1011223344` | `0.00` | `{ admin: true, role: 'superAdmin' }` |
| 2 | `fahad.driver@mashwar.sa` | `set MASHWAR_SEED_KSA_PASSWORD_FAHAD` | فهد العتيبي | كابتن بين المدن ومزود معتمد — Approved Provider & Verified Intercity Captain (تويوتا كامري 2025 أبيض) | الرياض | `+966501112233` | `1045892311` | `1,450.00` | `approved` / `approved` |
| 3 | `saud.supplier@mashwar.sa` | `set MASHWAR_SEED_KSA_PASSWORD_SAUD` | سعود الدوسري | أخصائي توريد المواقع الإنشائية — Approved Provider & Worksite Supply Specialist (فورد رينجر 2025) | الرياض | `+966552223344` | `1078234512` | `2,180.00` | `approved` / `approved` |
| 4 | `noura.traveler@mashwar.sa` | `set MASHWAR_SEED_KSA_PASSWORD_NOURA` | نورة الشمري | كابتن رحلات سيدات وطلب توثيق معلق — Ladies-Only Captain & Pending Provider KYC (هيونداي سوناتا 2024 لؤلؤي) | جدة | `+966543334455` | `1092345613` | `420.00` | `pending` / `underReview` |
| 5 | `khalid.requester@mashwar.sa` | `set MASHWAR_SEED_KSA_PASSWORD_KHALID` | م. خالد الحربي | عميل نشط ومدير مشاريع — Active Customer / Project Manager Requester | الرياض | `+966534445566` | `1034567814` | `650.00` | مستخدم موثق + ملف أعمال وموقعان محفوظان |
| 6 | `sara.passenger@mashwar.sa` | `set MASHWAR_SEED_KSA_PASSWORD_SARA` | سارة الغامدي | راكبة رحلات سيدات ومرسلة طرود — Active Ladies-Only Passenger & Parcel Sender | جدة | `+966565556677` | `1065678915` | `310.00` | مستخدمة موثقة (`ladiesOnlyPreference: true`) |
| 7 | `omar.contractor@mashwar.sa` | `set MASHWAR_SEED_KSA_PASSWORD_OMAR` | عمر الزهراني | مقاول وطالب توريدات صناعية — Contractor / Bulk Worksite Supply Requester | الدمام | `+966596667788` | `1086789016` | `920.00` | مستخدم موثق + ملف أعمال وموقع الجبيل الصناعية |
| 8 | `tariq.new@mashwar.sa` | `set MASHWAR_SEED_KSA_PASSWORD_TARIQ` | طارق السبيعي | مستخدم جديد تماماً (صفحة بيضاء) — Fresh Clean-Slate Saudi User | الرياض | `+966507778899` | `1027890117` | `0.00` | حساب جديد بدون أي طلبات أو رحلات أو محادثات أو إشعارات |

---

## 2. رموز التسليم السرية (SHA-256 Handover Codes)

| معرف الطلب (Request ID) | الحالة (Status) | الموقع (Worksite) | الطالب (Requester) | المزود (Provider) | رمز التسليم (Handover Code) |
|---|---|---|---|---|---|
| `ksa_wr_04_accepted` | `accepted` | الجبيل الصناعية | عمر الزهراني | سعود الدوسري | `K7M4P9` |
| `ksa_wr_05_in_prog` | `in_progress` | بوابة الدرعية | م. خالد الحربي | سعود الدوسري | `Q9R3W8` |
| `ksa_wr_06_picked_up` | `picked_up` | واجهة الخبر | عمر الزهراني | سعود الدوسري | `M4N8X2` |
| `ksa_wr_07_in_transit` | `in_transit` | كافد الرياض | م. خالد الحربي | سعود الدوسري | `H6P2V5` |
| `ksa_wr_08_deliv_pend` | `delivered_pending_confirmation` | بوابة الدرعية | م. خالد الحربي | سعود الدوسري | `T5K9B3` |

---

## 3. ملخص البيانات السعودية المُدرجة | Seeded KSA Ecosystem Summary

### أ. الرحلات والحجوزات (Rides & Bookings)
- **6 رحلات نشطة بين المدن السعودية (`rides`):**
  - `ksa_ride_01`: الرياض ← الدمام (فهد العتيبي، `95 SAR`، حجز فوري + طرود)
  - `ksa_ride_02`: جدة ← مكة المكرمة (نورة الشمري، `45 SAR`، سيدات فقط + حجز فوري)
  - `ksa_ride_03`: الرياض ← القصيم (فهد العتيبي، `85 SAR`، حجز فوري)
  - `ksa_ride_04`: الخبر ← الرياض (سعود الدوسري، `100 SAR`، طرود)
  - `ksa_ride_05`: جدة ← المدينة المنورة (نورة الشمري، `110 SAR`، سيدات فقط)
  - `ksa_ride_06`: الدمام ← الرياض (فهد العتيبي، `95 SAR`، حجز فوري)
- **4 حجوزات (`bookings`):** مؤكدان (`khalid` مع `fahad` رمز `4821`، `sara` مع `noura` رمز `7315`)، وحجز معلق (`sara` مع `noura` رمز `6294`)، وحجز مكتمل (`khalid` مع `fahad` رمز `3190`).

### ب. الطرود والأمانات (Parcels & Parcel Secrets)
- **5 طرود تغطي جميع الحالات الخمس (`requested`, `accepted`, `handedOver`, `inTransit`, `delivered`)** مع مستندات `parcel_secrets` المطابقة عبر مسارات: جدة ← مكة المكرمة، الرياض ← الدمام، الخبر ← الرياض، الرياض ← جدة.

### ج. توريد المواقع الإنشائية (Worksite Supply Requests & Offers)
- **13 طلباً في `work_requests`** تغطي **جميع الحالات الـ 11** (`open`, `offer_received`, `offer_selected`, `accepted`, `in_progress`, `picked_up`, `in_transit`, `delivered_pending_confirmation`, `completed` ×2، `disputed`, `cancelled`) عبر مشاريع ومواقع سعودية: **كافد الرياض، بوابة الدرعية، القدية، ميناء جدة الإسلامي، واجهة الخبر، الجبيل الصناعية**.
- **11 عرضاً في `work_offers`** (بما في ذلك عرضان متنافسان من سعود الدوسري وفهد العتيبي على `ksa_wr_02_offers`) + **14 حدث تتبع في `request_events`** + **تقييمان 5 نجوم في `ratings`**.

### د. لوحة الإعلانات المجتمعية (Community Board Ads & Offers)
- **6 إعلانات سعودية نشطة (`board_ads`)** تشمل الأنواع: `rideRequest`, `rideOffer` (عام وسيدات), `parcelRequest`, `errandService`, `goodsDelivery` مع **عرضين فرعيين في `board_ads/{id}/offers`**.

### هـ. المحادثات المباشرة (Conversations & Messages)
- **4 محادثات عربية سعودية ثرية (12 رسالة)** مزودة بدبابيس خرائط Google Maps السعودية:
  1. `م. خالد الحربي` ↔ `فهد العتيبي` — رحلة الرياض ← الدمام (دبوس كافد الرياض `24.7648,46.6408`)
  2. `م. خالد الحربي` ↔ `سعود الدوسري` — توريد بوابة الدرعية (تأكيد رمز التسليم `T5K9B3`)
  3. `سارة الغامدي` ↔ `نورة الشمري` — رحلة سيدات جدة ← مكة المكرمة (دبوس جدة `21.5433,39.1728`)
  4. `عمر الزهراني` ↔ `سعود الدوسري` — توريد الدمام / واجهة الخبر (دبوس الدمام/الخبر `26.2794,50.2083`)

### و. الإشعارات والمحفظة والتنبيهات (Notifications, Wallet & Route Alerts)
- **19 إشعاراً موزعاً على المستخدمين النشطين:** `khalid` (4)، `fahad` (3)، `saud` (3)، `noura` (3)، `sara` (2)، `omar` (2)، `admin` (2 تنبيه إداري: توثيق نورة + نزاع ميناء جدة)، و**`0` إشعار لـ `tariq.new@mashwar.sa`**.
- **17 معاملة محفظة في `wallet_transactions`** مطابقة تماماً لأرصدة المحافظ بالريال السعودي (SAR)، و**3 تنبيهات مسار في `route_alerts`**.
