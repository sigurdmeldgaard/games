const CACHE_NAME = 'spillekassen-cache-v18';
// Persistent cache for large immutable ML/Wasm assets (MediaPipe models &
// native_math.wasm) so app updates auto-reload without re-downloading ~40 MB.
const ML_CACHE_NAME = 'spillekassen-ml-v1';

function isImmutableMlAsset(pathname) {
  return (
    pathname.includes('/photo_worker/mediapipe/') ||
    pathname.endsWith('/photo_worker/native_math.wasm')
  );
}

const CORE_ASSETS = [
  './',
  './index.html',
  './manifest.json',
  './flutter_bootstrap.js',
  './favicon.png',
  './icons/Icon-192.png',
  './icons/Icon-512.png',
  './icons/Icon-maskable-192.png',
  './icons/Icon-maskable-512.png',
];

async function isNonEmptyOk(resp) {
  if (!resp || !resp.ok) return false;
  const len = resp.headers.get('content-length');
  if (len === '0') return false;
  try {
    const buf = await resp.clone().arrayBuffer();
    return buf.byteLength > 0;
  } catch (_) {
    return false;
  }
}

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE_NAME);
    const urls = new Set(CORE_ASSETS);
    try {
      const resp = await fetch('./precache_manifest.json', { cache: 'no-cache' });
      if (await isNonEmptyOk(resp)) {
        const manifest = await resp.json();
        const list = Array.isArray(manifest)
          ? manifest
          : (Array.isArray(manifest && manifest.entries) ? manifest.entries : []);
        for (const entry of list) {
          const rawUrl = typeof entry === 'string' ? entry : entry && entry.url;
          if (!rawUrl) continue;
          const clean = rawUrl.replace(/^\/+/, '');
          // Skip unused CanvasKit variants, optional ndarray Wasm photo worker,
          // & license dump during install; active runtime binaries are cached
          // automatically on first fetch for offline use.
          if (
            clean.startsWith('canvaskit/') ||
            clean.startsWith('photo_worker/') ||
            clean.startsWith('assets/NOTICES') ||
            clean === 'sw.js' ||
            clean === 'flutter_service_worker.js'
          ) {
            continue;
          }
          urls.add('./' + clean);
        }
      }
    } catch (_) {
      // Optional precache_manifest.json may not exist in dev mode.
    }
    await Promise.all(
      Array.from(urls).map(async (url) => {
        try {
          const req = new Request(url, { cache: 'reload' });
          const resp = await fetch(req);
          if (await isNonEmptyOk(resp)) {
            await cache.put(req, resp);
          }
        } catch (_) {}
      })
    );
    await self.skipWaiting();
  })());
});

self.addEventListener('message', (event) => {
  if (event.data && event.data.type === 'SKIP_WAITING') {
    self.skipWaiting();
  }
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(
      keys
        .filter((k) => k !== CACHE_NAME && k !== ML_CACHE_NAME)
        .map((k) => caches.delete(k))
    );
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  // Never intercept or cache the service worker script itself.
  if (url.pathname.endsWith('/sw.js')) return;

  const isNavigation =
    req.mode === 'navigate' ||
    url.pathname.endsWith('/') ||
    url.pathname.endsWith('/index.html') ||
    url.pathname.endsWith('/flutter_bootstrap.js') ||
    url.pathname.endsWith('/manifest.json');

  if (isNavigation) {
    event.respondWith((async () => {
      const cache = await caches.open(CACHE_NAME);
      try {
        const fresh = await fetch(req);
        if (await isNonEmptyOk(fresh)) {
          cache.put(req, fresh.clone());
          return fresh;
        }
      } catch (_) {}
      const cached = await cache.match(req);
      return cached || (await cache.match('./index.html')) || Response.error();
    })());
    return;
  }

  const targetCacheName = isImmutableMlAsset(url.pathname)
    ? ML_CACHE_NAME
    : CACHE_NAME;

  event.respondWith((async () => {
    const cache = await caches.open(targetCacheName);
    const cached = await cache.match(req);
    if (cached) return cached;
    try {
      const fresh = await fetch(req);
      if (await isNonEmptyOk(fresh)) {
        cache.put(req, fresh.clone());
        return fresh;
      }
      return fresh;
    } catch (_) {
      return Response.error();
    }
  })());
});
