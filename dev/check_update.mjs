// Prüft das Update der installierten App: node dev/check_update.mjs <Ordner mit alter Version> <build/web> [Bilderordner]
// Alt nach neu, neu nach noch neuer über den Knopf, veraltete Seite vom Server, abgebrochener Download. Spielstände müssen bleiben.
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { cpSync, existsSync, mkdtempSync, readdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { extname, join } from 'node:path';
const [old, fresh, out] = process.argv.slice(2);
const tmp = mkdtempSync(join(tmpdir(), 'moneyinc-update-'));
const versionOf = d => readFileSync(join(d, 'sw.js'), 'utf8').match(/20\d{12}/)[0];
const later = (n) => { // dieselbe Version noch einmal unter neuerem Namen
  const v = versionOf(fresh), w = String(BigInt(v) + BigInt(n)), d = join(tmp, w);
  cpSync(fresh, d, { recursive: true });
  for (const f of readdirSync(d)) { if (f.includes(v)) renameSync(join(d, f), join(d, f.replace(v, w))); }
  for (const f of ['index.html', 'sw.js']) writeFileSync(join(d, f), readFileSync(join(d, f), 'utf8').replaceAll(v, w));
  return d;
};
const C = later(1), D = later(2), E = later(3);
let dir = old, staleIndex = null, breakWasm = false, wasm = 0, pck = 0;
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.webmanifest': 'application/manifest+json', '.png': 'image/png', '.jpg': 'image/jpeg' };
const server = createServer((q, r) => {
  const n = decodeURIComponent(new URL(q.url, 'http://x').pathname).slice(1) || 'index.html';
  const f = join(n === 'index.html' && staleIndex || dir, n);
  if (n.endsWith('.wasm')) wasm++;
  if (n.endsWith('.pck')) pck++;
  if (!existsSync(f) || breakWasm && n.endsWith('.wasm')) { r.writeHead(existsSync(f) ? 503 : 404); return r.end(); }
  r.writeHead(200, { 'Content-Type': types[extname(f)] || 'application/octet-stream', 'Cache-Control': 'max-age=600' }); r.end(readFileSync(f));
}).listen(0, '127.0.0.1');
await new Promise(r => server.on('listening', r));
const url = `http://127.0.0.1:${server.address().port}/`;
const port = 9850 + Math.floor(Math.random() * 100), profile = join(tmp, 'profil');
const p = spawn(process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe', ['--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, '--no-first-run', '--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan', '--mute-audio', 'about:blank'], { stdio: 'ignore' });
setTimeout(() => { console.log('ABBRUCH nach 150 s'); p.kill(); process.exit(1); }, 150000).unref();
const wait = ms => new Promise(r => setTimeout(r, ms));
let errors = 0, ws, id = 0;
const check = (ok, name) => { console.log((ok ? 'ok     ' : 'FEHLER ') + name); if (!ok) errors++; };
const open = new Map();
const send = (method, params = {}) => new Promise((ok, no) => { open.set(++id, { ok, no }); ws.send(JSON.stringify({ id, method, params })); });
const js = async e => { const r = await send('Runtime.evaluate', { expression: e, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails)); return r.result.value; };
const until = async (e, s = 30) => { for (let i = 0; i < s * 4; i++) { if (await js(e).catch(() => false)) return true; await wait(250); } return false; };
const running = d => until(`!document.getElementById('start') && !!document.querySelector('script[src*="game_${versionOf(d)}"]')`);
const cached = d => `caches.open('moneyinc-${versionOf(d)}').then(c=>c.keys()).then(k=>k.length)`;
const banner = `document.getElementById('neu').classList.contains('an') && document.querySelector('#neu .ja').style.display === ''`;
const kept = async w => check(await js('localStorage.getItem("moneyinc:user://save_2.json")') === '{"probe":1}', 'Spielstand bleibt ' + w);
try {
  let page;
  for (let i = 0; i < 40 && !page; i++) { await wait(250); page = await fetch(`http://127.0.0.1:${port}/json`).then(r => r.json()).then(l => l.find(t => t.type === 'page')).catch(() => null); }
  ws = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise(r => ws.onopen = r);
  ws.onmessage = m => { const d = JSON.parse(m.data), w = open.get(d.id); if (w) { open.delete(d.id); d.error ? w.no(new Error(d.error.message)) : w.ok(d.result); } };
  await send('Page.enable'); await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 402, height: 874, deviceScaleFactor: 3, mobile: true });
  await send('Page.navigate', { url });
  check(await running(old), 'alte Version läuft');
  await js(`localStorage.setItem('moneyinc:user://save_2.json','{"probe":1}')`);
  check(await until('navigator.serviceWorker.getRegistration().then(r=>!!(r&&r.active))'), 'alte Version ist abgelegt');
  dir = fresh;
  await send('Page.reload');
  check(await running(old), 'nach dem Veröffentlichen startet zuerst noch die alte');
  // die Fassungen bis 23.12.2026 fragen nicht selbst nach, da hängt es am Browser, bei welchem Öffnen das Update kommt
  const taken = `caches.has('moneyinc-${versionOf(fresh)}').then(async h=>{const r=await navigator.serviceWorker.getRegistration();return h&&!!r.active&&!r.installing&&!r.waiting})`;
  let opens = 1;
  while (!(await until(taken, 8)) && opens < 6) { opens++; await send('Page.reload'); await running(old); }
  check(await js(taken), 'neue Version übernimmt, ohne dass die App zugeht, nach Öffnen Nr. ' + opens);
  await send('Page.reload');
  check(await running(fresh), 'einmal neu geöffnet: neue Version läuft'); await kept('beim Wechsel von der alten Version');
  check(await until(`caches.keys().then(k=>k.length===1)`), 'alte Dateien sind aufgeräumt');
  console.log('       Anzeige:', await js('miVersion'));
  check(!(await js(banner)), 'kein Hinweis ohne neue Version');

  dir = C; await send('Page.reload'); await running(fresh); // nachfragen muss die App von selbst
  check(await until(banner), 'Hinweis erscheint beim nächsten Start von selbst');
  if (out) { await wait(500); const r = await Promise.race([send('Page.captureScreenshot'), wait(6000)]); if (r) writeFileSync(join(out, 'update.png'), Buffer.from(r.data, 'base64')); }
  await js(`void document.querySelector('#neu .ja').click()`); await wait(500);
  check(await running(C), 'Knopf lädt die neue Version'); await kept('beim Laden über den Knopf');

  dir = D; staleIndex = C; await js('void miCheck()'); await wait(5000);
  check(!(await js(banner)), 'veraltete Seite vom Server wird nicht übernommen');
  await send('Page.reload'); check(await running(C), 'das Spiel startet dabei weiter');
  staleIndex = null; await wait(500); await js('void miCheck()');
  check(await until(banner), 'danach klappt das Update'); await js(`void document.querySelector('#neu .ja').click()`); await wait(500);
  check(await running(D), 'und läuft');

  dir = E; breakWasm = true; pck = 0; await js('void miCheck()'); await wait(5000);
  check(!(await js(banner)) && await js(cached(E)) > 5, 'abgebrochener Download: Fertiges bleibt liegen');
  breakWasm = false; await js('void miCheck()');
  check(await until(banner), 'zweiter Anlauf wird fertig'); check(pck === 1, 'ohne die Spieldaten noch einmal zu laden, Abrufe: ' + pck);
  await js(`void document.querySelector('#neu .ja').click()`); await wait(500);
  check(await running(E), 'und läuft'); await kept('am Ende');
} catch (e) { errors++; console.log('ABBRUCH', e); }
if (ws?.readyState === 1) await send('Browser.close').catch(() => {});
await wait(1200); p.kill(); server.close();
try { rmSync(tmp, { recursive: true, force: true, maxRetries: 5, retryDelay: 400 }); } catch { /* Chrome räumt noch auf */ }
console.log('fehler=' + errors);
process.exit(errors ? 1 : 0);
