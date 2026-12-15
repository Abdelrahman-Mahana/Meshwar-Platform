import { initializeApp } from "https://www.gstatic.com/firebasejs/11.4.0/firebase-app.js";
import {
  getFirestore,
  collection,
  doc,
  setDoc,
  onSnapshot,
  serverTimestamp,
} from "https://www.gstatic.com/firebasejs/11.4.0/firebase-firestore.js";

const firebaseConfig = {
  projectId: "mashwar-qatar-2026-ec99d",
  appId: "1:820084343406:web:ad6ce9779a06584bd35c7f",
  storageBucket: "mashwar-qatar-2026-ec99d.firebasestorage.app",
  apiKey: "AIzaSyB-wPAJ3Dy4cMkuyaRcnYCh6kn6kk5vzTc",
  authDomain: "mashwar-qatar-2026-ec99d.firebaseapp.com",
  messagingSenderId: "820084343406",
  measurementId: "G-S2DSLPL6RB",
};

const app = initializeApp(firebaseConfig);
const db = getFirestore(app);

const INQUIRIES_COLLECTION = "investor_inquiries";
const EARLY_ACCESS_COLLECTION = "early_access_waitlist";

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const PHONE_RE = /^\+?[0-9\s\-()]{7,25}$/;
const COOLDOWN_MS = 15000;

const ALLOWED_USER_CATEGORIES = new Set([
  "passenger",
  "driver",
  "sender",
  "supplier",
  "business",
  "partner",
]);

const ALLOWED_SERVICE_INTERESTS = new Set([
  "rides",
  "parcels",
  "worksite",
  "all",
]);

const WAITLIST_KEYS_STORAGE = "mashwar_ea_waitlist_keys_v1";
const WAITLIST_COOLDOWN_STORAGE = "mashwar_ea_last_submit_ts";

function getCurrentLang() {
  return document.documentElement.lang === "en" ? "en" : "ar";
}

function getI18nText(key, fallbackAr, fallbackEn) {
  const lang = getCurrentLang();
  const dict = window.MASHWAR_I18N && window.MASHWAR_I18N[lang];
  if (dict && typeof dict[key] === "string" && dict[key].trim()) {
    return dict[key];
  }
  return lang === "en" ? fallbackEn : fallbackAr;
}

function notifyToast(message, variant = "info") {
  if (typeof window.showMashwarToast === "function") {
    try {
      window.showMashwarToast(message, variant);
    } catch (_) {
      // Ignore UI toast failures so form state remains authoritative.
    }
  }
}

function safeStorageGet(key) {
  try {
    return window.localStorage.getItem(key);
  } catch (_) {
    return null;
  }
}

function safeStorageSet(key, value) {
  try {
    window.localStorage.setItem(key, value);
  } catch (_) {
    // Private browsing or quota errors should never break submission.
  }
}

function getCooldownRemainingSec(storageKey) {
  const raw = safeStorageGet(storageKey);
  const lastTs = Number(raw);
  if (!Number.isFinite(lastTs) || lastTs <= 0) return 0;
  const elapsed = Date.now() - lastTs;
  if (elapsed >= COOLDOWN_MS || elapsed < 0) return 0;
  return Math.ceil((COOLDOWN_MS - elapsed) / 1000);
}

function markCooldown(storageKey) {
  safeStorageSet(storageKey, String(Date.now()));
}

function getRecordedWaitlistKeys() {
  const raw = safeStorageGet(WAITLIST_KEYS_STORAGE);
  if (!raw) return [];
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch (_) {
    return [];
  }
}

function hasRecordedWaitlistKey(emailKey) {
  return getRecordedWaitlistKeys().includes(emailKey);
}

function recordWaitlistKey(emailKey) {
  const existing = getRecordedWaitlistKeys();
  if (!existing.includes(emailKey)) {
    existing.push(emailKey);
    const trimmed = existing.slice(-50);
    safeStorageSet(WAITLIST_KEYS_STORAGE, JSON.stringify(trimmed));
  }
}

function fallbackDeterministicHash40(input) {
  const seeds = [0x811c9dc5, 0x9e3779b9, 0x85ebca6b, 0xc2b2ae35, 0x27d4eb2f];
  let hex = "";
  for (let s = 0; s < seeds.length; s += 1) {
    let h = seeds[s] >>> 0;
    for (let i = 0; i < input.length; i += 1) {
      h ^= input.charCodeAt(i);
      h = Math.imul(h, 0x01000193) >>> 0;
    }
    h ^= h >>> 16;
    h = Math.imul(h, 0x85ebca6b) >>> 0;
    h ^= h >>> 13;
    hex += (h >>> 0).toString(16).padStart(8, "0");
  }
  return hex.slice(0, 40);
}

async function computeEmailKey(normalizedEmail) {
  try {
    if (
      typeof window !== "undefined" &&
      window.crypto &&
      window.crypto.subtle &&
      typeof TextEncoder !== "undefined"
    ) {
      const data = new TextEncoder().encode(normalizedEmail);
      const hashBuffer = await window.crypto.subtle.digest("SHA-256", data);
      const hashBytes = new Uint8Array(hashBuffer);
      let hex = "";
      for (let i = 0; i < hashBytes.length; i += 1) {
        hex += hashBytes[i].toString(16).padStart(2, "0");
      }
      return hex.slice(0, 40);
    }
  } catch (_) {
    // Fall through to deterministic JS hash when SubtleCrypto is unavailable.
  }
  return fallbackDeterministicHash40(normalizedEmail);
}

function setStatusState({
  statusEl,
  statusRefEl,
  errorEl,
  type,
  message,
  refCode,
  refFormatter,
}) {
  if (!statusEl || !errorEl) return;

  if (type === "success") {
    errorEl.textContent = "";
    errorEl.classList.remove("is-visible");
    errorEl.hidden = true;

    const textSpan = statusEl.querySelector(
      '[data-status-text], [data-i18n="f_success"], [data-i18n="ea_success"], [data-i18n="part_success"], .status-text'
    );
    if (textSpan) {
      textSpan.textContent = message;
    } else if (statusRefEl && statusEl.contains(statusRefEl)) {
      let msgNode = statusEl.querySelector("[data-dynamic-status-text]");
      if (!msgNode) {
        msgNode = document.createElement("span");
        msgNode.setAttribute("data-dynamic-status-text", "1");
        statusEl.insertBefore(msgNode, statusRefEl);
      }
      msgNode.textContent = `${message} `;
    } else {
      statusEl.textContent = message;
    }

    if (statusRefEl) {
      const formatRef =
        typeof refFormatter === "function"
          ? refFormatter
          : (code) => `(#${code})`;
      statusRefEl.textContent = refCode ? formatRef(refCode) : "";
    }

    statusEl.hidden = false;
    statusEl.classList.add("is-visible");
    return;
  }

  statusEl.classList.remove("is-visible");
  statusEl.hidden = true;
  errorEl.textContent = message;
  errorEl.hidden = false;
  errorEl.classList.add("is-visible");
}

function setButtonBusy(submitBtn, busy, busyText, idleText) {
  if (!submitBtn) return;
  submitBtn.disabled = busy;
  if (busy) {
    submitBtn.setAttribute("aria-busy", "true");
    submitBtn.textContent = busyText;
  } else {
    submitBtn.removeAttribute("aria-busy");
    submitBtn.textContent = idleText;
  }
}

function initEarlyAccessWaitlistForm() {
  const form = document.getElementById("early-access-form");
  const statusEl = document.getElementById("ea-status-success");
  const statusRefEl = document.getElementById("ea-status-ref");
  const errorEl = document.getElementById("ea-status-error");
  const submitBtn =
    document.getElementById("ea-submit-btn") ||
    form?.querySelector('button[type="submit"]');

  if (!form || !statusEl || !errorEl || !submitBtn) return;
  if (form.dataset.firebaseBound === "1") return;
  form.dataset.firebaseBound = "1";

  let isSubmitting = false;

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    if (isSubmitting) return;

    const honeypot = (document.getElementById("ea-website")?.value || "").trim();
    if (honeypot) {
      form.reset();
      return;
    }

    const nameEl = document.getElementById("ea-name");
    const emailEl = document.getElementById("ea-email");
    const phoneEl = document.getElementById("ea-phone");
    const cityEl = document.getElementById("ea-city");
    const categoryEl = document.getElementById("ea-category");
    const serviceEl = document.getElementById("ea-service");
    const consentEl = document.getElementById("ea-consent");

    const fullName = (nameEl?.value || "").trim();
    const emailRaw = (emailEl?.value || "").trim();
    const normalizedEmail = emailRaw.toLowerCase();
    const phone = (phoneEl?.value || "").trim();
    const city = (cityEl?.value || "").trim();
    const userCategory = (categoryEl?.value || "").trim();
    const serviceInterest = (serviceEl?.value || "").trim();
    const consentAccepted = Boolean(consentEl?.checked);

    const showError = (message, focusEl) => {
      setStatusState({
        statusEl,
        statusRefEl,
        errorEl,
        type: "error",
        message,
      });
      if (focusEl && typeof focusEl.focus === "function") {
        focusEl.focus();
      }
    };

    if (fullName.length < 2 || fullName.length > 120) {
      showError(
        getI18nText(
          "ea_err_name",
          "يرجى إدخال الاسم الكامل (حرفين على الأقل).",
          "Please enter your full name (at least 2 characters)."
        ),
        nameEl
      );
      return;
    }

    if (
      normalizedEmail.length < 5 ||
      normalizedEmail.length > 160 ||
      !EMAIL_RE.test(normalizedEmail)
    ) {
      showError(
        getI18nText(
          "ea_err_email",
          "يرجى إدخال بريد إلكتروني صحيح.",
          "Please enter a valid email address."
        ),
        emailEl
      );
      return;
    }

    if (phone && (phone.length > 30 || !PHONE_RE.test(phone))) {
      showError(
        getI18nText(
          "ea_err_phone",
          "يرجى إدخال رقم جوال صحيح أو ترك الحقل فارغاً.",
          "Please enter a valid phone number or leave it blank."
        ),
        phoneEl
      );
      return;
    }

    if (city.length < 2 || city.length > 80) {
      showError(
        getI18nText(
          "ea_err_city",
          "يرجى اختيار أو إدخال مدينتك.",
          "Please select or enter your city."
        ),
        cityEl
      );
      return;
    }

    if (!ALLOWED_USER_CATEGORIES.has(userCategory)) {
      showError(
        getI18nText(
          "ea_err_category",
          "يرجى اختيار فئة المستخدم المناسبة.",
          "Please select your user category."
        ),
        categoryEl
      );
      return;
    }

    if (!ALLOWED_SERVICE_INTERESTS.has(serviceInterest)) {
      showError(
        getI18nText(
          "ea_err_service",
          "يرجى اختيار الخدمة التي تهمك.",
          "Please select the service you are interested in."
        ),
        serviceEl
      );
      return;
    }

    if (!consentAccepted) {
      showError(
        getI18nText(
          "ea_err_consent",
          "يرجى الموافقة على تلقي إشعار الإطلاق وسياسة الخصوصية للمتابعة.",
          "Please accept the launch notification and privacy consent to continue."
        ),
        consentEl
      );
      return;
    }

    const remainingSec = getCooldownRemainingSec(WAITLIST_COOLDOWN_STORAGE);
    if (remainingSec > 0) {
      const lang = getCurrentLang();
      const cooldownMsg =
        lang === "en"
          ? `Please wait ${remainingSec} seconds before submitting again.`
          : `يرجى الانتظار ${remainingSec} ثانية قبل إعادة المحاولة.`;
      showError(cooldownMsg);
      return;
    }

    const duplicateMessage = getI18nText(
      "ea_err_duplicate",
      "هذا البريد الإلكتروني مسجّل بالفعل في قائمة انتظار الإطلاق — سنُشعرك فور الإطلاق!",
      "This email is already registered on the launch waitlist — we'll notify you as soon as we launch!"
    );

    const originalBtnText = submitBtn.textContent;
    isSubmitting = true;
    setButtonBusy(
      submitBtn,
      true,
      getI18nText(
        "ea_sending",
        "جاري تسجيلك في قائمة الانتظار...",
        "Joining the launch waitlist..."
      ),
      originalBtnText
    );

    try {
      const emailKey = await computeEmailKey(normalizedEmail);

      if (hasRecordedWaitlistKey(emailKey)) {
        showError(duplicateMessage, emailEl);
        notifyToast(duplicateMessage, "info");
        return;
      }

      const lang = getCurrentLang();
      const createdAtIso = new Date().toISOString();
      const pageUrl = String(window.location.href || "").trim().slice(0, 300);

      const record = {
        id: emailKey,
        fullName: fullName.slice(0, 120),
        email: normalizedEmail.slice(0, 160),
        city: city.slice(0, 80),
        userCategory,
        serviceInterest,
        consentAccepted: true,
        lang,
        source: "landing_waitlist",
        status: "waitlisted",
        createdAtIso,
        createdAt: serverTimestamp(),
      };

      if (phone) record.phone = phone.slice(0, 30);
      if (pageUrl) record.pageUrl = pageUrl;

      await setDoc(doc(db, EARLY_ACCESS_COLLECTION, emailKey), record);

      recordWaitlistKey(emailKey);
      markCooldown(WAITLIST_COOLDOWN_STORAGE);

      const shortRef = emailKey.slice(0, 8).toUpperCase();
      const successMsg = getI18nText(
        "ea_success",
        "تم تسجيلك بنجاح في قائمة انتظار الإطلاق المبكر لرفيقك السعودية! سنُشعرك فور الإطلاق.",
        "You're on the RAFEEQAK Saudi Arabia early-access waitlist! We'll notify you as soon as we launch."
      );

      setStatusState({
        statusEl,
        statusRefEl,
        errorEl,
        type: "success",
        message: successMsg,
        refCode: shortRef,
        refFormatter: (code) => `#${code}`,
      });
      notifyToast(successMsg, "success");
      form.reset();
    } catch (err) {
      const code = String(err?.code || "").toLowerCase();
      if (code === "permission-denied") {
        try {
          const emailKey = await computeEmailKey(normalizedEmail);
          recordWaitlistKey(emailKey);
        } catch (_) {
          // Non-fatal if hashing fails during error handling.
        }
        markCooldown(WAITLIST_COOLDOWN_STORAGE);
        showError(duplicateMessage, emailEl);
        notifyToast(duplicateMessage, "info");
        return;
      }

      console.error("[RAFEEQAK Early-Access Waitlist]", err);
      const errMsg = getI18nText(
        "ea_err_network",
        "تعذر إتمام التسجيل حالياً بسبب خطأ في الاتصال. يرجى المحاولة مرة أخرى بعد قليل.",
        "Unable to complete your waitlist registration right now due to a connection error. Please try again shortly."
      );
      showError(errMsg);
      notifyToast(errMsg, "error");
    } finally {
      isSubmitting = false;
      const idleLabel = submitBtn.dataset.i18n
        ? getI18nText(submitBtn.dataset.i18n, originalBtnText, originalBtnText)
        : originalBtnText;
      setButtonBusy(submitBtn, false, "", idleLabel);
    }
  });
}

function bindInquiryForm(config) {
  const form = document.getElementById(config.formId);
  const statusEl = document.getElementById(config.statusElId);
  const statusRefEl = document.getElementById(config.statusRefElId);
  const errorEl = document.getElementById(config.errorElId);
  const submitBtn =
    document.getElementById(config.submitBtnId) ||
    form?.querySelector('button[type="submit"]');

  if (!form || !statusEl || !errorEl || !submitBtn) return;
  if (form.dataset.firebaseBound === "1") return;
  form.dataset.firebaseBound = "1";

  let isSubmitting = false;

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    if (isSubmitting) return;

    const honeypot = (document.getElementById(config.honeypotId)?.value || "").trim();
    if (honeypot) {
      form.reset();
      return;
    }

    const nameEl = document.getElementById(config.nameId);
    const orgEl = document.getElementById(config.orgId);
    const emailEl = document.getElementById(config.emailId);
    const phoneEl = document.getElementById(config.phoneId);
    const typeEl = document.getElementById(config.typeId);
    const notesEl = document.getElementById(config.notesId);

    const fullName = (nameEl?.value || "").trim();
    const organization = (orgEl?.value || "").trim();
    const email = (emailEl?.value || "").trim();
    const phone = (phoneEl?.value || "").trim();
    const rawTypeVal = (typeEl?.value || "").trim();
    const inquiryType = rawTypeVal
      ? (
          typeEl?.options?.[typeEl.selectedIndex]?.textContent ||
          rawTypeVal
        ).trim()
      : "";
    const notes = (notesEl?.value || "").trim();

    if (
      fullName.length < 2 ||
      organization.length < 1 ||
      email.length < 5 ||
      !EMAIL_RE.test(email) ||
      inquiryType.length < 2
    ) {
      setStatusState({
        statusEl,
        statusRefEl,
        errorEl,
        type: "error",
        message: getI18nText(
          "f_err_validation",
          "يرجى التأكد من إدخال الاسم والجهة وبريد إلكتروني صحيح ونوع الشراكة قبل الإرسال.",
          "Please provide a valid name, organization, email address, and inquiry type before submitting."
        ),
      });
      return;
    }

    if (phone && (phone.length > 30 || !PHONE_RE.test(phone))) {
      setStatusState({
        statusEl,
        statusRefEl,
        errorEl,
        type: "error",
        message: getI18nText(
          "ea_err_phone",
          "يرجى إدخال رقم جوال صحيح أو ترك الحقل فارغاً.",
          "Please enter a valid phone number or leave it blank."
        ),
      });
      return;
    }

    const remainingSec = getCooldownRemainingSec(config.cooldownKey);
    if (remainingSec > 0) {
      const lang = getCurrentLang();
      setStatusState({
        statusEl,
        statusRefEl,
        errorEl,
        type: "error",
        message:
          lang === "en"
            ? `Please wait ${remainingSec} seconds before sending another inquiry.`
            : `يرجى الانتظار ${remainingSec} ثانية قبل إرسال طلب آخر.`,
      });
      return;
    }

    const originalBtnText = submitBtn.textContent;
    isSubmitting = true;
    setButtonBusy(
      submitBtn,
      true,
      getI18nText(
        "f_sending",
        "جاري إرسال طلبك وتأمينه...",
        "Sending and securing your inquiry..."
      ),
      originalBtnText
    );

    try {
      const inquiryRef = doc(collection(db, INQUIRIES_COLLECTION));
      const lang = getCurrentLang();
      const createdAtIso = new Date().toISOString();
      const pageUrl = String(window.location.href || "").trim().slice(0, 300);

      const record = {
        id: inquiryRef.id,
        fullName: fullName.slice(0, 120),
        organization: organization.slice(0, 160),
        email: email.slice(0, 160),
        inquiryType: inquiryType.slice(0, 200),
        lang,
        source: "landing_page",
        status: "new",
        createdAtIso,
        createdAt: serverTimestamp(),
      };

      if (phone) record.phone = phone.slice(0, 30);
      if (notes) record.notes = notes.slice(0, 2000);
      if (pageUrl) record.pageUrl = pageUrl;

      await setDoc(inquiryRef, record);
      markCooldown(config.cooldownKey);

      const shortRef = inquiryRef.id.slice(0, 6).toUpperCase();
      const baseSuccess = getI18nText(
        config.successI18nKey || "f_success",
        "تم استلام طلبك وحفظه بنجاح! سيتواصل معك فريق رفيقك السعودية قريباً، ويمكنك أيضاً مراسلتنا مباشرة على info@mashwar.sa.",
        "Your inquiry has been saved! The RAFEEQAK Saudi Arabia team will follow up shortly, or you can email info@mashwar.sa directly."
      );

      setStatusState({
        statusEl,
        statusRefEl,
        errorEl,
        type: "success",
        message: baseSuccess,
        refCode: shortRef,
        refFormatter: config.refFormatter,
      });
      notifyToast(baseSuccess, "success");
      form.reset();
    } catch (err) {
      console.error("[RAFEEQAK Firebase Contact]", err);
      const errMsg = getI18nText(
        "f_err",
        "تعذر حفظ الطلب حالياً. يرجى مراسلتنا مباشرة على info@mashwar.sa.",
        "Unable to save your inquiry right now. Please contact info@mashwar.sa directly."
      );
      setStatusState({
        statusEl,
        statusRefEl,
        errorEl,
        type: "error",
        message: errMsg,
      });
      notifyToast(errMsg, "error");
    } finally {
      isSubmitting = false;
      const idleLabel = submitBtn.dataset.i18n
        ? getI18nText(
            submitBtn.dataset.i18n,
            originalBtnText,
            originalBtnText
          )
        : getI18nText("f_submit", originalBtnText, originalBtnText);
      setButtonBusy(submitBtn, false, "", idleLabel);
    }
  });
}

function initPartnershipModalForm() {
  bindInquiryForm({
    formId: "partnership-form",
    honeypotId: "part-website",
    nameId: "part-name",
    orgId: "part-org",
    emailId: "part-email",
    phoneId: "part-phone",
    typeId: "part-type",
    notesId: "part-notes",
    submitBtnId: "part-submit-btn",
    statusElId: "part-status-success",
    statusRefElId: "part-status-ref",
    errorElId: "part-status-error",
    cooldownKey: "mashwar_part_last_submit_ts",
    successI18nKey: "part_success",
    refFormatter: (code) => `#${code}`,
  });
}

function initInvestorContactForm() {
  bindInquiryForm({
    formId: "investor-form",
    honeypotId: "inv-website",
    nameId: "inv-name",
    orgId: "inv-org",
    emailId: "inv-email",
    phoneId: "inv-phone",
    typeId: "inv-interest",
    notesId: "inv-notes",
    submitBtnId: "investor-submit-btn",
    statusElId: "investor-form-status",
    statusRefElId: "investor-form-ref",
    errorElId: "investor-form-error",
    cooldownKey: "mashwar_inv_last_submit_ts",
    successI18nKey: "f_success",
    refFormatter: (code) => `(#${code})`,
  });
}

function initPlatformPulseSync() {
  const pulseEl = document.getElementById("live-platform-pulse");
  if (!pulseEl) return;

  const renderPulse = (data) => {
    if (!data || typeof data !== "object") return;
    const lang = getCurrentLang();
    const thresholds =
      data.thresholds && typeof data.thresholds === "object"
        ? data.thresholds
        : {};
    const liveRides =
      Number(thresholds.liveRidesCount ?? data.liveRidesCount ?? 0) || 0;
    const liveWork =
      Number(
        thresholds.liveWorkRequestsCount ?? data.liveWorkRequestsCount ?? 0
      ) || 0;
    const verifiedProviders =
      Number(
        thresholds.verifiedProvidersCount ?? data.verifiedProvidersCount ?? 0
      ) || 0;
    const activeCorridors =
      Number(
        thresholds.activeCorridorsCount ?? data.activeCorridorsCount ?? 0
      ) || 0;
    const bannerActive = Boolean(data.bannerActive ?? data.broadcastActive);
    const bannerText =
      lang === "en"
        ? String(data.bannerEn ?? data.broadcastBannerEn ?? "").trim()
        : String(data.bannerAr ?? data.broadcastBannerAr ?? "").trim();

    const parts = [];
    if (liveRides > 0) {
      parts.push(
        lang === "en" ? `${liveRides} live rides` : `${liveRides} رحلة نشطة`
      );
    }
    if (liveWork > 0) {
      parts.push(
        lang === "en"
          ? `${liveWork} worksite requests`
          : `${liveWork} طلب موقع عمل`
      );
    }
    if (verifiedProviders > 0) {
      parts.push(
        lang === "en"
          ? `${verifiedProviders} verified providers`
          : `${verifiedProviders} مزوّد موثق`
      );
    }
    if (activeCorridors > 0) {
      parts.push(
        lang === "en"
          ? `${activeCorridors} KSA corridors`
          : `${activeCorridors} محور تشغيل سعودي`
      );
    }
    if (bannerActive && bannerText) {
      parts.push(bannerText);
    }

    if (parts.length === 0) {
      pulseEl.hidden = true;
      return;
    }

    const prefix = lang === "en" ? "Live Ops Pulse:" : "نبض التشغيل المباشر:";
    pulseEl.textContent = `${prefix} ${parts.join(" · ")}`;
    pulseEl.hidden = false;
  };

  try {
    let latestData = null;
    onSnapshot(
      doc(db, "platform_config", "global"),
      (snap) => {
        if (!snap.exists()) return;
        latestData = snap.data();
        renderPulse(latestData);
      },
      () => {
        // Silent fallback when offline or before config document is provisioned.
      }
    );

    const observer = new MutationObserver(() => {
      if (latestData) renderPulse(latestData);
    });
    observer.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ["lang"],
    });
  } catch (_) {
    // Silent fallback when Firestore client cannot attach live listener.
  }
}

function bootstrapLandingFirebase() {
  initEarlyAccessWaitlistForm();
  initPartnershipModalForm();
  initInvestorContactForm();
  initPlatformPulseSync();
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", bootstrapLandingFirebase);
} else {
  bootstrapLandingFirebase();
}
