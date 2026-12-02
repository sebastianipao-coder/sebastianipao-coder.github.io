// Service worker di "Le mie app": tiene in cache solo la pagina iniziale,
// così si apre anche senza rete. Le richieste delle singole app passano senza toccarle.
const CACHE = "hub-v6";
const LIB = "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.js";
const MIEI = ["/", "/index.html", "/manifest.json", "/icon-180.png", "/icon-192.png", "/icon-512.png", "/hub-back.js",
  "/garage/icon-192.png", "/prenotazioni/icon-192.png", "/giornate/icon-192.png", "/creme/icon-192.png", "/ordini/icon-192.png", LIB];
self.addEventListener("install", e => { e.waitUntil(caches.open(CACHE).then(c => c.addAll(MIEI)).catch(() => {})); self.skipWaiting(); });
self.addEventListener("activate", e => { e.waitUntil(caches.keys().then(k => Promise.all(k.filter(x => x.startsWith("hub-") && x !== CACHE).map(x => caches.delete(x)))).then(() => self.clients.claim())); });
self.addEventListener("fetch", e => {
  const u = new URL(e.request.url);
  const mio = u.href === LIB || (u.origin === location.origin && MIEI.includes(u.pathname));
  if (e.request.method !== "GET" || !mio) return;
  e.respondWith((async () => {
    const c = await caches.open(CACHE);
    try {
      const ctl = new AbortController(); const t = setTimeout(() => ctl.abort(), 5000);
      const r = await fetch(e.request, { cache: "no-cache", signal: ctl.signal }); clearTimeout(t);
      if (r.ok) c.put(e.request, r.clone());
      return r;
    } catch (err) {
      return (await c.match(e.request, { ignoreSearch: true })) || (e.request.mode === "navigate" ? await c.match("/index.html") : null) || Response.error();
    }
  })());
});
