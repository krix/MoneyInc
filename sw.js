// Legt das ganze Spiel auf dem Handy ab, danach startet es auch ohne Internet.
// Eine neue Version wird im Hintergrund geladen und gilt, sobald sie vollständig da ist: Die Seite bietet dann das Neuladen an,
// spätestens der nächste Start benutzt sie. Das laufende Spiel hat alles im Speicher und merkt davon nichts.
const VERSION = '20261224001830', NAME = 'moneyinc-' + VERSION;
const FILES = ["./", "game_20261224001830.audio.position.worklet.js", "game_20261224001830.audio.worklet.js", "game_20261224001830.js", "game_20261224001830.pck", "game_20261224001830.wasm", "icon-180.png", "icon-192.png", "icon-512.png", "icon-rund-512.png", "laden.jpg", "logo.png", "manifest.webmanifest"];
const others = async () => (await caches.keys()).filter(n => n.startsWith('moneyinc-') && n !== NAME).sort();
self.addEventListener('install', e => e.waitUntil((async () => {
  const c = await caches.open(NAME);
  const done = await Promise.allSettled(FILES.map(async f => { // erst alle zu Ende bringen, auch wenn eine Datei scheitert
    if (await c.match(f)) return; // ein abgebrochener Download macht hier weiter
    const page = f === './';
    const r = await fetch(page ? './?v=' + VERSION : f, { cache: page ? 'reload' : 'default' });
    if (!r.ok) throw new Error(f + ' ' + r.status);
    // Der Server kann kurz nach dem Veröffentlichen noch die alte Seite liefern, die darf nicht zu den neuen Dateien
    if (page && !(await r.clone().text()).includes('game_' + VERSION)) throw new Error('Seite ist noch alt');
    await c.put(f, r);
  }));
  const bad = done.find(d => d.status === 'rejected');
  if (bad) throw bad.reason;
  await self.skipWaiting();
})()));
self.addEventListener('activate', e => e.waitUntil((async () => {
  // die vorige Version bleibt, bis die neue einmal läuft: Vielleicht lädt gerade noch eine Seite daraus
  for (const n of (await others()).slice(0, -1)) await caches.delete(n);
  await self.clients.claim();
  for (const c of await self.clients.matchAll()) c.postMessage({ version: VERSION });
})()));
self.addEventListener('message', e => {
  if (e.data && e.data.running === VERSION) e.waitUntil(others().then(k => Promise.all(k.map(n => caches.delete(n)))));
  else if (e.data && e.data.running) e.source.postMessage({ version: VERSION });
});
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  const key = e.request.mode === 'navigate' ? './' : e.request;
  e.respondWith(caches.open(NAME).then(c => c.match(key)).then(r => r || caches.match(key)).then(r => r || fetch(e.request)));
});
