const CACHE = 'crystalbound-release-v3';
const ASSETS = ['./','./index.html','./style.css','./logic.js','./rewind.js','./rooms.js','./chamber-remix.js','./daily.js','./audio.js','./diorama.js','./temple-view.webp','./ashlar.webp','./main.js','./cover.svg','./icon.svg','./manifest.webmanifest','./echo.html','./echo.css','./echo-engine.js','./echo-levels.js','./echo.js'];
self.addEventListener('install', e => e.waitUntil(caches.open(CACHE).then(c=>c.addAll(ASSETS)).then(()=>self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(k=>k.startsWith('crystalbound-release-')&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim())));
self.addEventListener('fetch', e => {
  const url = new URL(e.request.url), scope = self.registration.scope;
  if(e.request.method !== 'GET' || !url.href.startsWith(scope)) return;
  e.respondWith(fetch(e.request).catch(async () => (await (await caches.open(CACHE)).match(e.request,{ignoreSearch:true})) || new Response('Offline nicht verfügbar.',{status:503})));
});
