'use strict';

// ---------------------------------------------------------------------------
// Haircutting service worker — app shell only.
//
// Rules that must never break:
//  * /api/ requests (queue, booking, owner panel) are NETWORK-ONLY. A cached
//    queue number is a wrong queue number, so the API is never read from or
//    written to any cache, whatever origin the backend lives on.
//  * Page navigations and code (html/css/js/json) are network-first, so a
//    fresh deploy is picked up at once and new HTML never runs old JS; the
//    cached shell is only the offline fallback.
//  * Icons are cache-first with a background refresh (they never change
//    meaning between deploys).
//  * Everything cross-origin (fonts, Leaflet, map tiles, route lookup) is
//    left to the network untouched.
// All paths are relative so this works under the GitHub Pages /Haircutting/
// sub-path as well as at a domain root. Bump CACHE_VERSION on shell changes.
// ---------------------------------------------------------------------------
const CACHE_VERSION = 'haircutting-shell-v10';
const SHELL_FILES = [
  './',
  './index.html',
  './styles.css?v=10',
  './app.js?v=10',
  './config.js?v=10',
  './manifest.json?v=10',
  './icons/icon-192.png',
  './icons/icon-512.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_VERSION)
      .then((cache) => cache.addAll(SHELL_FILES))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((names) => Promise.all(
        names.filter((name) => name !== CACHE_VERSION)
          .map((name) => caches.delete(name))
      ))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return; // bookings/logins: straight to network

  const url = new URL(request.url);

  // Live data: never from cache, never into cache.
  if (url.pathname.includes('/api/')) return;

  // Page load: fresh page first, cached shell only when offline.
  if (request.mode === 'navigate') {
    event.respondWith(
      fetch(request)
        .then((response) => {
          const copy = response.clone();
          caches.open(CACHE_VERSION).then((cache) => cache.put('./index.html', copy));
          return response;
        })
        .catch(() => caches.match('./index.html', { ignoreSearch: true })
          .then((cached) => cached || caches.match('./', { ignoreSearch: true })))
    );
    return;
  }

  // Cross-origin (fonts, Leaflet CDN, OSM tiles, OSRM): network only.
  if (url.origin !== self.location.origin) return;

  const isCode = /\.(?:html|css|js|json)$/.test(url.pathname) ||
    url.pathname.endsWith('/');
  if (isCode) {
    // Fresh code first; cached copy only when the network is gone.
    event.respondWith(
      fetch(request).then((response) => {
        if (response && response.ok) {
          const copy = response.clone();
          caches.open(CACHE_VERSION).then((cache) => cache.put(request, copy));
        }
        return response;
      }).catch(() => caches.match(request, { ignoreSearch: true }))
    );
    return;
  }

  // Icons and other static assets: cache first, refresh in the background.
  event.respondWith(
    caches.match(request, { ignoreSearch: true }).then((cached) => {
      const network = fetch(request).then((response) => {
        if (response && response.ok) {
          const copy = response.clone();
          caches.open(CACHE_VERSION).then((cache) => cache.put(request, copy));
        }
        return response;
      }).catch(() => cached);
      return cached || network;
    })
  );
});
