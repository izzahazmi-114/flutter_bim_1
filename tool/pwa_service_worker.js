/* Generated release worker. Never cache Supabase, auth, or user API responses. */
const RELEASE = '__BIMO_RELEASE__';
const CACHE = 'bim-sign-' + RELEASE;
const RESOURCES = new Set(__BIMO_RESOURCES__);
const SHELL = __BIMO_SHELL__;
const root = new URL('./', self.registration.scope);
const resourceURL = (path) => new URL(path.split('/').map(encodeURIComponent).join('/'), root).href;

async function download(path) {
  const url = new URL(resourceURL(path));
  url.searchParams.set('__bim_release', RELEASE);
  const response = await fetch(url, {cache: 'no-store'});
  if (!response.ok) throw new Error('Resource unavailable: ' + path);
  return response;
}

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE);
    // Bounded batches avoid saturating slower phone connections.
    for (let i = 0; i < SHELL.length; i += 6) {
      await Promise.all(SHELL.slice(i, i + 6).map(async (path) => {
        await cache.put(resourceURL(path), await download(path));
      }));
    }
    // Wait for the user's Update now action before replacing an active worker.
  })());
});
self.addEventListener('message', (event) => {
  if (event.data?.type === 'ACTIVATE_UPDATE') event.waitUntil(self.skipWaiting());
});
self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    // Only delete caches owned by this app, not other apps on the origin.
    for (const key of await caches.keys()) {
      if (key.startsWith('bim-sign-') && key !== CACHE) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});
self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== root.origin || !url.pathname.startsWith(root.pathname)) return;
  // Explicit release downloads must bypass an old worker during installation.
  if (url.searchParams.has('__bim_release')) return;
  const path = decodeURIComponent(url.pathname.slice(root.pathname.length));
  const resource = request.mode === 'navigate' ? 'index.html' : path;
  if (!RESOURCES.has(resource)) return;
  // Only immutable build assets are cached. Query-bearing non-navigation
  // requests (e.g. dynamic endpoints) are left to the browser.
  if (request.mode !== 'navigate' && url.search) return;
  event.respondWith((async () => {
    const cache = await caches.open(CACHE);
    const cached = await cache.match(resourceURL(resource));
    if (cached) return cached;
    const response = await download(resource);
    await cache.put(resourceURL(resource), response.clone());
    return response;
  })());
});
