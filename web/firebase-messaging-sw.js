// ============================================================
// FIREBASE MESSAGING SERVICE WORKER - SMARTWALLET
// ============================================================
importScripts('https://www.gstatic.com/firebasejs/10.7.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.7.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: "AIzaSyARq899r_0IXHNzMbK2pZzA2eEsXiqb4xw",
  authDomain: "smartwallet-app1.firebaseapp.com",
  projectId: "smartwallet-app1",
  storageBucket: "smartwallet-app1.firebasestorage.app",
  messagingSenderId: "800283166224",
  appId: "1:800283166224:web:4c72ab786f5c1b12e06c95",
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage(function(payload) {
  console.log('[firebase-messaging-sw] Background message:', payload);

  // If Chrome will auto-display (notification field present), skip manual show
  // to avoid showing 2 notifications
  if (payload.notification && payload.notification.title) {
    console.log('[firebase-messaging-sw] Notification auto-displayed by Chrome — skipping manual show');
    return;
  }

  // Data-only: show manually
  const title = (payload.data && payload.data.title) || 'SMARTWALLET';
  const body = (payload.data && payload.data.body) || '';
  const options = {
    body: body,
    icon: '/icons/Icon-192.png',
    badge: '/icons/Icon-192.png',
    data: payload.data || {},
    tag: (payload.data && payload.data.tag) || 'smartwallet',
  };
  return self.registration.showNotification(title, options);
});

self.addEventListener('notificationclick', function(event) {
  event.notification.close();
  event.waitUntil(clients.openWindow('/'));
});
