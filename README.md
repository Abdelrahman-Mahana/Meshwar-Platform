# مشوار — MASHWAR

**تطبيق واحد يجمع ثلاث حاجات الناس في قطر بتحتاجها كل يوم على نفس الطريق:**  
مقعد فاضي في مشوار بين المدن، طرد أو ورقة مستعجلة توصل في نفس اليوم، أو طلب توريد ومعدات لموقع عمل بفاتورة واضحة وكود استلام آمن.

*Shared trips, same-day parcels on the way, and smart worksite supply across Qatar — built with Flutter, Firebase, and a live in-app route map.*

---

## ليه بنينا «مشوار»؟ (What Problem We Solve)

أي حد عايش أو شغال في قطر بيعرف المشاكل اليومية دي عن قرب:
- مهندس في موقع بناء في **لوسيل** محتاج قطع كهرباء أو ريش حفر من **المنطقة الصناعية (شارع 10)** حالاً عشان الشغل ما يوقفش.
- موظف بيسوق يومياً من **الخور** أو **مسيعيد** أو **دخان** للدوحة ومعاه 3 كراسي فاضية، وفي نفس الوقت غيره بيدفع 100+ ريال في مشوار خاص.
- شخص محتاج يبعت عقد أو مفتاح أو طرد صغير لمدينة تانية في نفس اليوم، بدون ما يستنى شركات الشحن يومين أو يدور في جروبات واتساب بدون أي ضمان أو هوية واضحة.

**مشوار** بيجمع الثلاث خدمات دول في تجربة واحدة بسيطة، موثقة بالبطاقة القطرية (**11 رقم QID**) ورقم الجوال القطري (**+974**)، مع خريطة حية جوه التطبيق بأسلوب أوبر بتعرض المسار بالكامل والزحمة وحركة المركبة لحظة بلحظة.

---

## الخدمات الأساسية الثلاث في التطبيق

1. **الرحلات التشاركية والمقاعد (`Shared Trips`)**  
   المسافر ينشر رحلته وعدد المقاعد المتاحة (`1–6`) في 3 خطوات بسيطة، والراكب يبحث على نفس المحور أو ينشر طلب رحلة ويقارن العروض، مع خيار **سيدات فقط** ومشاركة خط السير مع العائلة وزر طوارئ قطر `999`.

2. **الطرود والأوراق على الطريق (`Route Parcels`)**  
   المسافر يقدر يفعّل خيار حمل الطرود والمظاريف على خط سيره (`envelope` / `small` / `medium`)، أو المرسل ينشر طلب طرد مفتوح، وكل شحنة محمية **بكودين سريين (4 أرقام للاستلام + 4 أرقام للتسليم)**.

3. **التوريد الميداني ومهام المواقع (`Smart Worksite Supply & Errands`)**  
   صاحب الموقع أو المستخدم يكتب طلبه (أو يختار من قوالب جاهزة لمواد الكهرباء والسباكة والمعدات)، يستقبل عروض من مزودين موثقين بالـ QID، يراجع صورة الفاتورة والمنتج من المحل، ويقفل الطلب **بكود تسليم من 6 خانات مشفّر بـ Salted SHA-256** (استخدام لمرة واحدة، بحد أقصى 5 محاولات وصلاحية 24 ساعة).

---

## أبرز المزايا الجاهزة فعلياً في الكود

- **خريطة حية بأسلوب أوبر داخل التطبيق (`web/maps/mashwar_uber_map.html`)**:
  - مبنية على Leaflet 1.9.4 المضمّنة محلياً داخل التطبيق بدون الاعتماد على CDN خارجي.
  - تعرض المسار الكامل تلقائياً (`fitBounds`) بدون قص، مع طرق حقيقية عبر OSRM وطبقات Google Maps + الزحمة المرورية الحية، و4 أنماط للعرض (خريطة جوجل، أسلوب أوبر، قمر صناعي، والوضع الليلي).
  - أيقونات مركبات متحركة تدور مع منحنيات الطريق حسب الخدمة: **سيارة سيدان** للرحلات، **فان توصيل** للطرود، **شاحنة توريد ذهبية** لمواقع العمل، ودبوس رادار نابض لمعاينة المواقع.
- **بداية نظيفة لأي حساب جديد**:
  - أي مستخدم يسجل حساب جديد يبدأ برصيد `0.00 ر.ق`، و`0` إشعارات وهمية، و`0` طلبات تجريبية، مع خطوات ترحيبية واضحة لإكمال اسمه ورقم جواله القطري وجهة الطوارئ.
- **تسوية مالية مباشرة وواضحة**:
  - نستخدم حالياً الدفع المباشر (**الدفع نقداً عند الاستلام** `cash_on_delivery` أو **تحويل بنكي مباشر مع رفع إيصال التحويل** `bank_transfer_manual`) وبحساب دقيق بالدرهم (`MoneyMinor`: `1 QAR = 100 dirhams`) بدون كسور عشرية عائمة.
  - الميزات الخاضعة لتراخيص خاصة (المحفظة المالية الرقمية، الضمان المالي المحتجز Escrow، والشحن التجاري الثقيل) مقفولة افتراضياً في `AppEnvironment` لحين استكمال التراخيص الرسمية في قطر (MoT / QCB / MoCI).
- **لوحة إدارة وعمليات مستقلة (`/admin/`)**:
  - محمية بتسجيل دخول Firebase وفحص سجل الموظف في `admin_staff/{uid}` مع 5 مستويات صلاحيات (`RBAC`).
  - تضم 14 وحدة عملية تشمل: لوحة الأرقام مع خريطة الزحمة الحية، مراجعة توثيق السائقين والمزودين (QID)، إدارة عمليات التوريد الميداني والتحويلات (الوحدة 13)، رسائل صفحة الهبوط والمستثمرين (الوحدة 12)، خريطة المحاور القطرية، البلاغات والنزاعات، وسجل التدقيق (`admin_audit_logs`).

---

## هيكل المشروع (Repository Layout)

```text
├── lib/
│   ├── main.dart                  # تطبيق المستخدمين (Consumer App)
│   ├── admin_main.dart            # لوحة الإدارة المستقلة (/admin/)
│   ├── core/                      # الألوان (#0F2A43 / #1B7F79 / #F5A524)، الإعدادات، الخرائط والمكونات
│   ├── data/                      # النماذج، المستودعات (Firebase + Dev Mocks)، خدمة الخرائط، وداتا الديمو
│   ├── features/ & screens/       # شاشات الرئيسية، الرحلات والطرود، التوريد، المحادثة، الحساب، ولوحة الإدارة
│   └── state/                     # AuthProvider, WorksiteProvider, RidesProvider, ParcelsProvider, BoardProvider, AdminProvider
├── web/maps/                      # محرك خريطة أوبر الحية + Leaflet 1.9.4 المضمّنة محلياً
├── functions/                     # Firebase Cloud Functions v2 (TypeScript / Node 22 / europe-west1)
├── landing_page/                  # صفحة التعريف والمستثمرين ثنائية اللغة (مع خريطة محاور حية ونموذج Firebase)
├── scripts/                       # سكريبتات البناء والتشغيل، تجهيز Firebase Auth، وزرع بيانات الـ 5 حسابات
├── test/                          # 200 اختبار آلي لـ Flutter (نماذج، مستودعات، شاشات، خرائط، وإدارة)
├── firestore.rules                # قواعد أمان Firestore (29 مجموعة، مختبرة على Emulator)
├── storage.rules                  # قواعد أمان Cloud Storage (ملفات KYC والفواتير <= 10MB)
└── docs/                          # التوثيق الهندسي، تقارير الاختبار، وخطة الامتثال والإطلاق في قطر
```

---

## التشغيل المحلي السريع (Quick Start)

### المتطلبات
- **Flutter SDK** `3.x` (تم الاختبار على `Flutter 3.47.9`)
- **Node.js** `22+` (لبناء واختبار `functions/` وتشغيل سكريبتات الديمو)
- **OpenJDK 21 LTS** و**Firebase CLI** (لتشغيل اختبارات قواعد الأمان على Emulators)

### 1) تثبيت الحزم وتشغيل التطبيق
```powershell
flutter pub get
Push-Location functions; npm install; Pop-Location

# تشغيل تطبيق المستخدم متصلاً بـ Firebase الحي (mashwar-qatar-2026-ec99d)
flutter run -d chrome

# تشغيل لوحة الإدارة المستقلة
flutter run -t lib/admin_main.dart -d chrome

# تشغيل ببيانات تطوير محلية بدون اتصال بـ Firebase (للتطوير فقط)
flutter run -d chrome --dart-define=APP_ENV=development --dart-define=USE_FIREBASE=false --dart-define=USE_DEV_MOCKS=true
```

### 2) بناء نسخة الإنتاج الكاملة (التطبيق + لوحة الإدارة)
```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_platform.ps1 -AppEnv production
```
ينتج السكريبت تطبيق المستخدم في `build/web` ولوحة الإدارة في `build/web/admin` مع ملف الفحص `build/web/health.json`.

### 3) تشغيل صفحة الهبوط (Landing Page)
```powershell
powershell -ExecutionPolicy Bypass -File run_landing_page.bat
# أو مباشرة:
npx serve -l tcp://127.0.0.1:8088 --no-port-switching -n landing_page
```

### 4) زرع 5 حسابات ديمو حقيقية ومترابطة على Firebase للتجربة
للتبديل بين حسابات مختلفة (طالب توريد، مزود معتمد، مسافرة سيدات فقط، حساب جديد نظيف، ومشرف إدارة):
```powershell
powershell -ExecutionPolicy Bypass -File scripts/seed_multi_account_demo.ps1
```

---

## التحقق والاختبارات الآلية

| المسار | الأمر | النتيجة المؤكدة |
| :--- | :--- | :--- |
| التحليل الساكن (Flutter) | `flutter analyze --no-pub` | **0 أخطاء / 0 تحذيرات** |
| اختبارات Flutter (الوحدة والواجهات والخرائط والإدارة) | `flutter test --no-pub` | **200 / 200 ناجح** |
| اختبارات أمان Cloud Functions v2 | `Push-Location functions; npm run build; npm test; Pop-Location` | **48 / 48 ناجح** (unit) + **32 / 32** (rules emulator) |
| اختبارات قواعد Firestore & Storage على Emulator | `powershell -File scripts/run_emulators_tests.ps1` | **10 / 10 ناجح** |

---

## خطوات ما قبل الإطلاق التجاري في قطر

الكود والبنية الأساسية جاهزة ومختبرة، وتبقى 4 خطوات تشغيلية وقانونية خارج الكود موثّقة بالتفصيل في [`docs/QATAR_COMPLIANCE_AND_RELEASE_PLAYBOOK.md`](docs/QATAR_COMPLIANCE_AND_RELEASE_PLAYBOOK.md):
1. **ترقية مشروع Firebase لخطة Blaze** لنشر Cloud Functions v2 وتفعيل رسائل SMS القطرية (`+974`) مع اختبارها على شرائح Ooredoo / Vodafone.
2. **تسجيل العلامة التجارية (مشوار / MASHWAR)** لدى وزارة التجارة والصناعة القطرية (MoCI) قبل الإطلاق التجاري العام.
3. **إصدار نسخ المتاجر الموقّعة (`.aab` / `.ipa`)** ورفعها لمراجعة Google Play وApp Store Connect.
4. **استكمال موافقات وزارة المواصلات (MoT) ومصرف قطر المركزي (QCB)** قبل تفعيل وحدات المحفظة المالية أو الضمان المالي المحتجز المؤجلة.

---

## فهرس التوثيق

- [نظرة عامة شاملة بالعربية على فكرة المشروع](MASHWAR_PROJECT_OVERVIEW_AR.md)
- [التدقيق الهندسي الشامل (Principal Engineering Audit)](PROJECT_AUDIT.md)
- [خارطة طريق التنفيذ (Implementation Roadmap)](IMPLEMENTATION_ROADMAP.md)
- [سجل التغييرات التقنية (Technical Changelog)](TECHNICAL_CHANGELOG.md)
- [تقرير الاختبارات والتحقق (Testing & Verification Report)](TESTING_REPORT.md)
- [تقييم الجاهزية للإنتاج (Production Readiness)](PRODUCTION_READINESS.md)
- [دليل الامتثال القطري وخطة الإطلاق](docs/QATAR_COMPLIANCE_AND_RELEASE_PLAYBOOK.md)
- [معمارية الباك إند](docs/backend/ARCHITECTURE.md)
- [مخطط قاعدة البيانات (29 مجموعة Firestore)](docs/backend/DATABASE_SCHEMA.md)
- [واجهة الدوال السحابية وآلة الحالات](docs/backend/API_AND_FUNCTIONS.md)
- [الأمان وقواعد Firestore وStorage](docs/backend/SECURITY.md)
- [إعداد Firebase وEmulators](docs/backend/FIREBASE_SETUP.md)
- [إعداد خرائط جوجل ومحرك الخريطة الحية](docs/backend/GOOGLE_MAPS_SETUP.md)
- [دليل صفحة الهبوط والمستثمرين](landing_page/README.md)

---

© 2026 **MASHWAR (مشوار)** — MIT License.
