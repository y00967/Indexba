const CACHE_NAME = "mstchrk-shell-v3";
const APP_SHELL = ["/", "/index.html", "/manifest.json", "/icon.svg", "/offline.html", "/download.html"];

self.addEventListener("install", event => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then(cache => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(
        keys.filter(key => key.startsWith("mstchrk-shell-") && key !== CACHE_NAME)
          .map(key => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", event => {
  const request = event.request;
  const url = new URL(request.url);

  // لا نخزّن بيانات الحسابات أو جلسات Supabase أو أي طلب غير آمن.
  if (request.method !== "GET" || url.origin !== self.location.origin) return;
  if (url.pathname.startsWith("/auth/") || url.pathname.startsWith("/rest/") ||
      url.pathname.startsWith("/storage/") || url.pathname.startsWith("/functions/")) return;

  if (request.mode === "navigate") {
    event.respondWith((async () => {
      try {
        const response = await fetch(request);
        if (response && response.ok) {
          const cache = await caches.open(CACHE_NAME);
          await cache.put("/", response.clone());
          await cache.put("/index.html", response.clone());
        }
        return response;
      } catch (_) {
        return (await caches.match("/")) ||
          (await caches.match("/index.html")) ||
          (await caches.match("/offline.html"));
      }
    })());
    return;
  }

  // ملفات واجهة التطبيق الثابتة فقط؛ لا يتم تخزين استجابات واجهات البيانات.
  if (url.pathname === "/manifest.json" || url.pathname === "/icon.svg" ||
      url.pathname === "/offline.html" || url.pathname === "/download.html" || /\\.(?:css|js|png|svg|webp|jpg|jpeg|woff2?)$/i.test(url.pathname)) {
    event.respondWith((async () => {
      const cache = await caches.open(CACHE_NAME);
      const cached = await cache.match(request);
      if (cached) return cached;
      try {
        const response = await fetch(request);
        if (response && response.ok) await cache.put(request, response.clone());
        return response;
      } catch (_) {
        return cached || Response.error();
      }
    })());
  }
});
