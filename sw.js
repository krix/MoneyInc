// Legt das ganze Spiel auf dem Handy ab, danach startet es auch ohne Internet.
// Eine neue Version wird im Hintergrund geladen und beim nächsten Start benutzt.
const NAME = 'moneyinc-20261223203534';
const FILES = ["./", "game_20261223203534.audio.position.worklet.js", "game_20261223203534.audio.worklet.js", "game_20261223203534.js", "game_20261223203534.pck", "game_20261223203534.wasm", "icon-180.png", "icon-192.png", "icon-512.png", "icon-rund-512.png", "laden.jpg", "logo.png", "manifest.webmanifest"];
self.addEventListener('install', e => e.waitUntil(caches.open(NAME).then(c => Promise.all(FILES.map(async f => {
  const r = await fetch(f, { cache: f === './' ? 'reload' : 'default' });
  if (!r.ok) throw new Error(f + ' ' + r.status);
  await c.put(f, r);
})))));
self.addEventListener('activate', e => e.waitUntil(caches.keys()
  .then(k => Promise.all(k.filter(n => n.startsWith('moneyinc-') && n !== NAME).map(n => caches.delete(n))))
  .then(() => self.clients.claim())));
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  const key = e.request.mode === 'navigate' ? './' : e.request;
  e.respondWith(caches.open(NAME).then(c => c.match(key)).then(r => r || fetch(e.request)));
});
