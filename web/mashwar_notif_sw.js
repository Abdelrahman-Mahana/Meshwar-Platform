// RAFEEQAK Dedicated OS Notifications Service Worker
// Registered at scope '/mashwar-notif/' so it never conflicts with Flutter's
// root service worker ('flutter_service_worker.js' at '/').

self.addEventListener('install', function (event) {
  event.waitUntil(self.skipWaiting());
});

self.addEventListener('activate', function (event) {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('notificationclick', function (event) {
  event.notification.close();

  var data = event.notification && event.notification.data ? event.notification.data : {};
  var targetUrl = typeof data.url === 'string' && data.url.trim().length > 0 ? data.url.trim() : '/';

  event.waitUntil(
    self.clients
      .matchAll({ type: 'window', includeUncontrolled: true })
      .then(function (clientList) {
        var origin = self.location.origin;
        for (var i = 0; i < clientList.length; i++) {
          var client = clientList[i];
          if (client && typeof client.url === 'string' && client.url.indexOf(origin) === 0) {
            if (typeof client.focus === 'function') {
              return client.focus();
            }
          }
        }
        if (self.clients && typeof self.clients.openWindow === 'function') {
          return self.clients.openWindow(targetUrl);
        }
        return undefined;
      })
      .catch(function () {
        return undefined;
      })
  );
});
