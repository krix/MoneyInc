// Prüft die fertige Handyversion in Chrome: node dev/check_web.mjs <Adresse> <Bilderordner> [--drossel=4] [--iphone] [--hoch] [--stand=dev/spaet.json] [--messen]
// Eigenes leeres Profil, echte Fingerereignisse, hochkant und quer, Speichern, Neuladen, offline.
import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
const [url, out, ...opt] = process.argv.slice(2);
const ios = opt.includes('--iphone');
const stand = opt.find(o => o.startsWith('--stand='))?.slice(8); // Spielstand vorgeben, etwa dev/spaet.json
const high = opt.includes('--hoch'); // Grafik auf Hoch, dazu ein großer Bildschirm
const slow = +(opt.find(o => o.startsWith('--drossel=')) || '=1').split('=')[1];
const chrome = process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const profile = mkdtempSync(join(tmpdir(), 'moneyinc-'));
const port = 9400 + Math.floor(Math.random() * 400);
const p = spawn(chrome, ['--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, '--no-first-run', '--enable-gpu', '--use-angle=vulkan', '--enable-features=Vulkan', '--mute-audio', 'about:blank'], { stdio: 'ignore' });
setTimeout(() => { console.log('ABBRUCH nach 100 s'); p.kill(); process.exit(1); }, 100000).unref();
const wait = ms => new Promise(r => setTimeout(r, ms));
let errors = 0;
const check = (ok, name) => { console.log((ok ? 'ok     ' : 'FEHLER ') + name); if (!ok) errors++; };
let ws, id = 0;
const open = new Map(), log = [];
const send = (method, params = {}) => new Promise((ok, no) => { open.set(++id, { ok, no }); ws.send(JSON.stringify({ id, method, params })); });
const js = async e => { const r = await send('Runtime.evaluate', { expression: e, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails)); return r.result.value; };
const shot = async n => writeFileSync(join(out, `web_${n}.jpg`), Buffer.from((await js(`new Promise(r=>requestAnimationFrame(()=>r(document.getElementById('canvas').toDataURL('image/jpeg',0.9))))`)).split(',')[1], 'base64'));
// ganze Seite samt Überlagerungen, kann bei laufendem Spiel hängen
const full = async n => { const r = await Promise.race([send('Page.captureScreenshot'), wait(5000)]); if (r) writeFileSync(join(out, `web_${n}.jpg`), Buffer.from(r.data, 'base64')); else console.log('       kein Foto von ' + n); };
const touch = (type, pts) => send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([i, x, y]) => ({ id: i, x, y })) });
const tap = async (x, y) => { await touch('touchStart', [[1, x, y]]); await wait(90); await touch('touchEnd', []); await wait(400); };
const size = (width, height) => send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 3, mobile: true });
const started = async () => { for (let i = 0; i < 120; i++) { if (await js('!document.getElementById("start") && !!window.miInsets').catch(() => false)) return true; await wait(500); } return false; };
const fps = s => js(`new Promise(d=>{let n=0,t0=performance.now(),l=t0,w=0;const f=t=>{n++;w=Math.max(w,t-l);l=t;t-t0<${s * 1000}?requestAnimationFrame(f):d(Math.round(n/${s})+' Bilder/s, längstes '+Math.round(w)+' ms')};requestAnimationFrame(f)})`);
const playing = async () => { const t = Date.now(); while (Date.now() - t < 60000) { const r = await Promise.race([js('new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>r(1))))'), wait(60000)]); if (r) return Date.now() - t; } };
const save = () => js('localStorage.getItem("moneyinc:user://save.json")').then(t => t && JSON.parse(t));
try {
  let page;
  for (let i = 0; i < 40 && !page; i++) { await wait(250); page = await fetch(`http://127.0.0.1:${port}/json`).then(r => r.json()).then(l => l.find(t => t.type === 'page')).catch(() => null); }
  ws = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise(r => ws.onopen = r);
  ws.onmessage = m => { const d = JSON.parse(m.data);
    if (d.id) { const w = open.get(d.id); open.delete(d.id); d.error ? w.no(new Error(d.error.message)) : w.ok(d.result); }
    else if (d.method === 'Runtime.consoleAPICalled' && String(d.params.args[0]?.value).startsWith('ZEIT')) console.log('       ' + d.params.args[0].value);
    else if (d.method === 'Runtime.consoleAPICalled' && ['error', 'warning'].includes(d.params.type)) log.push(d.params.args.map(a => a.value ?? a.description).join(' '));
    else if (d.method === 'Runtime.exceptionThrown') log.push(d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text); };
  for (const d of ['Page', 'Runtime', 'Network']) await send(d + '.enable');
  await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  await size(412, 892);
  if (ios) await send('Emulation.setUserAgentOverride', { userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1' });
  else await send('Emulation.setUserAgentOverride', { userAgent: 'Mozilla/5.0 (Linux; Android 16; Pixel 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36' });
  // Safari kennt die Abfrage nicht; sonst nur festhalten, dass sie käme
  await send('Page.addScriptToEvaluateOnNewDocument', { source: ios ? 'addEventListener("beforeinstallprompt", e => e.stopImmediatePropagation())' : 'BeforeInstallPromptEvent.prototype.prompt = function () { window.miAsked = true; return Promise.resolve(); }' });
  // Kosten je Bild: Rechenzeit, Grafikaufrufe und Uploads mitzählen
  if (opt.includes('--messen')) await send('Page.addScriptToEvaluateOnNewDocument', { source: `(() => {
    const m = window.miMess = { n: 0, ms: [], gap: [], calls: {}, bytes: 0, last: 0 };
    const G = WebGL2RenderingContext.prototype;
    for (const k of Object.getOwnPropertyNames(G)) { const d = Object.getOwnPropertyDescriptor(G, k); if (typeof d.value !== 'function') continue; const f = d.value;
      G[k] = function (...a) { m.calls[k] = (m.calls[k] || 0) + 1; if (k === 'bufferData' || k === 'bufferSubData') { const b = k === 'bufferData' ? a[1] : a[2]; m.bytes += typeof b === 'number' ? 0 : (a[4] ? a[4] * (b.BYTES_PER_ELEMENT || 1) : b?.byteLength || 0); } return f.apply(this, a); }; }
    const r = window.requestAnimationFrame.bind(window);
    window.requestAnimationFrame = cb => r(t => { const a = performance.now(), before = m.calls.drawElementsInstanced; cb(t); if (m.calls.drawElementsInstanced === before) return; m.n++; m.ms.push(performance.now() - a); if (m.last) m.gap.push(a - m.last); m.last = a; });
    window.miReport = () => { const s = a => a.sort((x, y) => x - y), q = (a, p) => +(s(a)[Math.floor(a.length * p)] || 0).toFixed(1); const o = Object.entries(m.calls).map(([k, v]) => [k, +(v / m.n).toFixed(1)]).filter(e => e[1] >= 1).sort((a, b) => b[1] - a[1]).slice(0, 26);
      const out = { bilder: m.n, rechnen: [q(m.ms, .5), q(m.ms, .95), q(m.ms, .999)], abstand: [q(m.gap, .05), q(m.gap, .5), q(m.gap, .95), q(m.gap, .999)], kB: +(m.bytes / m.n / 1024).toFixed(1), aufrufe: Object.fromEntries(o) };
      m.n = 0; m.ms = []; m.gap = []; m.calls = {}; m.bytes = 0; m.last = 0; return JSON.stringify(out); }; })()` });
  if (stand) await send('Page.addScriptToEvaluateOnNewDocument', { source: 'localStorage.setItem("moneyinc:user://save.json",' + JSON.stringify(readFileSync(stand, 'utf8')) + ')' });
  let t = Date.now();
  await send('Page.navigate', { url });
  check(await started(), 'Spiel startet');
  console.log('       Grafik:', await js('(()=>{const g=document.createElement("canvas").getContext("webgl2");const e=g.getExtension("WEBGL_debug_renderer_info");return g.getParameter(e.UNMASKED_RENDERER_WEBGL)})()'), ' Ladezeit', Date.now() - t, 'ms');
  if (slow > 1) await send('Emulation.setCPUThrottlingRate', { rate: slow });
  await wait(1500); await shot('titel');
  check(await js('miCanInstall()'), 'Installieren wird angeboten');
  const graphic = () => js('localStorage.getItem("moneyinc:grafik")');
  await tap(300, 655); await wait(400);
  check(await graphic() === 'hoch', 'Grafik lässt sich auf Hoch stellen'); await shot('titel_hoch');
  if (!high) { await tap(300, 655); await wait(400); check(await graphic() === 'auto', 'und zurück auf Automatisch'); }
  await tap(110, 655); await wait(300);
  if (ios) {
    check(await js('document.getElementById("hilfe").classList.contains("an")'), 'Knopf „App installieren“ öffnet die Anleitung');
    await full('hilfe');
    await js('document.querySelector("#hilfe button").click()'); await wait(400);
  } else check(await js('window.miAsked === true'), 'Knopf „App installieren“ ruft die Abfrage des Browsers auf');
  await tap(150, 440);
  check(await js('document.getElementById("laden").classList.contains("an")').catch(() => false), 'Ladebildschirm erscheint');
  console.log('       Hof aufgebaut nach', await playing(), 'ms'); await wait(3000); await shot('start');
  check(await js('!document.getElementById("laden").classList.contains("an")'), 'Ladebildschirm verschwindet');
  const wide = await js('document.getElementById("canvas").width');
  check(wide === (high ? 1236 : 824), 'Bildbreite passt zur Grafikstufe: ' + wide);
  // im Kreis fahren und einsammeln
  await touch('touchStart', [[1, 200, 650]]);
  for (let i = 0; i < 90; i++) { const a = i / 7; await touch('touchMove', [[1, 200 + 60 * Math.cos(a), 650 + 60 * Math.sin(a)]]); await wait(100); if (i === 29 && opt.includes('--messen')) await js('miReport()'); if (i === 89 && opt.includes('--messen')) console.log('       je Bild:', await js('miReport()')); if (i === 30 && !opt.includes('--messen')) { console.log('       hochkant:', await fps(3)); await shot('fahrt'); } }
  await touch('touchEnd', []);
  await tap(377, 30); await wait(400); await shot('pause');
  await js('window.miHidden()');
  let s = await save();
  check(!!s, 'Spielstand liegt im Browser'); console.log('       gespeichert:', JSON.stringify(s).slice(0, 260));
  const before = await graphic();
  await tap(200, 372); check(await graphic() !== before, 'Pausenmenü schaltet die Grafik um');
  await wait(600); await tap(200, 372); check(await graphic() === before, 'und wieder zurück');
  await tap(200, 322); // Weiter
  await size(892, 412); await wait(1500);
  console.log('       quer:', await fps(3)); await shot('quer');
  check(await js('innerWidth>innerHeight && document.getElementById("canvas").width>document.getElementById("canvas").height'), 'Drehen passt das Bild an');
  if (high) {
    await send('Emulation.setDeviceMetricsOverride', { width: 2560, height: 1440, deviceScaleFactor: 1, mobile: false });
    await wait(2500); console.log('       großer Bildschirm:', await js('document.getElementById("canvas").width+"x"+document.getElementById("canvas").height'), await fps(3)); await shot('gross');
  }
  // fertig abgelegt? dann ohne Netz neu laden
  let ready = false;
  for (let i = 0; i < 60 && !ready; i++) { ready = await js('navigator.serviceWorker.getRegistration().then(r=>!!(r&&r.active))'); await wait(500); }
  check(ready, 'Offline-Speicher ist eingerichtet');
  await send('Network.emulateNetworkConditions', { offline: true, latency: 0, downloadThroughput: -1, uploadThroughput: -1 });
  await size(412, 892);
  await send('Page.reload'); await wait(1500);
  check(await started(), 'startet ohne Internet');
  await wait(1500); await shot('offline');
  check(!!(await save()), 'Spielstand übersteht das Neuladen');
  check(await graphic() === (high ? 'hoch' : 'auto'), 'Grafikstufe übersteht das Neuladen');
  const inst = await send('Page.getInstallabilityErrors');
  check(inst.installabilityErrors.length === 0, 'als App installierbar ' + JSON.stringify(inst.installabilityErrors));
  if (log.length) console.log('Konsole:\n' + [...new Set(log)].slice(0, 12).join('\n'));
} catch (e) { errors++; console.log('ABBRUCH', e); }
if (ws?.readyState === 1) await send('Browser.close').catch(() => {});
await wait(1200); p.kill();
try { rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 400 }); } catch { /* Chrome räumt noch auf */ }
console.log('fehler=' + errors);
process.exit(errors ? 1 : 0);
