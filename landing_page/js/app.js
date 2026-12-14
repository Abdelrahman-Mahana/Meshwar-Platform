/* MASHWAR Saudi Arabia — Pre-Launch Interactive Frontend Controller */
(function () {
  "use strict";

  /* --------------------------------------------------------------------------
   * Structured Data (Honest Pre-Launch, Bilingual AR / EN)
   * ------------------------------------------------------------------------*/

  const HOW_STEPS = {
    rides: {
      ar: [
        {
          title: "حدّد المسار والتوقيت",
          desc: "اختر مدينة الانطلاق والوجهة والتاريخ المناسب، أو انشر المقاعد المتاحة في رحلتك بين المدن.",
        },
        {
          title: "استعرض الرحلات الموثّقة",
          desc: "اطّلع على تفاصيل المسار والمقاعد المتاحة وبيانات المركبة وخيارات التصفية المناسبة لاحتياجك.",
        },
        {
          title: "اطلب المقعد بوضوح",
          desc: "راجع التكلفة المعلنة مسبقاً وتفاصيل نقاط التجمع قبل إرسال طلب الحجز دون رسوم مخفية.",
        },
        {
          title: "موافقة وتأكيد داخل المنصة",
          desc: "يراجع الطرفان الملفات الموثّقة ويُؤكّد الحجز مباشرة داخل التطبيق بسجل واضح.",
        },
        {
          title: "تنسيق خاص وآمن",
          desc: "تواصل عبر المحادثة الداخلية أو الاتصال الصوتي داخل التطبيق دون الحاجة لكشف رقمك الشخصي.",
        },
        {
          title: "انطلاق ومتابعة حية",
          desc: "انطلق من نقطة التجمع المتفق عليها مع متابعة حية للمسار وإمكانية مشاركته مع العائلة.",
        },
        {
          title: "وصول وتقييم متبادل",
          desc: "عند انتهاء الرحلة يُغلق الطلب بسلاسة مع تقييم متبادل يعزّز الثقة وجودة التجربة.",
        },
      ],
      en: [
        {
          title: "Set Your Route & Timing",
          desc: "Choose your departure city, destination, and preferred date — or list available seats on your intercity drive.",
        },
        {
          title: "Browse Verified Trips",
          desc: "Compare available trips on the same corridor with vehicle details, driver ratings, and ride preferences.",
        },
        {
          title: "Request Your Seat Upfront",
          desc: "Review transparent cost sharing and agreed pickup points before sending a booking request.",
        },
        {
          title: "Profile Review & Confirmation",
          desc: "Both rider and driver review verified profiles and confirm the booking directly inside the app.",
        },
        {
          title: "Private In-App Coordination",
          desc: "Coordinate timing and pickup details via private chat or in-app voice without exposing personal numbers.",
        },
        {
          title: "Departure & Live Tracking",
          desc: "Meet at the agreed pickup point with live corridor tracking and optional family route sharing.",
        },
        {
          title: "Safe Arrival & Mutual Rating",
          desc: "Complete the trip smoothly and leave a mutual rating that reinforces community accountability.",
        },
      ],
    },

    parcels: {
      ar: [
        {
          title: "أدخل تفاصيل الطرد",
          desc: "حدّد نقطتي الاستلام والتسليم ووصف الطرد وحجمه مع إمكانية إرفاق صورة توضيحية.",
        },
        {
          title: "مطابقة مع مسافر على الطريق",
          desc: "يُعرض طلبك على مسافرين موثّقين متجهين فعلياً عبر نفس المسار بين مدن المملكة.",
        },
        {
          title: "قارن العروض واختر الأنسب",
          desc: "راجع عروض التوصيل ووقت الوصول المتوقع وملف المسافر قبل اعتماد الطلب.",
        },
        {
          title: "تسليم مؤمّن بكود استلام",
          desc: "عند تسليم الطرد للمسافر يُوثّق الاستلام عبر كود استلام سري يبدأ العهدة بوضوح.",
        },
        {
          title: "متابعة حية على المسار",
          desc: "تابع تقدم الطرد عبر المسار وشارك رابط التتبع مع المستلم لمعرفة توقيت الوصول.",
        },
        {
          title: "تأكيد التسليم بكود سري",
          desc: "لا يُغلق الطلب إلا بعد مطابقة كود التسليم السري لدى المستلم الفعلي للتحقق من الاستلام.",
        },
        {
          title: "إغلاق موثّق وتقييم",
          desc: "يُحفظ توثيق التسليم في سجل الطلب مع تقييم متبادل يضمن استمرار الموثوقية.",
        },
      ],
      en: [
        {
          title: "Enter Parcel Details",
          desc: "Specify pickup and drop-off locations, parcel dimensions, and description with an optional photo.",
        },
        {
          title: "Match With a Route Traveler",
          desc: "Your request is surfaced to verified travelers already heading along the same Saudi corridor.",
        },
        {
          title: "Compare Quotes & Profiles",
          desc: "Review delivery offers, expected arrival windows, and verified traveler profiles before confirming.",
        },
        {
          title: "Handover With Pickup OTP",
          desc: "Confirm parcel custody at handover using a secret Pickup OTP code logged in the app.",
        },
        {
          title: "Live Corridor Visibility",
          desc: "Track route progress and share a tracking link with the recipient so everyone stays informed.",
        },
        {
          title: "Verify With Delivery OTP",
          desc: "The delivery closes only when the actual recipient verifies handover with their secret Delivery OTP.",
        },
        {
          title: "Logged Closure & Rating",
          desc: "Final handover is recorded in the order history alongside a transparent mutual rating.",
        },
      ],
    },

    worksite: {
      ar: [
        {
          title: "حدّد احتياج موقع العمل",
          desc: "أضف قائمة المواد أو القطع المطلوبة (كهرباء، سباكة، عدد، مستلزمات) وموقع التسليم بدقة.",
        },
        {
          title: "استقبل عروض المنفّذين",
          desc: "يتقدّم منفّذون ومورّدون موثّقون قريبون من مناطق التوريد بعروض واضحة للتكلفة والوقت.",
        },
        {
          title: "اعتماد العرض وتأكيد المواصفات",
          desc: "اختر العرض المناسب وتواصل مباشرة داخل التطبيق لتأكيد المواصفات والكميات قبل الشراء.",
        },
        {
          title: "الشراء ومراجعة صورة الفاتورة",
          desc: "يرفق المنفّذ صورة القطع وفاتورة المتجر الفعلية داخل الطلب لمراجعتها واعتمادها قبل التحرّك.",
        },
        {
          title: "توصيل مباشر إلى الموقع",
          desc: "يتجه المنفّذ مباشرة إلى موقع العمل مع متابعة حية للوصول دون توقّف فريقك.",
        },
        {
          title: "فحص المواد واستلام بكود سري",
          desc: "يفحص مسؤول الموقع المواد والفاتورة ثم يؤكد الاستلام عبر كود التسليم السري.",
        },
        {
          title: "تسوية شفافة وحفظ السجل",
          desc: "يُغلق الطلب مع حفظ صورة الفاتورة وسجل التسليم للرجوع إليها بسهولة في محاسبة المشروع.",
        },
      ],
      en: [
        {
          title: "Define Worksite Requirements",
          desc: "List needed items or parts (electrical, plumbing, tools, supplies) and pin the exact site location.",
        },
        {
          title: "Receive Runner Offers",
          desc: "Verified runners near supply hubs submit transparent offers covering delivery fee and arrival window.",
        },
        {
          title: "Approve & Confirm Specs",
          desc: "Select the best offer and verify exact part specifications via private in-app chat before purchase.",
        },
        {
          title: "Purchase & Receipt Review",
          desc: "The runner uploads item photos and the actual store invoice inside the order for your approval.",
        },
        {
          title: "Direct Dispatch to Site",
          desc: "Track live delivery straight to your project gate so field crews stay on schedule.",
        },
        {
          title: "On-Site Check & Delivery OTP",
          desc: "The site lead inspects the items and receipt, then confirms handover with the secret Delivery OTP.",
        },
        {
          title: "Transparent Settlement & Log",
          desc: "Close the request cleanly with the store invoice and handover log saved for project records.",
        },
      ],
    },
  };

  const SAUDI_ROUTES = {
    "riyadh-jeddah": {
      id: "riyadh-jeddah",
      cities: ["riyadh", "jeddah"],
      services: ["rides", "parcels"],
      title: { ar: "الرياض ↔ جدة", en: "Riyadh ↔ Jeddah" },
      distance: { ar: "نحو 950 كم (تقديري)", en: "~950 km (approx.)" },
      highway: {
        ar: "طريق الرياض – الطائف – جدة السريع (طريق 40)",
        en: "Riyadh–Taif–Jeddah Expressway (Route 40)",
      },
      note: {
        ar: "تصوّر توضيحي للمسار بين الوسطى والغربية — تتوسع التغطية الفعلية تدريجياً وفق مراحل الإطلاق.",
        en: "Illustrative corridor linking Central & Western regions — live coverage expands progressively across launch phases.",
      },
    },
    "riyadh-dammam": {
      id: "riyadh-dammam",
      cities: ["riyadh", "dammam", "khobar"],
      services: ["rides", "parcels", "worksite"],
      title: { ar: "الرياض ↔ الدمام والخبر", en: "Riyadh ↔ Dammam & Al Khobar" },
      distance: { ar: "نحو 395 كم (تقديري)", en: "~395 km (approx.)" },
      highway: {
        ar: "طريق الرياض – الدمام السريع (طريق 40)",
        en: "Riyadh–Dammam Highway (Route 40)",
      },
      note: {
        ar: "تصوّر توضيحي لأحد أكثر المحاور حركة بين العاصمة والمنطقة الشرقية للرحلات والطرود والتوريد.",
        en: "Illustrative corridor connecting the capital and Eastern Province for rides, parcels, and worksite runs.",
      },
    },
    "makkah-madinah": {
      id: "makkah-madinah",
      cities: ["makkah", "madinah"],
      services: ["rides", "parcels"],
      title: { ar: "مكة المكرمة ↔ المدينة المنورة", en: "Makkah ↔ Madinah" },
      distance: { ar: "نحو 450 كم (تقديري)", en: "~450 km (approx.)" },
      highway: {
        ar: "طريق الهجرة السريع (طريق 15)",
        en: "Al-Hijrah Expressway (Route 15)",
      },
      note: {
        ar: "تصوّر توضيحي لمحور التنقل الحيوي بين مكة المكرمة والمدينة المنورة للرحلات والطرود الموثّقة.",
        en: "Illustrative intercity corridor between Makkah and Madinah for verified rides and corridor parcels.",
      },
    },
    "riyadh-qassim": {
      id: "riyadh-qassim",
      cities: ["riyadh", "qassim"],
      services: ["rides", "parcels", "worksite"],
      title: { ar: "الرياض ↔ القصيم (بريدة)", en: "Riyadh ↔ Qassim (Buraydah)" },
      distance: { ar: "نحو 355 كم (تقديري)", en: "~355 km (approx.)" },
      highway: {
        ar: "طريق الرياض – القصيم السريع (طريق 65)",
        en: "Riyadh–Qassim Expressway (Route 65)",
      },
      note: {
        ar: "تصوّر توضيحي لمحور شمال الوسطى لتنقل الأفراد وتوصيل المستندات وتوريد الاحتياجات.",
        en: "Illustrative Central–North corridor supporting shared travel, document delivery, and site supplies.",
      },
    },
    "dammam-jubail": {
      id: "dammam-jubail",
      cities: ["dammam", "khobar", "jubail"],
      services: ["rides", "parcels", "worksite"],
      title: { ar: "الدمام والخبر ↔ الجبيل الصناعية", en: "Dammam & Khobar ↔ Jubail Industrial" },
      distance: { ar: "نحو 105 كم (تقديري)", en: "~105 km (approx.)" },
      highway: {
        ar: "طريق الظهران – الجبيل السريع",
        en: "Dhahran–Jubail Expressway",
      },
      note: {
        ar: "تصوّر توضيحي لمحور التنقل اليومي والقطاع الصناعي في المنطقة الشرقية.",
        en: "Illustrative daily commuter and industrial supply corridor in the Eastern Province.",
      },
    },
    "jeddah-makkah": {
      id: "jeddah-makkah",
      cities: ["jeddah", "makkah"],
      services: ["rides", "parcels", "worksite"],
      title: { ar: "جدة ↔ مكة المكرمة", en: "Jeddah ↔ Makkah" },
      distance: { ar: "نحو 80 كم (تقديري)", en: "~80 km (approx.)" },
      highway: {
        ar: "طريق الحرمين – مكة السريع",
        en: "Al-Haramain – Makkah Expressway",
      },
      note: {
        ar: "تصوّر توضيحي لمحور قصير عالي الوتيرة للتنقل والطرود وتوريد احتياجات المشاريع.",
        en: "Illustrative high-frequency corridor for daily travel, urgent parcels, and site procurement.",
      },
    },
  };

  const SERVICE_LABELS = {
    rides: { ar: "الرحلات التشاركية", en: "Shared Rides" },
    parcels: { ar: "توصيل الطرود", en: "Route Parcels" },
    worksite: { ar: "توريد مواقع العمل", en: "Worksite Supply" },
  };

  const PRODUCT_SCREENS = {
    home: {
      img: "./assets/mobile/app_home_v25.png",
      alt: {
        ar: "الشاشة الرئيسية لتطبيق مشوار السعودية",
        en: "MASHWAR Saudi Arabia unified app home screen",
      },
      badge: { ar: "الشاشة الرئيسية", en: "Unified Home" },
      title: {
        ar: "كل خدماتك في واجهة واحدة واضحة",
        en: "All Three Services in One Clear Hub",
      },
      desc: {
        ar: "انتقل بلمسة واحدة بين الرحلات التشاركية وتوصيل الطرود وتوريد مواقع العمل بواجهة عربية وإنجليزية سلسة.",
        en: "Switch seamlessly between Shared Rides, Route Parcels, and Worksite Supply in a bilingual Arabic & English experience.",
      },
      points: {
        ar: [
          "تبديل فوري بين خدمات مشوار الثلاث دون تعقيد",
          "وصول سريع للطلبات النشطة والمسارات المتاحة",
          "دعم كامل للغتين العربية (RTL) والإنجليزية (LTR)",
        ],
        en: [
          "One-tap switching across all three MASHWAR services",
          "Quick access to active trips, parcels, and supply orders",
          "Native Arabic (RTL) and English (LTR) interface",
        ],
      },
    },
    ride: {
      img: "./assets/mobile/app_ride_details.png",
      alt: {
        ar: "شاشة تفاصيل الرحلة والمقاعد في تطبيق مشوار",
        en: "MASHWAR intercity ride details and seat booking screen",
      },
      badge: { ar: "الرحلات التشاركية", en: "Shared Rides" },
      title: {
        ar: "تفاصيل الرحلة والمقاعد قبل الحجز",
        en: "Full Route & Seat Clarity Upfront",
      },
      desc: {
        ar: "اطّلع على نقاط الانطلاق والوصول وعدد المقاعد المتاحة وبيانات السائق الموثّق قبل تأكيد حجزك.",
        en: "Review departure timing, pickup points, open seats, and verified driver profiles before booking.",
      },
      points: {
        ar: [
          "عرض واضح لتوقيت الانطلاق والمقاعد المتاحة",
          "ملف سائق موثّق ومراجعة تقييمات الأعضاء",
          "تنسيق مباشر عبر المحادثة والاتصال داخل التطبيق",
        ],
        en: [
          "Clear departure schedule and real-time seat availability",
          "Verified driver profile and community rating visibility",
          "Private in-app chat and voice coordination",
        ],
      },
    },
    parcel: {
      img: "./assets/mobile/app_parcel_otp.png",
      alt: {
        ar: "شاشة تتبع الطرود وتأكيد التسليم بكود سري في تطبيق مشوار",
        en: "MASHWAR parcel tracking and Dual-OTP handover screen",
      },
      badge: { ar: "توصيل الطرود", en: "Route Parcels" },
      title: {
        ar: "تسليم مؤمّن بكود استلام وتسليم",
        en: "Protected Handover With Dual-OTP",
      },
      desc: {
        ar: "تابع حالة الطرد خطوة بخطوة مع كود استلام وكود تسليم سري يضمنان وصول الأمانة للمستلم الصحيح.",
        en: "Follow parcel milestones with separate Pickup and Delivery verification codes for accountable handoff.",
      },
      points: {
        ar: [
          "كود استلام وكود تسليم سري لكل طرد",
          "مشاركة حالة التتبع مع المستلم بسهولة",
          "توثيق كامل لحالة الطلب من الاستلام حتى الإغلاق",
        ],
        en: [
          "Separate secret Pickup and Delivery OTP codes",
          "Shareable tracking updates for the recipient",
          "Complete milestone log from pickup to final handover",
        ],
      },
    },
    worksite: {
      img: "./assets/mobile/app_worksite_supply.png",
      alt: {
        ar: "شاشة توريد مواقع العمل ومراجعة الفاتورة في تطبيق مشوار",
        en: "MASHWAR worksite supply and store invoice verification screen",
      },
      badge: { ar: "توريد مواقع العمل", en: "Worksite Supply" },
      title: {
        ar: "عروض شفافة ومراجعة فاتورة المتجر",
        en: "Transparent Quotes & Store Receipt Checks",
      },
      desc: {
        ar: "قارن عروض المنفّذين وراجع صورة المواد وفاتورة الشراء الفعلية قبل التوصيل المباشر إلى موقع العمل.",
        en: "Compare runner offers and verify item photos alongside the actual store receipt before site delivery.",
      },
      points: {
        ar: [
          "مقارنة عروض المنفّذين وتوقيت الوصول المتوقع",
          "رفع صورة المواد وفاتورة المحل داخل الطلب للموافقة",
          "إغلاق الاستلام في الموقع بكود سري وسجل محفوظ",
        ],
        en: [
          "Compare runner quotes and expected arrival times",
          "Inspect actual store invoice and item photos in-app",
          "Confirm on-site delivery with OTP and saved audit log",
        ],
      },
    },
    map: {
      img: "./assets/mobile/app_live_map_picker.png",
      alt: {
        ar: "شاشة الخريطة التفاعلية وتحديد المواقع في تطبيق مشوار",
        en: "MASHWAR interactive live map and pin picker screen",
      },
      badge: { ar: "الخريطة الحية", en: "Live Map Picker" },
      title: {
        ar: "تحديد دقيق لنقاط الانطلاق والوصول",
        en: "Precise Pickup & Drop-Off Mapping",
      },
      desc: {
        ar: "حدّد موقعك أو اختر نقاط التجمع والتسليم بدقة مباشرة على الخريطة مع وضوح كامل للمسار.",
        en: "Pin exact pickup, meeting, and drop-off points directly on the map with clear corridor visibility.",
      },
      points: {
        ar: [
          "اختيار سريع لنقاط الالتقاء والتسليم على الخريطة",
          "رؤية واضحة للمسار بين المدن ومواقع العمل",
          "تتبع مباشر لحركة الطلب أثناء التنفيذ",
        ],
        en: [
          "Fast, accurate pin selection for pickups and drop-offs",
          "Clear route visualization across cities and worksites",
          "Live order progress tracking while in transit",
        ],
      },
    },
  };

  /* --------------------------------------------------------------------------
   * Internal State & Helpers
   * ------------------------------------------------------------------------*/

  const state = {
    lang: "ar",
    howTab: "rides",
    mapService: "all",
    routeId: "riyadh-jeddah",
    screenId: "home",
    activeModalId: null,
    lastFocusedEl: null,
    drawerOpen: false,
  };

  function prefersReducedMotion() {
    return (
      typeof window.matchMedia === "function" &&
      window.matchMedia("(prefers-reduced-motion: reduce)").matches
    );
  }

  function getLang() {
    return document.documentElement.lang === "en" ? "en" : "ar";
  }

  function updateBodyScrollLock() {
    const shouldLock = state.drawerOpen || Boolean(state.activeModalId);
    document.body.style.overflow = shouldLock ? "hidden" : "";
    document.body.classList.toggle("is-scroll-locked", shouldLock);
  }

  /* --------------------------------------------------------------------------
   * Toast Notification Helper (Global)
   * ------------------------------------------------------------------------*/

  function showMashwarToast(message, type) {
    if (!message) return;
    let root = document.getElementById("toast-root");
    if (!root) {
      root = document.createElement("div");
      root.id = "toast-root";
      root.className = "toast-root";
      root.setAttribute("aria-live", "polite");
      root.setAttribute("aria-atomic", "true");
      document.body.appendChild(root);
    }

    const variant = type === "success" || type === "error" || type === "warning" ? type : "info";
    const toast = document.createElement("div");
    toast.className = `toast toast--${variant}`;
    toast.setAttribute("role", variant === "error" ? "alert" : "status");

    const textSpan = document.createElement("span");
    textSpan.className = "toast__message";
    textSpan.textContent = String(message);

    const closeBtn = document.createElement("button");
    closeBtn.type = "button";
    closeBtn.className = "toast__close";
    closeBtn.setAttribute("aria-label", getLang() === "en" ? "Dismiss notification" : "إغلاق التنبيه");
    closeBtn.textContent = "×";

    let dismissed = false;
    const dismiss = () => {
      if (dismissed) return;
      dismissed = true;
      toast.classList.remove("is-visible");
      setTimeout(() => {
        if (toast.parentNode) toast.parentNode.removeChild(toast);
      }, prefersReducedMotion() ? 0 : 220);
    };

    closeBtn.addEventListener("click", dismiss);
    toast.appendChild(textSpan);
    toast.appendChild(closeBtn);
    root.appendChild(toast);

    requestAnimationFrame(() => {
      toast.classList.add("is-visible");
    });

    setTimeout(dismiss, 4800);
  }

  window.showMashwarToast = showMashwarToast;

  /* --------------------------------------------------------------------------
   * 1. Header, Scroll Progress, Smooth Anchors & Sticky Mobile CTA
   * ------------------------------------------------------------------------*/

  function initHeaderAndScroll() {
    const header = document.getElementById("site-header");
    const progressBar = document.getElementById("scroll-progress-bar");
    const stickyCta = document.getElementById("sticky-mobile-cta");
    const hero = document.getElementById("hero") || document.querySelector(".hero");
    const earlyAccess = document.getElementById("early-access");

    const updateOnScroll = () => {
      const y = window.scrollY || document.documentElement.scrollTop || 0;

      if (header) {
        header.classList.toggle("is-scrolled", y > 24);
      }

      if (progressBar) {
        const scrollable = document.documentElement.scrollHeight - window.innerHeight;
        const pct = scrollable > 0 ? Math.min(100, Math.max(0, (y / scrollable) * 100)) : 0;
        progressBar.style.width = `${pct.toFixed(2)}%`;
      }

      if (stickyCta) {
        const pastHero = hero
          ? hero.getBoundingClientRect().bottom < 90
          : y > 440;
        let nearWaitlist = false;
        if (earlyAccess) {
          const rect = earlyAccess.getBoundingClientRect();
          nearWaitlist = rect.top < window.innerHeight * 0.9 && rect.bottom > 40;
        }
        const shouldShow = pastHero && !nearWaitlist && !state.drawerOpen && !state.activeModalId;
        stickyCta.classList.toggle("is-visible", shouldShow);
        stickyCta.setAttribute("aria-hidden", String(!shouldShow));
      }
    };

    window.addEventListener("scroll", updateOnScroll, { passive: true });
    window.addEventListener("resize", updateOnScroll, { passive: true });
    updateOnScroll();

    // Smooth anchor scrolling with sticky header offset
    document.addEventListener("click", (event) => {
      const link = event.target.closest('a[href^="#"]');
      if (!link) return;
      if (link.hasAttribute("data-open-modal")) return;

      const href = link.getAttribute("href");
      if (!href || href === "#") return;

      const targetId = href.slice(1);
      const target = document.getElementById(targetId);
      if (!target) return;

      event.preventDefault();
      closeMobileDrawer();

      const headerOffset = header ? header.offsetHeight + 12 : 76;
      const targetTop = target.getBoundingClientRect().top + window.scrollY - headerOffset;

      window.scrollTo({
        top: Math.max(0, targetTop),
        behavior: prefersReducedMotion() ? "auto" : "smooth",
      });

      if (history && typeof history.replaceState === "function") {
        history.replaceState(null, "", `#${targetId}`);
      }
    });
  }

  /* --------------------------------------------------------------------------
   * 2. Mobile Drawer
   * ------------------------------------------------------------------------*/

  let closeMobileDrawer = () => {};

  function initMobileDrawer() {
    const drawer = document.getElementById("mobile-drawer");
    const openBtn = document.getElementById("mobile-menu-open");
    const closeBtn = document.getElementById("mobile-menu-close");
    if (!drawer || !openBtn) return;

    const setDrawer = (open) => {
      state.drawerOpen = Boolean(open);
      drawer.classList.toggle("is-open", state.drawerOpen);
      drawer.setAttribute("aria-hidden", String(!state.drawerOpen));
      openBtn.setAttribute("aria-expanded", String(state.drawerOpen));
      updateBodyScrollLock();

      const stickyCta = document.getElementById("sticky-mobile-cta");
      if (stickyCta && state.drawerOpen) {
        stickyCta.classList.remove("is-visible");
      }

      if (state.drawerOpen) {
        if (closeBtn) closeBtn.focus();
      } else if (document.activeElement && drawer.contains(document.activeElement)) {
        openBtn.focus();
      }
    };

    closeMobileDrawer = () => {
      if (state.drawerOpen) setDrawer(false);
    };

    openBtn.addEventListener("click", () => setDrawer(true));
    if (closeBtn) closeBtn.addEventListener("click", () => setDrawer(false));

    drawer.addEventListener("click", (event) => {
      if (
        event.target === drawer ||
        event.target.hasAttribute("data-drawer-backdrop") ||
        event.target.hasAttribute("data-close-drawer")
      ) {
        setDrawer(false);
      }
    });

    drawer.querySelectorAll("a, [data-open-modal], [data-select-category]").forEach((el) => {
      el.addEventListener("click", () => setDrawer(false));
    });

    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape" && state.drawerOpen) {
        setDrawer(false);
      }
    });
  }

  /* --------------------------------------------------------------------------
   * 3. How It Works Interactive Switcher (7 Steps per Service)
   * ------------------------------------------------------------------------*/

  function renderHowItWorks(serviceKey) {
    const grid = document.getElementById("how-steps-grid");
    if (!grid) return;

    const key = HOW_STEPS[serviceKey] ? serviceKey : "rides";
    state.howTab = key;
    const lang = getLang();
    const steps = (HOW_STEPS[key] && HOW_STEPS[key][lang]) || HOW_STEPS.rides.ar;

    document.querySelectorAll("[data-how-tab]").forEach((btn) => {
      const isActive = btn.getAttribute("data-how-tab") === key;
      btn.classList.toggle("is-active", isActive);
      btn.setAttribute("aria-selected", String(isActive));
      btn.setAttribute("aria-pressed", String(isActive));
    });

    grid.innerHTML = "";
    const fragment = document.createDocumentFragment();
    const reduced = prefersReducedMotion();

    steps.forEach((step, idx) => {
      const numStr = String(idx + 1).padStart(2, "0");
      const card = document.createElement("li");
      card.className = reduced ? "step-card is-visible" : "step-card";
      card.style.setProperty("--step-delay", `${idx * 45}ms`);

      const numEl = document.createElement("span");
      numEl.className = "step-card__num";
      numEl.textContent = numStr;

      const titleEl = document.createElement("h3");
      titleEl.className = "step-card__title";
      titleEl.textContent = step.title;

      const descEl = document.createElement("p");
      descEl.className = "step-card__desc";
      descEl.textContent = step.desc;

      card.appendChild(numEl);
      card.appendChild(titleEl);
      card.appendChild(descEl);
      fragment.appendChild(card);
    });

    grid.appendChild(fragment);

    if (!reduced) {
      requestAnimationFrame(() => {
        grid.querySelectorAll(".step-card").forEach((c) => c.classList.add("is-visible"));
      });
    }
  }

  function initHowItWorks() {
    const tabs = document.querySelectorAll("[data-how-tab]");
    const grid = document.getElementById("how-steps-grid");
    if (!grid || !tabs.length) return;

    tabs.forEach((btn) => {
      btn.addEventListener("click", () => {
        const key = btn.getAttribute("data-how-tab");
        if (key && HOW_STEPS[key]) {
          renderHowItWorks(key);
        }
      });
    });

    renderHowItWorks(state.howTab);
  }

  /* --------------------------------------------------------------------------
   * 4. Interactive Saudi Arabia Map (6 Verified Corridors)
   * ------------------------------------------------------------------------*/

  function routeSupportsService(route, service) {
    if (!route) return false;
    if (!service || service === "all") return true;
    return Array.isArray(route.services) && route.services.includes(service);
  }

  function animateSvgRoutePath(pathEl) {
    if (!pathEl || prefersReducedMotion()) return;
    try {
      if (typeof pathEl.getTotalLength === "function") {
        const len = pathEl.getTotalLength();
        if (Number.isFinite(len) && len > 0) {
          pathEl.style.transition = "none";
          pathEl.style.strokeDasharray = `${len}`;
          pathEl.style.strokeDashoffset = `${len}`;
          // Force layout flush for clean stroke-draw restart
          pathEl.getBoundingClientRect();
          pathEl.style.transition = "stroke-dashoffset 650ms cubic-bezier(0.22, 1, 0.36, 1)";
          pathEl.style.strokeDashoffset = "0";
          setTimeout(() => {
            pathEl.style.strokeDasharray = "";
            pathEl.style.strokeDashoffset = "";
            pathEl.style.transition = "";
          }, 700);
        }
      }
    } catch (_) {
      // Safe fallback if SVG is hidden or detached
    }
  }

  function renderSaudiMap(animatePath) {
    const svg = document.getElementById("ksa-map-svg");
    const route = SAUDI_ROUTES[state.routeId] || SAUDI_ROUTES["riyadh-dammam"];
    if (!route) return;
    const lang = getLang();

    // Update service filter buttons
    document.querySelectorAll("[data-map-service]").forEach((btn) => {
      const isActive = btn.getAttribute("data-map-service") === state.mapService;
      btn.classList.toggle("is-active", isActive);
      btn.setAttribute("aria-pressed", String(isActive));
    });

    // Update route selector buttons
    document.querySelectorAll("[data-route-id]").forEach((btn) => {
      const id = btn.getAttribute("data-route-id");
      const r = SAUDI_ROUTES[id];
      const supported = routeSupportsService(r, state.mapService);
      const isActive = id === route.id;
      btn.classList.toggle("is-active", isActive);
      btn.classList.toggle("is-dimmed", !supported);
      btn.setAttribute("aria-pressed", String(isActive));
    });

    // Update SVG routes and city nodes
    if (svg) {
      svg.querySelectorAll("[data-svg-route]").forEach((pathEl) => {
        const id = pathEl.getAttribute("data-svg-route");
        const r = SAUDI_ROUTES[id];
        const supported = routeSupportsService(r, state.mapService);
        const isActive = id === route.id;
        pathEl.classList.toggle("is-active", isActive);
        pathEl.classList.toggle("is-supported", supported);
        pathEl.classList.toggle("is-dimmed", !supported);
        if (isActive && animatePath) {
          animateSvgRoutePath(pathEl);
        }
      });

      svg.querySelectorAll("[data-svg-city]").forEach((cityEl) => {
        const cityKey = cityEl.getAttribute("data-svg-city");
        const isActiveCity = route.cities.includes(cityKey);
        cityEl.classList.toggle("is-active", isActiveCity);
      });
    }

    // Update route details card
    const titleEl = document.getElementById("map-route-title");
    const distEl = document.getElementById("map-route-distance");
    const hwyEl = document.getElementById("map-route-highway");
    const servicesEl = document.getElementById("map-route-services");
    const noteEl = document.getElementById("map-route-note");

    if (titleEl) titleEl.textContent = route.title[lang];
    if (distEl) distEl.textContent = route.distance[lang];
    if (hwyEl) hwyEl.textContent = route.highway[lang];
    if (noteEl) noteEl.textContent = route.note[lang];

    if (servicesEl) {
      servicesEl.innerHTML = "";
      route.services.forEach((srvKey) => {
        const label = SERVICE_LABELS[srvKey] && SERVICE_LABELS[srvKey][lang];
        if (!label) return;
        const badge = document.createElement("span");
        badge.className = `tag-pill map-service-pill--${srvKey}`;
        badge.textContent = label;
        servicesEl.appendChild(badge);
      });
    }
  }

  function initSaudiMap() {
    const svg = document.getElementById("ksa-map-svg");
    const routeBtns = document.querySelectorAll("[data-route-id]");
    const serviceBtns = document.querySelectorAll("[data-map-service]");
    if (!svg && !routeBtns.length) return;

    routeBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        const id = btn.getAttribute("data-route-id");
        if (!SAUDI_ROUTES[id]) return;
        state.routeId = id;
        // If current service filter excludes this route, reset filter to "all"
        if (!routeSupportsService(SAUDI_ROUTES[id], state.mapService)) {
          state.mapService = "all";
        }
        renderSaudiMap(true);
      });
    });

    serviceBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        const srv = btn.getAttribute("data-map-service") || "all";
        state.mapService = srv;
        // If active route doesn't support this service, switch to first matching route
        if (!routeSupportsService(SAUDI_ROUTES[state.routeId], srv)) {
          const matching = Object.values(SAUDI_ROUTES).find((r) => routeSupportsService(r, srv));
          if (matching) state.routeId = matching.id;
        }
        renderSaudiMap(true);
      });
    });

    if (svg) {
      svg.querySelectorAll("[data-svg-route]").forEach((pathEl) => {
        pathEl.style.cursor = "pointer";
        pathEl.addEventListener("click", () => {
          const id = pathEl.getAttribute("data-svg-route");
          if (id && SAUDI_ROUTES[id]) {
            state.routeId = id;
            renderSaudiMap(true);
          }
        });
      });

      const selectCityRoute = (cityKey) => {
        if (!cityKey) return;
        const connected = Object.values(SAUDI_ROUTES).filter((r) => r.cities.includes(cityKey));
        if (!connected.length) return;
        const matchingService = connected.filter((r) => routeSupportsService(r, state.mapService));
        const pool = matchingService.length ? matchingService : connected;
        const currentIdx = pool.findIndex((r) => r.id === state.routeId);
        const nextRoute = pool[(currentIdx + 1) % pool.length];
        state.routeId = nextRoute.id;
        renderSaudiMap(true);
      };

      svg.querySelectorAll("[data-svg-city]").forEach((cityEl) => {
        cityEl.style.cursor = "pointer";
        cityEl.addEventListener("click", () => {
          selectCityRoute(cityEl.getAttribute("data-svg-city"));
        });
        cityEl.addEventListener("keydown", (event) => {
          if (event.key === "Enter" || event.key === " ") {
            event.preventDefault();
            selectCityRoute(cityEl.getAttribute("data-svg-city"));
          }
        });
      });
    }

    renderSaudiMap(false);
  }

  /* --------------------------------------------------------------------------
   * 5. Authentic Product Showcase (5 Real App Screens)
   * ------------------------------------------------------------------------*/

  let showcaseSwapTimer = null;

  function renderProductShowcase(screenId, animateSwap) {
    const key = PRODUCT_SCREENS[screenId] ? screenId : "home";
    state.screenId = key;
    const screen = PRODUCT_SCREENS[key];
    const lang = getLang();

    document.querySelectorAll("[data-screen-id]").forEach((btn) => {
      const isActive = btn.getAttribute("data-screen-id") === key;
      btn.classList.toggle("is-active", isActive);
      btn.setAttribute("aria-selected", String(isActive));
      btn.setAttribute("aria-pressed", String(isActive));
    });

    const imgEl = document.getElementById("showcase-screen-img");
    const badgeEl = document.getElementById("showcase-screen-badge");
    const titleEl = document.getElementById("showcase-screen-title");
    const descEl = document.getElementById("showcase-screen-desc");
    const pointsEl = document.getElementById("showcase-screen-points");

    if (badgeEl) badgeEl.textContent = screen.badge[lang];
    if (titleEl) titleEl.textContent = screen.title[lang];
    if (descEl) descEl.textContent = screen.desc[lang];

    if (pointsEl) {
      pointsEl.innerHTML = "";
      (screen.points[lang] || []).forEach((pt) => {
        const li = document.createElement("li");
        li.textContent = pt;
        pointsEl.appendChild(li);
      });
    }

    if (imgEl) {
      imgEl.alt = screen.alt[lang];
      const currentSrc = imgEl.getAttribute("src");
      if (currentSrc !== screen.img) {
        if (animateSwap && !prefersReducedMotion()) {
          if (showcaseSwapTimer) clearTimeout(showcaseSwapTimer);
          imgEl.classList.add("is-swapping");
          imgEl.style.opacity = "0.2";
          showcaseSwapTimer = setTimeout(() => {
            imgEl.setAttribute("src", screen.img);
            imgEl.style.opacity = "1";
            imgEl.classList.remove("is-swapping");
            showcaseSwapTimer = null;
          }, 130);
        } else {
          imgEl.setAttribute("src", screen.img);
          imgEl.style.opacity = "1";
        }
      }
    }
  }

  function initProductShowcase() {
    const btns = document.querySelectorAll("[data-screen-id]");
    if (!btns.length) return;

    btns.forEach((btn) => {
      btn.addEventListener("click", () => {
        const id = btn.getAttribute("data-screen-id");
        if (id && PRODUCT_SCREENS[id]) {
          renderProductShowcase(id, true);
        }
      });
    });

    renderProductShowcase(state.screenId, false);
  }

  /* --------------------------------------------------------------------------
   * 6. Audience Card -> Waitlist Pre-fill
   * ------------------------------------------------------------------------*/

  function initAudiencePreFill() {
    const cards = document.querySelectorAll("[data-select-category]");
    if (!cards.length) return;

    let highlightTimer = null;

    cards.forEach((el) => {
      el.addEventListener("click", (event) => {
        const category = el.getAttribute("data-select-category");
        if (!category) return;

        const targetSection = document.getElementById("early-access");
        const selectEl = document.getElementById("ea-category");
        const formEl = document.getElementById("early-access-form");
        const nameInput = document.getElementById("ea-name");

        if (selectEl) {
          const hasOption = Array.from(selectEl.options).some((opt) => opt.value === category);
          if (hasOption) {
            selectEl.value = category;
            selectEl.dispatchEvent(new Event("change", { bubbles: true }));
          }
        }

        if (targetSection) {
          event.preventDefault();
          const header = document.getElementById("site-header");
          const offset = header ? header.offsetHeight + 12 : 76;
          const top = targetSection.getBoundingClientRect().top + window.scrollY - offset;
          window.scrollTo({
            top: Math.max(0, top),
            behavior: prefersReducedMotion() ? "auto" : "smooth",
          });
        }

        if (formEl) {
          if (highlightTimer) clearTimeout(highlightTimer);
          formEl.classList.add("is-highlighted");
          highlightTimer = setTimeout(() => {
            formEl.classList.remove("is-highlighted");
            highlightTimer = null;
          }, 1600);
        }

        if (nameInput) {
          setTimeout(() => {
            try {
              nameInput.focus({ preventScroll: true });
            } catch (_) {
              nameInput.focus();
            }
          }, prefersReducedMotion() ? 20 : 420);
        }
      });
    });
  }

  /* --------------------------------------------------------------------------
   * 7. Accessible FAQ Accordion
   * ------------------------------------------------------------------------*/

  function initFaqAccordion() {
    const items = document.querySelectorAll(".faq-item");
    if (!items.length) return;

    items.forEach((item) => {
      const trigger = item.querySelector(".faq-trigger");
      const panel = item.querySelector(".faq-panel");
      if (!trigger || !panel) return;

      const setOpen = (open) => {
        item.classList.toggle("is-open", open);
        trigger.setAttribute("aria-expanded", String(open));
        if (panel.hasAttribute("hidden") && open) {
          panel.removeAttribute("hidden");
        }
      };

      // Sync initial state cleanly
      setOpen(item.classList.contains("is-open") || trigger.getAttribute("aria-expanded") === "true");

      trigger.addEventListener("click", () => {
        const willOpen = trigger.getAttribute("aria-expanded") !== "true";
        setOpen(willOpen);
      });
    });
  }

  /* --------------------------------------------------------------------------
   * 8. Modals (#partnership-modal, #privacy-modal, #terms-modal)
   * ------------------------------------------------------------------------*/

  function openModal(modalId, triggerEl) {
    const modal = document.getElementById(modalId);
    if (!modal) return;

    if (state.activeModalId && state.activeModalId !== modalId) {
      closeModal(state.activeModalId);
    }

    closeMobileDrawer();
    state.lastFocusedEl = triggerEl || document.activeElement;
    state.activeModalId = modalId;

    modal.classList.add("is-open");
    modal.setAttribute("aria-hidden", "false");
    updateBodyScrollLock();

    const stickyCta = document.getElementById("sticky-mobile-cta");
    if (stickyCta) stickyCta.classList.remove("is-visible");

    const focusTarget =
      modal.querySelector("input:not([type='hidden']):not([tabindex='-1']), select, textarea, button[data-close-modal]") ||
      modal;
    setTimeout(() => {
      if (focusTarget && typeof focusTarget.focus === "function") {
        focusTarget.focus();
      }
    }, 30);
  }

  function closeModal(modalId) {
    const id = modalId || state.activeModalId;
    if (!id) return;
    const modal = document.getElementById(id);
    if (modal) {
      modal.classList.remove("is-open");
      modal.setAttribute("aria-hidden", "true");
    }
    if (state.activeModalId === id) {
      state.activeModalId = null;
    }
    updateBodyScrollLock();

    if (state.lastFocusedEl && typeof state.lastFocusedEl.focus === "function") {
      try {
        state.lastFocusedEl.focus();
      } catch (_) {
        // Ignore if element is no longer focusable
      }
      state.lastFocusedEl = null;
    }
  }

  function initModals() {
    document.addEventListener("click", (event) => {
      const openTrigger = event.target.closest("[data-open-modal]");
      if (openTrigger) {
        event.preventDefault();
        const modalId = openTrigger.getAttribute("data-open-modal");
        if (modalId) openModal(modalId, openTrigger);
        return;
      }

      const closeTrigger = event.target.closest("[data-close-modal]");
      if (closeTrigger) {
        event.preventDefault();
        const modal = closeTrigger.closest(".modal, [role='dialog']");
        closeModal(modal ? modal.id : state.activeModalId);
        return;
      }

      if (state.activeModalId) {
        const activeModal = document.getElementById(state.activeModalId);
        if (
          activeModal &&
          (event.target === activeModal || event.target.hasAttribute("data-modal-backdrop"))
        ) {
          closeModal(state.activeModalId);
        }
      }
    });

    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape" && state.activeModalId) {
        closeModal(state.activeModalId);
      }
    });

    window.openMashwarModal = openModal;
    window.closeMashwarModal = closeModal;
  }

  /* --------------------------------------------------------------------------
   * 9. Scroll Reveal (IntersectionObserver + Reduced Motion)
   * ------------------------------------------------------------------------*/

  function initScrollReveal() {
    const els = Array.from(document.querySelectorAll(".reveal"));
    if (!els.length) return;

    document.querySelectorAll(".reveal-stagger").forEach((container) => {
      Array.from(container.children).forEach((child, idx) => {
        child.style.setProperty("--reveal-delay", `${Math.min(idx * 70, 320)}ms`);
      });
    });

    if (prefersReducedMotion() || !("IntersectionObserver" in window)) {
      els.forEach((el) => el.classList.add("is-visible"));
      return;
    }

    const revealInView = () => {
      const vh = window.innerHeight || document.documentElement.clientHeight;
      els.forEach((el) => {
        if (el.classList.contains("is-visible")) return;
        if (el.getBoundingClientRect().top <= vh * 0.96) {
          el.classList.add("is-visible");
        }
      });
    };

    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-visible");
            io.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.05, rootMargin: "0px 0px -20px 0px" }
    );

    els.forEach((el) => io.observe(el));
    window.addEventListener("scroll", revealInView, { passive: true });
    revealInView();
  }

  /* --------------------------------------------------------------------------
   * 10. Language Toggle & Dynamic Re-Render Sync
   * ------------------------------------------------------------------------*/

  function initLanguageController() {
    const toggleLanguage = () => {
      const next = getLang() === "ar" ? "en" : "ar";
      try {
        localStorage.setItem("mashwar_lang", next);
      } catch (_) {
        // Ignore storage errors in restricted browsing modes
      }
      if (typeof window.applyMashwarLanguage === "function") {
        window.applyMashwarLanguage(next);
      }
    };

    const mainToggle = document.getElementById("lang-toggle-btn");
    if (mainToggle) {
      mainToggle.addEventListener("click", toggleLanguage);
    }

    document.querySelectorAll("[data-lang-toggle]").forEach((btn) => {
      if (btn === mainToggle) return;
      btn.addEventListener("click", toggleLanguage);
    });

    window.addEventListener("mashwar:langchange", (event) => {
      const nextLang = (event && event.detail && event.detail.lang) || getLang();
      state.lang = nextLang;
      renderHowItWorks(state.howTab);
      renderSaudiMap(false);
      renderProductShowcase(state.screenId, false);
    });

    // Apply initial language (persisted or Arabic default)
    let initialLang = "ar";
    try {
      const saved = localStorage.getItem("mashwar_lang");
      if (saved === "en" || saved === "ar") initialLang = saved;
    } catch (_) {
      initialLang = "ar";
    }

    if (typeof window.applyMashwarLanguage === "function") {
      window.applyMashwarLanguage(initialLang);
    } else {
      state.lang = getLang();
    }
  }

  /* --------------------------------------------------------------------------
   * Bootstrap
   * ------------------------------------------------------------------------*/

  function init() {
    initHeaderAndScroll();
    initMobileDrawer();
    initHowItWorks();
    initSaudiMap();
    initProductShowcase();
    initAudiencePreFill();
    initFaqAccordion();
    initModals();
    initScrollReveal();
    initLanguageController();
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
