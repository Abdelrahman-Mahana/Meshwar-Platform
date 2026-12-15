# RAFEEQAK — Vercel Production Deployment Guide
# رفيقك — دليل النشر على Vercel للإنتاج

A crisp, step-by-step production deployment guide for **RAFEEQAK (`Abdelrahman-Mahana/Meshwar-Platform`)** on **Vercel**.

دليل عملي ومختصر لنشر منصة **رفيقك (`Abdelrahman-Mahana/Meshwar-Platform`)** على **Vercel** لبيئة الإنتاج.

---

## 1. Option A (Recommended) — GitHub Auto-Deploy on Vercel
## 1. الخيار أ (موصى به) — النشر التلقائي عبر GitHub على Vercel

Deploy directly from GitHub with automatic CI/CD builds on every push.

انشر المشروع مباشرة من GitHub مع بناء ونشر تلقائي عند كل تحديث.

1. Open **[vercel.com/new](https://vercel.com/new)** and sign in with GitHub.
   افتح **[vercel.com/new](https://vercel.com/new)** وسجّل الدخول بحساب GitHub.
2. Select and import the repository: **`Abdelrahman-Mahana/Meshwar-Platform`**.
   اختر واستورد المستودع: **`Abdelrahman-Mahana/Meshwar-Platform`**.
3. Keep the default project settings (configured automatically by `vercel.json` + `scripts/vercel_build.sh`):
   أبقِ إعدادات المشروع كما هي (مُعدّة تلقائياً عبر `vercel.json` و `scripts/vercel_build.sh`):
   - **Framework Preset / إطار العمل:** `Other`
   - **Root Directory / المجلد الجذري:** `.`
   - **Build & Output Settings / إعدادات البناء والمخرجات:** Leave untouched (auto-handled by `vercel.json` + `scripts/vercel_build.sh`). / اتركها بدون تعديل (تُدار تلقائياً).
4. *(Optional)* Add environment variables from [Section 4](#4-optional-environment-variables-on-vercel).
   *(اختياري)* أضف متغيرات البيئة الموضحة في القسم 4 أدناه.
5. Click **Deploy** / اضغط **Deploy**.

---

## 2. Option B — Instant CLI Deploy from Local `build/web`
## 2. الخيار ب — النشر الفوري عبر سطر الأوامر من `build/web` المحلي

Already built `build/web` locally? Deploy straight to Vercel production in **~15 seconds** without waiting for a remote Flutter build.

هل لديك مجلد `build/web` مبني محلياً بالفعل؟ انشر مباشرة إلى بيئة الإنتاج على Vercel خلال **~15 ثانية** دون انتظار البناء السحابي لـ Flutter.

```bash
# First time only (if not logged in) / للمرة الأولى فقط (في حال عدم تسجيل الدخول)
npx vercel login

# Instant production deploy from local build/web / نشر فوري للإنتاج من build/web المحلي
npx vercel build/web --prod
```

> **Tip / ملاحظة:** Follow the interactive prompt on the first run to link or create your Vercel project. Subsequent runs deploy immediately to production.
> اتبع التعليمات التفاعلية في المرة الأولى لربط المشروع على Vercel، وبعدها سيتم النشر للإنتاج مباشرة.

---

## 3. Mandatory 1-Minute Post-Deploy Step — Firebase Authorized Domains
## 3. خطوة إلزامية بعد النشر (دقيقة واحدة) — النطاقات المصرح بها في Firebase

Without this step, Firebase Auth (Email, Phone OTP, and Google Sign-In) will fail with `auth/unauthorized-domain`.

بدون هذه الخطوة، ستفشل مصادقة Firebase (البريد الإلكتروني، رمز الهاتف، وتسجيل الدخول بـ Google) بسبب خطأ `auth/unauthorized-domain`.

1. Open the **[Firebase Console](https://console.firebase.google.com/)** for project **`mashwar-qatar-2026-ec99d`**.
   افتح **[Firebase Console](https://console.firebase.google.com/)** واختر المشروع **`mashwar-qatar-2026-ec99d`**.
2. Go to **Authentication** → **Settings** → **Authorized domains**.
   انتقل إلى **Authentication** ← **Settings** ← **Authorized domains**.
3. Click **Add domain** and add:
   اضغط **Add domain** وأضف النطاقات التالية:
   - Your Vercel deployment domain (e.g. `your-project.vercel.app` / `*.vercel.app` domain assigned by Vercel)
     نطاق Vercel الخاص بك (مثل `your-project.vercel.app`)
   - Your custom production domain: **`mashwar.sa`** (and `www.mashwar.sa` if configured)
     النطاق المخصص للإنتاج: **`mashwar.sa`** (و `www.mashwar.sa` إن وُجد)
4. Save — Email, Phone, and Google Auth work immediately.
   احفظ — ستعمل مصادقة البريد والهاتف و Google فوراً.

---

## 4. Optional Environment Variables on Vercel
## 4. متغيرات البيئة الاختيارية على Vercel

Configure these under **Vercel Dashboard → Project → Settings → Environment Variables** (then trigger a redeploy if added after the first deploy):

يمكنك إضافتها من **لوحة Vercel ← المشروع ← Settings ← Environment Variables** (ثم إعادة النشر إذا أضيفت بعد النشر الأول):

| Variable / المتغير | Required / مطلوب؟ | Purpose (EN) | الغرض (AR) |
| :--- | :---: | :--- | :--- |
| `GOOGLE_MAPS_API_KEY` | Optional / اختياري | Google Maps SDK, Places & Directions API key (restrict by HTTP referrer to your Vercel domain & `mashwar.sa`). | مفتاح Google Maps للخرائط والأماكن والاتجاهات (يُفضّل تقييده بنطاق Vercel و `mashwar.sa`). |
| `ERROR_REPORTING_ENDPOINT` | Optional / اختياري | Remote webhook/endpoint URL to receive production error & crash reports. | رابط نقطة نهاية (Webhook) لاستقبال تقارير الأخطاء والأعطال في الإنتاج. |

---

## 5. Post-Deploy Verification Checklist
## 5. قائمة التحقق بعد النشر

Replace `https://<your-domain>` with your live Vercel URL or `https://mashwar.sa` and verify every item:

استبدل `https://<your-domain>` برابط Vercel المنشور أو `https://mashwar.sa` وتحقق من كل بند:

- [ ] **`/`** — Main RAFEEQAK web app loads cleanly with no broken assets or CSP errors.
      التطبيق الرئيسي لرفيقك يعمل بسلاسة دون أخطاء في الملفات أو سياسات الأمان (CSP).
- [ ] **`/landing/`** — Marketing landing page loads and displays properly (Arabic/English).
      صفحة الهبوط التعريفية تعمل وتظهر بشكل سليم.
- [ ] **`/admin/`** — Admin portal loads and handles client-side navigation.
      لوحة تحكم الإدارة تعمل وتدعم التنقل بين الصفحات.
- [ ] **`/track/`** — Live trip tracking page loads properly.
      صفحة تتبع الرحلة المباشر تعمل بشكل صحيح.
- [ ] **`/health.json`** *(also `/health`)* — Returns HTTP `200 OK` with valid JSON and `no-cache` headers.
      يُرجع حالة `200 OK` وبيانات JSON صالحة مع ترويسة `no-cache`.
- [ ] **WebRTC Microphone Permission Prompt** — Starting an in-app voice call prompts the browser for microphone permission (`Permissions-Policy: microphone=(self)` is configured in `vercel.json`).
      طلب إذن الميكروفون لمكالمات WebRTC يظهر تلقائياً عند بدء مكالمة صوتية داخل التطبيق.
- [ ] **Live Map Tiles** — Interactive map renders tiles smoothly (OpenStreetMap / Google tiles) without failed network requests.
      بلاطات الخريطة المباشرة تتحمل بسلاسة دون أخطاء في الشبكة.
- [ ] **Firebase Auth** — Sign-in (Email / Phone / Google) succeeds on the deployed domain after completing Section 3.
      تسجيل الدخول عبر Firebase يعمل بنجاح على النطاق المنشور بعد إتمام القسم 3.
