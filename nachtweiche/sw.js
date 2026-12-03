const CACHE='nachtweiche-release-2',FILES=['./','./index.html','./style.css?v=2','./rail.js','./levels.js','./par.js','./game.js?v=2','./cover.svg','./manifest.webmanifest'];
self.addEventListener('install',e=>e.waitUntil(caches.open(CACHE).then(c=>c.addAll(FILES)).then(()=>self.skipWaiting())));
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(k=>k.startsWith('nachtweiche-release-')&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{
  if(e.request.method!=='GET'||!e.request.url.startsWith(self.registration.scope))return;
  e.respondWith(fetch(e.request).catch(async()=>await (await caches.open(CACHE)).match(e.request,{ignoreSearch:true})||new Response('Nicht im Offline-Speicher.',{status:503})));
});
