const cacheName = "mech-evolution-offline-2";
self.addEventListener("install", (event) =>
  event.waitUntil(
    caches
      .open(cacheName)
      .then((cache) =>
        cache.addAll([
          "./",
          "./index.html",
          "./style.css",
          "./game.js",
          "./combat.js",
          "./systems.js",
          "../meeresreiniger/three.min.js",
        ]),
      )
      .then(() => self.skipWaiting()),
  ),
);
self.addEventListener("activate", (event) =>
  event.waitUntil(caches.delete("mech-evolution-offline-1").then(()=>self.clients.claim())),
);
self.addEventListener("fetch", (event) => {
  if (event.request.method === "GET")
    event.respondWith(
      caches
        .open(cacheName)
        .then(
          async (cache) =>
            (await cache.match(event.request, {ignoreSearch:event.request.mode==="navigate"})) || fetch(event.request),
        ),
    );
});
