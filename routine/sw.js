/* 치이카와 루틴체크 — Service Worker
 * 홈 화면 설치 조건 충족 + 오프라인에서도 마지막 화면 열림.
 * 항상 네트워크 우선(새 버전이 바로 보이도록), 실패 시 캐시로 폴백.
 */
const CACHE = 'chiikawa-routine-v1';
const PRECACHE = [
  './',
  './index.html',
  './manifest.webmanifest',
  './stamps/stamp1.png',
  './stamps/stamp2.png',
  './stamps/stamp3.png',
  './stamps/stamp4.png'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      .then((cache) => cache.addAll(PRECACHE))
      .catch(() => {})
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(keys.filter((key) => key !== CACHE).map((key) => caches.delete(key)))
      )
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  if (!url.pathname.startsWith('/bbambbamz-office/routine/')) return; // 오피스 화면은 건드리지 않음

  event.respondWith(
    fetch(request)
      .then((response) => {
        if (response && response.ok) {
          const copy = response.clone();
          caches.open(CACHE).then((cache) => cache.put(request, copy)).catch(() => {});
        }
        return response;
      })
      .catch(() =>
        caches.match(request).then((cached) => {
          if (cached) return cached;
          if (request.mode === 'navigate') return caches.match('./index.html');
          return Response.error();
        })
      )
  );
});
