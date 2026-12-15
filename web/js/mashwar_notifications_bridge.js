// RAFEEQAK Web OS-Level Notifications Bridge (Android Chrome PWA, iOS 16.4+ Home Screen PWA, Desktop)
// Exposes window.MashwarNotifications for Dart JS interop.
(function () {
  'use strict';

  var SW_URL = '/mashwar_notif_sw.js';
  var SW_SCOPE = '/mashwar-notif/';
  var _swRegPromise = null;
  var _autoRequestBound = false;

  function isSupported() {
    return typeof window !== 'undefined' && 'Notification' in window;
  }

  function getPermission() {
    if (!isSupported()) {
      return 'unsupported';
    }
    try {
      return Notification.permission || 'default';
    } catch (_) {
      return 'unsupported';
    }
  }

  function _registerSw() {
    if (typeof navigator === 'undefined' || !('serviceWorker' in navigator)) {
      return Promise.resolve(null);
    }
    if (_swRegPromise) {
      return _swRegPromise;
    }
    _swRegPromise = navigator.serviceWorker
      .getRegistration(SW_SCOPE)
      .then(function (existing) {
        if (existing) {
          return existing;
        }
        return navigator.serviceWorker.register(SW_URL, { scope: SW_SCOPE });
      })
      .catch(function () {
        _swRegPromise = null;
        return null;
      });
    return _swRegPromise;
  }

  function _resolveActiveSwRegistration() {
    if (typeof navigator === 'undefined' || !('serviceWorker' in navigator)) {
      return Promise.resolve(null);
    }
    return navigator.serviceWorker
      .getRegistration(SW_SCOPE)
      .then(function (reg) {
        if (reg) {
          return reg;
        }
        return _registerSw();
      })
      .then(function (reg) {
        if (reg) {
          return reg;
        }
        // Fallback to navigator.serviceWorker.ready with a short timeout
        // so desktop/dev environments without an active SW fall back quickly.
        return new Promise(function (resolve) {
          var settled = false;
          var timer = setTimeout(function () {
            if (!settled) {
              settled = true;
              resolve(null);
            }
          }, 1500);
          navigator.serviceWorker.ready
            .then(function (readyReg) {
              if (!settled) {
                settled = true;
                clearTimeout(timer);
                resolve(readyReg || null);
              }
            })
            .catch(function () {
              if (!settled) {
                settled = true;
                clearTimeout(timer);
                resolve(null);
              }
            });
        });
      })
      .catch(function () {
        return null;
      });
  }

  function _requestNotificationPermissionRaw() {
    try {
      var maybePromise = Notification.requestPermission();
      if (maybePromise && typeof maybePromise.then === 'function') {
        return maybePromise;
      }
      return new Promise(function (resolve) {
        Notification.requestPermission(function (perm) {
          resolve(perm || getPermission());
        });
      });
    } catch (_) {
      return Promise.resolve(getPermission());
    }
  }

  function requestPermission() {
    if (!isSupported()) {
      return Promise.resolve('unsupported');
    }
    return _requestNotificationPermissionRaw()
      .then(function (result) {
        var perm = typeof result === 'string' && result ? result : getPermission();
        if (perm === 'granted') {
          return _registerSw()
            .catch(function () {
              return null;
            })
            .then(function () {
              return perm;
            });
        }
        return perm;
      })
      .catch(function () {
        return getPermission();
      });
  }

  function showNotification(title, body, tag, url, isUrgent) {
    if (!isSupported() || getPermission() !== 'granted') {
      return Promise.resolve(false);
    }

    var safeTitle = String(title || 'رفيقك');
    var safeBody = String(body || '');
    var urgent = Boolean(isUrgent);
    var safeUrl = typeof url === 'string' && url.trim().length > 0 ? url.trim() : '/';

    var options = {
      body: safeBody,
      icon: '/icons/Icon-192.png',
      badge: '/icons/Icon-maskable-192.png',
      dir: 'rtl',
      lang: 'ar',
      renotify: urgent,
      requireInteraction: urgent,
      vibrate: urgent ? [250, 120, 250, 120, 250] : [140, 70, 140],
      data: { url: safeUrl },
    };

    if (typeof tag === 'string' && tag.trim().length > 0) {
      options.tag = tag.trim();
    }

    return _resolveActiveSwRegistration()
      .then(function (swReg) {
        if (swReg && typeof swReg.showNotification === 'function') {
          return swReg
            .showNotification(safeTitle, options)
            .then(function () {
              return true;
            });
        }
        // Desktop browser fallback when ServiceWorkerRegistration is unavailable.
        try {
          var notif = new Notification(safeTitle, options);
          notif.onclick = function () {
            try {
              window.focus();
              notif.close();
            } catch (_) {}
          };
          return true;
        } catch (_) {
          return false;
        }
      })
      .catch(function () {
        try {
          var fallbackNotif = new Notification(safeTitle, options);
          fallbackNotif.onclick = function () {
            try {
              window.focus();
              fallbackNotif.close();
            } catch (_) {}
          };
          return true;
        } catch (_) {
          return false;
        }
      });
  }

  function bindAutoRequestOnFirstTap() {
    if (_autoRequestBound || !isSupported() || getPermission() !== 'default') {
      return false;
    }
    _autoRequestBound = true;

    function onFirstGesture() {
      try {
        window.removeEventListener('pointerdown', onFirstGesture, true);
        window.removeEventListener('keydown', onFirstGesture, true);
      } catch (_) {}
      if (getPermission() === 'default') {
        requestPermission().catch(function () {});
      }
    }

    try {
      window.addEventListener('pointerdown', onFirstGesture, {
        once: true,
        passive: true,
        capture: true,
      });
      window.addEventListener('keydown', onFirstGesture, {
        once: true,
        passive: true,
        capture: true,
      });
      return true;
    } catch (_) {
      _autoRequestBound = false;
      return false;
    }
  }

  window.MashwarNotifications = {
    isSupported: isSupported,
    getPermission: getPermission,
    requestPermission: requestPermission,
    showNotification: showNotification,
    bindAutoRequestOnFirstTap: bindAutoRequestOnFirstTap,
  };

  // Auto-register dedicated notification Service Worker on load if already granted.
  if (isSupported() && getPermission() === 'granted') {
    _registerSw();
  }
})();
