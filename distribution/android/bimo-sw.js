// Retire the previous PWA cache now that this site distributes the Android APK.
self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith('bim-sign-')) await caches.delete(key);
    }
    await self.clients.claim();
    await self.registration.unregister();
  })());
});
