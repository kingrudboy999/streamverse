/* StreamVerse — foreground Firebase Cloud Messaging shim.
 * Exposes a tiny string-only API the Flutter (Dart) app calls via JS interop:
 *   window.streamversePushSupported() -> bool
 *   window.streamverseGetToken()      -> Promise<string>  ('' = none, 'ERR:<reason>' = failure, else the FCM token)
 * Loaded from index.html after the firebase-app/messaging compat SDKs.
 */
(function () {
  var firebaseConfig = {
    apiKey: 'AIzaSyA_djF1yl5S09ZYpNoQURhRYNe5XqxBj_Y',
    authDomain: 'streamverse-dccdb.firebaseapp.com',
    projectId: 'streamverse-dccdb',
    storageBucket: 'streamverse-dccdb.firebasestorage.app',
    messagingSenderId: '75693372592',
    appId: '1:75693372592:web:662dd2bf503b50c006b775',
    measurementId: 'G-XP1VE1ZYLP',
  };

  // Web Push "Key pair" public key (Firebase Console -> Project settings ->
  // Cloud Messaging -> Web configuration -> "Key pair"). Public by design —
  // safe in client code. Left blank until provided; blank => push reports
  // "not configured" instead of silently failing.
  var VAPID_KEY = 'BFMar2TU2VzGpbcnV7EoJJ8CfLYRh5yVq0KHPwys74pumf3y0pHTvuWoOnHdtl0VaG_K1TrTgRUWob0kuWfgjkM';

  function available() {
    return !!(
      window.firebase &&
      firebase.messaging &&
      'serviceWorker' in navigator &&
      'Notification' in window &&
      (window.isSecureContext === true)
    );
  }

  window.streamversePushSupported = function () {
    return available() && !!VAPID_KEY;
  };

  var _messaging = null;
  function messaging() {
    if (_messaging) return _messaging;
    var app = firebase.apps && firebase.apps.length ? firebase.app() : firebase.initializeApp(firebaseConfig);
    _messaging = firebase.messaging(app);
    return _messaging;
  }

  window.streamverseGetToken = async function () {
    try {
      if (!available()) return '';
      if (!VAPID_KEY) return 'ERR:no_vapid';

      var perm = await Notification.requestPermission();
      if (perm !== 'granted') return 'ERR:denied';

      var reg = await navigator.serviceWorker.register('/firebase-messaging-sw.js');
      var m = messaging();

      // Foreground messages: show a native notification ourselves.
      try {
        m.onMessage(function (payload) {
          var d = (payload && payload.data) || {};
          if (Notification.permission === 'granted') {
            var n = new Notification(d.title || 'StreamVerse', {
              body: d.body || '',
              icon: '/icons/Icon-192.png',
              data: { link: d.link || '/' },
            });
            n.onclick = function () {
              window.focus();
              if (d.link) window.location.href = d.link;
              n.close();
            };
          }
        });
      } catch (e) { /* non-fatal */ }

      var token = await m.getToken({ vapidKey: VAPID_KEY, serviceWorkerRegistration: reg });
      return token || '';
    } catch (e) {
      return 'ERR:' + (e && e.message ? e.message : e);
    }
  };
})();
