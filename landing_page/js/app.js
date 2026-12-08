/* MASHWAR (مشوار السعودية — KSA) Public-First Interactions, Live Map & SAR Savings Calculator */
(function () {
  const CORRIDORS = {
    riyadh_dammam: {
      origin_ar: "الرياض (كافد / العليا)",
      origin_en: "Riyadh (KAFD / Al Olaya)",
      dest_ar: "الدمام والخبر (المنطقة الشرقية)",
      dest_en: "Dammam & Al Khobar (Eastern Province)",
      fromLat: 24.7136,
      fromLng: 46.6753,
      toLat: 26.4207,
      toLng: 50.0888,
      distKm: 395,
      etaMin: 225,
      hwy_ar: "طريق الرياض – الدمام السريع (40)",
      hwy_en: "Riyadh–Dammam Highway (Route 40)",
      defaultMode: "trip",
      soloSar: 320,
      mashwarSar: 95,
      driverEarnSar: 340,
      co2KgPerTrip: 36.5
    },
    jeddah_makkah: {
      origin_ar: "جدة (المطار / وسط المدينة)",
      origin_en: "Jeddah (Airport / Downtown)",
      dest_ar: "مكة المكرمة (المنطقة المركزية)",
      dest_en: "Makkah (Central District)",
      fromLat: 21.4858,
      fromLng: 39.1925,
      toLat: 21.3891,
      toLng: 39.8579,
      distKm: 79,
      etaMin: 58,
      hwy_ar: "طريق الحرمين – مكة السريع",
      hwy_en: "Al-Haramain – Makkah Expressway",
      defaultMode: "trip",
      soloSar: 180,
      mashwarSar: 45,
      driverEarnSar: 165,
      co2KgPerTrip: 8.4
    },
    riyadh_jeddah: {
      origin_ar: "الرياض (طريق مكة / الشمال)",
      origin_en: "Riyadh (Makkah Rd / North)",
      dest_ar: "جدة (الكورنيش / الميناء)",
      dest_en: "Jeddah (Corniche / Port)",
      fromLat: 24.7136,
      fromLng: 46.6753,
      toLat: 21.4858,
      toLng: 39.1925,
      distKm: 950,
      etaMin: 520,
      hwy_ar: "طريق الرياض – الطائف – جدة السريع",
      hwy_en: "Riyadh–Taif–Jeddah Highway",
      defaultMode: "parcel",
      soloSar: 480,
      mashwarSar: 145,
      driverEarnSar: 460,
      co2KgPerTrip: 68.0
    },
    dammam_jubail: {
      origin_ar: "الدمام والخبر (طريق الجبيل)",
      origin_en: "Dammam & Khobar (Jubail Rd)",
      dest_ar: "الجبيل الصناعية (الهيئة الملكية)",
      dest_en: "Jubail Industrial City (RCJY)",
      fromLat: 26.4207,
      fromLng: 50.0888,
      toLat: 27.0046,
      toLng: 49.6583,
      distKm: 102,
      etaMin: 65,
      hwy_ar: "طريق الظهران – الجبيل السريع",
      hwy_en: "Dhahran–Jubail Expressway",
      defaultMode: "trip",
      soloSar: 195,
      mashwarSar: 55,
      driverEarnSar: 190,
      co2KgPerTrip: 10.8
    },
    riyadh_ind_kafd: {
      origin_ar: "الصناعية الثانية (الرياض)",
      origin_en: "2nd Industrial City (Riyadh)",
      dest_ar: "كافد وبوابة الدرعية (مشاريع رؤية 2030)",
      dest_en: "KAFD & Diriyah Gate (Vision 2030 Sites)",
      fromLat: 24.5446,
      fromLng: 46.8732,
      toLat: 24.7648,
      toLng: 46.6406,
      distKm: 42,
      etaMin: 36,
      hwy_ar: "الطريق الدائري الشرقي / الشمالي",
      hwy_en: "Riyadh Eastern / Northern Ring Rd",
      defaultMode: "supply",
      soloSar: 175,
      mashwarSar: 60,
      driverEarnSar: 185,
      co2KgPerTrip: 4.9
    }
  };

  /* 5 Consumer App Walkthrough Screens ONLY (all 780x1688 portrait 390:844) */
  const SCREENS = [
    "./assets/mobile/app_home_hero.png",
    "./assets/mobile/app_live_map_picker.png",
    "./assets/mobile/app_ride_details.png",
    "./assets/mobile/app_parcel_otp.png",
    "./assets/mobile/app_worksite_supply.png"
  ];

  const state = {
    lang: "ar",
    corridor: "riyadh_dammam",
    mapStyle: "standard", // standard | light | satellite | night
    mapMode: "trip",      // trip | parcel | supply
    calcRole: "rider",    // rider | driver
    tripsPerMonth: 16,
    screenIdx: 0
  };

  function fmtSar(val) {
    const rounded = Math.round(val).toLocaleString("en-US");
    return state.lang === "ar" ? `${rounded} ر.س` : `${rounded} SAR`;
  }

  function buildCorridorMapUrl(c) {
    const lang = state.lang;
    const params = new URLSearchParams({
      fromLat: String(c.fromLat),
      fromLng: String(c.fromLng),
      fromName: c[`origin_${lang}`],
      toLat: String(c.toLat),
      toLng: String(c.toLng),
      toName: c[`dest_${lang}`],
      mode: state.mapMode || c.defaultMode || "trip",
      style: state.mapStyle || "standard",
      traffic: "1",
      lang: lang,
      nearby: "1",
      gps: "0",
      dist: String(c.distKm),
      eta: String(c.etaMin),
      hwy: c[`hwy_${lang}`]
    });
    return `./maps/mashwar_live_map.html?${params.toString()}`;
  }

  function renderCalculator() {
    const c = CORRIDORS[state.corridor];
    if (!c) return;
    const isAr = state.lang === "ar";
    const trips = state.tripsPerMonth;
    const dict = window.MASHWAR_I18N[state.lang] || {};

    const tripsValEl = document.getElementById("calc-trips-val");
    if (tripsValEl) tripsValEl.textContent = String(trips);

    document.querySelectorAll("[data-calc-preset]").forEach((btn) => {
      btn.classList.toggle("is-active", Number(btn.getAttribute("data-calc-preset")) === trips);
    });

    const monthlyLbl = document.getElementById("calc-monthly-lbl");
    const monthlyVal = document.getElementById("calc-monthly-val");
    const monthlySub = document.getElementById("calc-monthly-sub");
    const annualLbl = document.getElementById("calc-annual-lbl");
    const annualVal = document.getElementById("calc-annual-val");
    const co2Val = document.getElementById("calc-co2-val");
    const benchVal = document.getElementById("calc-benchmark-val");
    const benchSub = document.getElementById("calc-benchmark-sub");

    const annualCo2 = Math.round(c.co2KgPerTrip * trips * 12).toLocaleString("en-US");
    if (co2Val) co2Val.textContent = isAr ? `${annualCo2} كجم` : `${annualCo2} kg`;

    if (state.calcRole === "rider") {
      const perTripSave = Math.max(0, c.soloSar - c.mashwarSar);
      const monthlySave = perTripSave * trips;
      const annualSave = monthlySave * 12;

      if (monthlyLbl) monthlyLbl.textContent = dict.calc_kpi_monthly_rider || "";
      if (monthlyVal) monthlyVal.textContent = fmtSar(monthlySave);
      if (monthlySub) {
        monthlySub.textContent = isAr
          ? `${fmtSar(c.mashwarSar)} عبر مشوار بدلاً من ${fmtSar(c.soloSar)} للتنقّل أو التوصيل الفردي`
          : `${fmtSar(c.mashwarSar)} via MASHWAR vs. ${fmtSar(c.soloSar)} solo ride or rush run`;
      }
      if (annualLbl) annualLbl.textContent = dict.calc_kpi_annual_rider || "";
      if (annualVal) annualVal.textContent = fmtSar(annualSave);
      if (benchVal) {
        benchVal.textContent = isAr
          ? `${fmtSar(c.mashwarSar)} / طلب`
          : `${fmtSar(c.mashwarSar)} / trip`;
      }
      if (benchSub) {
        benchSub.textContent = isAr
          ? `توفير ${fmtSar(perTripSave)} في كل رحلة`
          : `Saves ${fmtSar(perTripSave)} per trip`;
      }
    } else {
      const monthlyEarn = c.driverEarnSar * trips;
      const annualEarn = monthlyEarn * 12;

      if (monthlyLbl) monthlyLbl.textContent = dict.calc_kpi_monthly_driver || "";
      if (monthlyVal) monthlyVal.textContent = fmtSar(monthlyEarn);
      if (monthlySub) {
        monthlySub.textContent = isAr
          ? `متوسط ${fmtSar(c.driverEarnSar)} لكل مسار (مقاعد شاغرة + طرد أو توريد على الطريق)`
          : `Avg. ${fmtSar(c.driverEarnSar)} per corridor run (spare seats + route parcel or supply)`;
      }
      if (annualLbl) annualLbl.textContent = dict.calc_kpi_annual_driver || "";
      if (annualVal) annualVal.textContent = fmtSar(annualEarn);
      if (benchVal) {
        benchVal.textContent = isAr
          ? `${fmtSar(c.driverEarnSar)} / مسار`
          : `${fmtSar(c.driverEarnSar)} / run`;
      }
      if (benchSub) {
        benchSub.textContent = isAr
          ? `تسوية مباشرة على ${c.hwy_ar}`
          : `Direct settlement along ${c.hwy_en}`;
      }
    }
  }

  function renderCorridor(updateIframe) {
    const c = CORRIDORS[state.corridor];
    if (!c) return;
    const isAr = state.lang === "ar";

    const originEl = document.getElementById("cor-origin-name");
    const destEl = document.getElementById("cor-dest-name");
    const distEl = document.getElementById("cor-dist-badge");

    if (originEl) originEl.textContent = c[`origin_${state.lang}`];
    if (destEl) destEl.textContent = c[`dest_${state.lang}`];
    if (distEl) {
      distEl.textContent = isAr
        ? `${c.distKm} كم · ~${c.etaMin} دقيقة`
        : `${c.distKm} km · ~${c.etaMin} mins`;
    }

    document.querySelectorAll("[data-corridor]").forEach((btn) => {
      btn.classList.toggle("is-active", btn.getAttribute("data-corridor") === state.corridor);
    });
    document.querySelectorAll("[data-map-style]").forEach((btn) => {
      btn.classList.toggle("is-active", btn.getAttribute("data-map-style") === state.mapStyle);
    });
    document.querySelectorAll("[data-cor-mode]").forEach((btn) => {
      btn.classList.toggle("is-active", btn.getAttribute("data-cor-mode") === state.mapMode);
    });

    if (updateIframe !== false) {
      const iframe = document.getElementById("corridor-live-map");
      if (iframe) {
        const nextUrl = buildCorridorMapUrl(c);
        if (iframe.getAttribute("src") !== nextUrl) {
          iframe.src = nextUrl;
        }
      }
    }

    renderCalculator();
  }

  function applyLanguage(lang) {
    state.lang = lang;
    const dict = window.MASHWAR_I18N && window.MASHWAR_I18N[lang];
    if (!dict) return;

    document.documentElement.lang = lang;
    document.documentElement.dir = lang === "ar" ? "rtl" : "ltr";
    document.title = dict.page_title;

    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.getAttribute("data-i18n");
      if (dict[key] !== undefined) el.textContent = dict[key];
    });

    document.querySelectorAll("[data-i18n-placeholder]").forEach((el) => {
      const key = el.getAttribute("data-i18n-placeholder");
      if (dict[key] !== undefined) el.setAttribute("placeholder", dict[key]);
    });

    document.querySelectorAll("[data-i18n-aria]").forEach((el) => {
      const key = el.getAttribute("data-i18n-aria");
      if (dict[key] !== undefined) el.setAttribute("aria-label", dict[key]);
    });

    document.querySelectorAll("[data-i18n-alt]").forEach((el) => {
      const key = el.getAttribute("data-i18n-alt");
      if (dict[key] !== undefined) el.setAttribute("alt", dict[key]);
    });

    document.querySelectorAll("[data-cor-ar]").forEach((btn) => {
      btn.textContent = btn.getAttribute(lang === "ar" ? "data-cor-ar" : "data-cor-en");
    });

    renderCorridor(true);
    if (window.MASHWAR_CHARTS) window.MASHWAR_CHARTS.setLang(lang);
  }

  function initHeaderScroll() {
    const header = document.getElementById("site-header");
    const progressBar = document.getElementById("scroll-progress-bar");
    const onScroll = () => {
      const y = window.scrollY || document.documentElement.scrollTop;
      if (header) header.classList.toggle("is-scrolled", y > 24);
      if (progressBar) {
        const docH = document.documentElement.scrollHeight - window.innerHeight;
        progressBar.style.width = `${docH > 0 ? Math.min(100, (y / docH) * 100) : 0}%`;
      }
    };
    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll();
  }

  function initMobileDrawer() {
    const drawer = document.getElementById("mobile-drawer");
    const openBtn = document.getElementById("mobile-menu-open");
    const closeBtn = document.getElementById("mobile-menu-close");
    if (!drawer || !openBtn || !closeBtn) return;

    const toggle = (open) => {
      drawer.classList.toggle("is-open", open);
      drawer.setAttribute("aria-hidden", String(!open));
      document.body.style.overflow = open ? "hidden" : "";
    };

    openBtn.addEventListener("click", () => toggle(true));
    closeBtn.addEventListener("click", () => toggle(false));
    drawer.querySelectorAll("a").forEach((a) => a.addEventListener("click", () => toggle(false)));
    document.addEventListener("keydown", (e) => {
      if (e.key === "Escape") toggle(false);
    });
  }

  function initRevealObserver() {
    const els = Array.from(document.querySelectorAll(".reveal"));
    document.querySelectorAll(".reveal-stagger").forEach((container) => {
      Array.from(container.children).forEach((child, idx) => {
        child.style.setProperty("--reveal-delay", `${Math.min(idx * 85, 340)}ms`);
      });
    });

    const reducedMotion =
      typeof window.matchMedia === "function" &&
      window.matchMedia("(prefers-reduced-motion: reduce)").matches;

    if (reducedMotion || !("IntersectionObserver" in window)) {
      els.forEach((e) => e.classList.add("is-visible"));
      return;
    }
    const revealPassed = () => {
      const vh = window.innerHeight || document.documentElement.clientHeight;
      els.forEach((el) => {
        if (el.classList.contains("is-visible")) return;
        if (el.getBoundingClientRect().top <= vh * 0.96) el.classList.add("is-visible");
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
      { threshold: 0.04, rootMargin: "0px 0px -24px 0px" }
    );
    els.forEach((el) => io.observe(el));
    window.addEventListener("scroll", revealPassed, { passive: true });
    revealPassed();
  }

  function initKpiCountUp() {
    const counters = Array.from(document.querySelectorAll("[data-count-to]"));
    if (!counters.length) return;

    const reducedMotion =
      typeof window.matchMedia === "function" &&
      window.matchMedia("(prefers-reduced-motion: reduce)").matches;

    const setFinalValue = (el) => {
      const target = Number(el.getAttribute("data-count-to")) || 0;
      const prefix = el.getAttribute("data-count-prefix") || "";
      const suffix = el.getAttribute("data-count-suffix") || "";
      el.textContent = `${prefix}${target.toLocaleString("en-US")}${suffix}`;
      el.dataset.counted = "1";
    };

    if (reducedMotion || !("IntersectionObserver" in window)) {
      counters.forEach(setFinalValue);
      return;
    }

    const animateCounter = (el) => {
      if (el.dataset.counted === "1") return;
      el.dataset.counted = "1";
      const target = Number(el.getAttribute("data-count-to")) || 0;
      const prefix = el.getAttribute("data-count-prefix") || "";
      const suffix = el.getAttribute("data-count-suffix") || "";
      const duration = 1050;
      const start = performance.now();

      const step = (now) => {
        const progress = Math.min(1, (now - start) / duration);
        const eased = 1 - Math.pow(1 - progress, 3);
        const current = Math.round(target * eased);
        el.textContent = `${prefix}${current.toLocaleString("en-US")}${suffix}`;
        if (progress < 1) {
          requestAnimationFrame(step);
        } else {
          el.textContent = `${prefix}${target.toLocaleString("en-US")}${suffix}`;
        }
      };

      el.textContent = `${prefix}0${suffix}`;
      requestAnimationFrame(step);
    };

    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            animateCounter(entry.target);
            io.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.25 }
    );

    counters.forEach((el) => io.observe(el));
  }

  function initCorridorAndCalculator() {
    document.querySelectorAll("[data-corridor]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const key = btn.getAttribute("data-corridor");
        if (!CORRIDORS[key]) return;
        state.corridor = key;
        state.mapMode = CORRIDORS[key].defaultMode || "trip";
        renderCorridor(true);
      });
    });

    document.querySelectorAll("[data-map-style]").forEach((btn) => {
      btn.addEventListener("click", () => {
        state.mapStyle = btn.getAttribute("data-map-style") || "standard";
        renderCorridor(true);
      });
    });

    document.querySelectorAll("[data-cor-mode]").forEach((btn) => {
      btn.addEventListener("click", () => {
        state.mapMode = btn.getAttribute("data-cor-mode") || "trip";
        renderCorridor(true);
      });
    });

    document.querySelectorAll("[data-calc-role]").forEach((btn) => {
      btn.addEventListener("click", () => {
        state.calcRole = btn.getAttribute("data-calc-role") || "rider";
        document.querySelectorAll("[data-calc-role]").forEach((b) =>
          b.classList.toggle("is-active", b === btn)
        );
        renderCalculator();
      });
    });

    const slider = document.getElementById("calc-trips-slider");
    if (slider) {
      const initialVal = Number(slider.value);
      if (Number.isFinite(initialVal) && initialVal > 0) {
        state.tripsPerMonth = Math.max(1, Math.min(22, initialVal));
      }
      slider.addEventListener("input", () => {
        state.tripsPerMonth = Math.max(1, Math.min(22, Number(slider.value) || 1));
        renderCalculator();
      });
    }

    document.querySelectorAll("[data-calc-preset]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const val = Number(btn.getAttribute("data-calc-preset")) || 12;
        state.tripsPerMonth = val;
        if (slider) slider.value = String(val);
        renderCalculator();
      });
    });
  }

  function initConsumerShowcase() {
    const stageImg = document.getElementById("mobile-screen-img");
    const prevBtn = document.getElementById("showcase-prev");
    const nextBtn = document.getElementById("showcase-next");
    let transitionTimer = null;

    const setScreen = (idx) => {
      const normalized = ((idx % SCREENS.length) + SCREENS.length) % SCREENS.length;
      state.screenIdx = normalized;

      document.querySelectorAll("[data-screen-idx]").forEach((b) =>
        b.classList.toggle("is-active", Number(b.getAttribute("data-screen-idx")) === normalized)
      );
      document.querySelectorAll("[data-screen-dot]").forEach((d) =>
        d.classList.toggle("is-active", Number(d.getAttribute("data-screen-dot")) === normalized)
      );

      if (stageImg && SCREENS[normalized]) {
        if (transitionTimer) clearTimeout(transitionTimer);
        stageImg.style.opacity = "0.25";
        transitionTimer = setTimeout(() => {
          stageImg.src = SCREENS[normalized];
          stageImg.style.opacity = "1";
          transitionTimer = null;
        }, 110);
      }
    };

    document.querySelectorAll("[data-screen-idx]").forEach((btn) => {
      btn.addEventListener("click", () => setScreen(Number(btn.getAttribute("data-screen-idx"))));
    });
    document.querySelectorAll("[data-screen-dot]").forEach((dot) => {
      dot.addEventListener("click", () => setScreen(Number(dot.getAttribute("data-screen-dot"))));
    });
    if (prevBtn) prevBtn.addEventListener("click", () => setScreen(state.screenIdx - 1));
    if (nextBtn) nextBtn.addEventListener("click", () => setScreen(state.screenIdx + 1));
  }

  function initExecutiveTabs() {
    const tabBtns = document.querySelectorAll("[data-exec-tab]");
    tabBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        const target = btn.getAttribute("data-exec-tab");
        tabBtns.forEach((b) => b.classList.toggle("is-active", b === btn));
        document.querySelectorAll(".exec-panel").forEach((panel) => {
          panel.classList.toggle("is-active", panel.id === `exec-panel-${target}`);
        });
        if (target === "financials" && window.MASHWAR_CHARTS) {
          window.MASHWAR_CHARTS.renderAll();
        }
      });
    });
  }

  function initPortalLinksAndTracks() {
    const isFile = window.location.protocol === "file:";
    const hostname = window.location.hostname || "127.0.0.1";
    const targetHost = hostname === "0.0.0.0" ? "127.0.0.1" : hostname;
    const protocol = window.location.protocol === "https:" ? "https:" : "http:";
    const isLocalHost =
      isFile || hostname === "127.0.0.1" || hostname === "localhost" || hostname === "0.0.0.0";
    const isUnifiedLandingPath = /^\/landing(\/|$)/.test(window.location.pathname || "");
    const isStandaloneLocalPort =
      isLocalHost && window.location.port !== "8080" && !isUnifiedLandingPath;
    const consumerUrl = isStandaloneLocalPort ? `${protocol}//${targetHost}:8080/` : "/";
    const adminUrl = isStandaloneLocalPort ? `${protocol}//${targetHost}:8080/admin/` : "/admin/";
    const trackUrl = isStandaloneLocalPort ? `${protocol}//${targetHost}:8080/track/` : "/track/";

    document.querySelectorAll("[data-live-web-btn]").forEach((link) => {
      link.setAttribute("href", consumerUrl);
    });
    document.querySelectorAll("[data-live-admin-btn]").forEach((link) => {
      link.setAttribute("href", adminUrl);
    });
    document.querySelectorAll("[data-live-track-btn]").forEach((link) => {
      link.setAttribute("href", trackUrl);
    });

    document.querySelectorAll("[data-contact-track]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const trackIdx = Number(btn.getAttribute("data-contact-track")) || 0;
        const contactSection = document.getElementById("contact");
        if (contactSection) contactSection.scrollIntoView({ behavior: "smooth" });
        const sel = document.getElementById("inv-interest");
        if (sel && sel.options[trackIdx]) {
          sel.selectedIndex = trackIdx;
        }
        const nameInput = document.getElementById("inv-name");
        if (nameInput) setTimeout(() => nameInput.focus(), 380);
      });
    });
  }

  function init() {
    const langBtn = document.getElementById("lang-toggle-btn");
    if (langBtn) {
      langBtn.addEventListener("click", () => applyLanguage(state.lang === "ar" ? "en" : "ar"));
    }

    initHeaderScroll();
    initMobileDrawer();
    initRevealObserver();
    initKpiCountUp();
    initCorridorAndCalculator();
    initConsumerShowcase();
    initExecutiveTabs();
    initPortalLinksAndTracks();
    applyLanguage("ar");
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
