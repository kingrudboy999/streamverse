/* StreamVerse — Firebase Cloud Messaging background service worker.
 * Handles push messages when the app/tab is closed or in the background.
 * Served at /firebase-messaging-sw.js (root scope) by the Flutter web build.
 */
importScripts('https://www.gstatic.com/firebasejs/10.12.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.12.2/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyA_djF1yl5S09ZYpNoQURhRYNe5XqxBj_Y',
  authDomain: 'streamverse-dccdb.firebaseapp.com',
  projectId: 'streamverse-dccdb',
  storageBucket: 'streamverse-dccdb.firebasestorage.app',
  messagingSenderId: '75693372592',
  appId: '1:75693372592:web:662dd2bf503b50c006b775',
  measurementId: 'G-XP1VE1ZYLP',
});

const messaging = firebase.messaging();

// We send data-only messages so the SW fully controls how they render.
messaging.onBackgroundMessage((payload) => {
  const d = payload.data || {};
  self.registration.showNotification(d.title || 'StreamVerse', {
    body: d.body || '',
    icon: '/icons/Icon-192.png',
    badge: '/icons/Icon-192.png',
    data: { link: d.link || '/' },
    tag: d.tag || undefined,
  });
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const link = (event.notification.data && event.notification.data.link) || '/';
  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then((wins) => {
      for (const w of wins) {
        if ('focus' in w) { w.navigate(link); return w.focus(); }
      }
      if (clients.openWindow) return clients.openWindow(link);
    })
  );
});
