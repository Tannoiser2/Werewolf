// Prova completa nel browser: tavolo (Godot web) + telefoni, collegati con la rete "locale" (BroadcastChannel).
// node tests/browser.mjs [cartella build] [cartella foto] [mazzo classico|daybreak|misto] [telefoni] [finti] [secondi]
import { createRequire } from 'module';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PW || 'playwright');
import http from 'http';
import fs from 'fs';
import path from 'path';

const dir = path.resolve(process.argv[2] || 'build/web');
const out = path.resolve(process.argv[3] || '/tmp/prova_web');
const GIOCO = process.argv[4] || 'classico';
const NT = Number(process.argv[5] || 5);
const FINTI = Number(process.argv[6] || 0);
const DURATA = Number(process.argv[7] || 240) * 1000;
const LARG = Number(process.env.LARG || 1920), ALT = Number(process.env.ALT || 1080);
fs.mkdirSync(out, { recursive: true });
const tipi = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream',
  '.css': 'text/css', '.ttf': 'font/ttf', '.woff2': 'font/woff2', '.webp': 'image/webp', '.png': 'image/png' };
const srv = http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p.endsWith('/')) p += 'index.html';
  const f = path.join(dir, p);
  if (!fs.existsSync(f)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': tipi[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
}).listen(8765);

const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--autoplay-policy=no-user-gesture-required'] });
const ctx = await browser.newContext();
const errori = [];
const tv = await ctx.newPage();
await tv.setViewportSize({ width: LARG, height: ALT });
tv.setDefaultTimeout(180000);
const P = `${GIOCO}_${LARG}`;
async function foto_tv(n) { try { await tv.screenshot({ path: `${out}/${P}_tv_${n}.png`, timeout: 180000 }); } catch (e) { console.log('foto TV non riuscita', n); } }
tv.on('console', (m) => { if (m.type() === 'error') errori.push('TV: ' + m.text()); if (/DEBUG/.test(m.text())) console.log(m.text()); });
tv.on('pageerror', (e) => errori.push('TV pageerror: ' + e.message));
if (process.env.MENU) {
  await tv.goto('http://localhost:8765/index.html?rete=locale&noschermo');
  await tv.waitForTimeout(1500);
  await foto_tv('avvio');
  await tv.click('#apri');
  await tv.waitForTimeout(12000);
  await foto_tv('menu');
}
await tv.goto(`http://localhost:8765/index.html?rete=locale&auto=1&veloce&noschermo&mazzo=${GIOCO}&finti=${FINTI}&muto=1${process.env.EXTRA || ''}`);
let codice = '';
for (let i = 0; i < 240 && !codice; i++) {
  await tv.waitForTimeout(1000);
  codice = await tv.evaluate(() => window.FR?.codice?.() || '');
}
console.log('codice stanza', codice);
await tv.waitForTimeout(2500);
const nomi = ['Stefano', 'Lina', 'Gigi', 'Chiara', 'Marco', 'Anna', 'Piero', 'Sara', 'Tommaso', 'Elena'];
const tel = [];
for (let i = 0; i < NT; i++) {
  const p = await ctx.newPage();
  await p.setViewportSize(i === 1 ? { width: 360, height: 640 } : { width: 390, height: 844 });
  p.on('pageerror', (e) => errori.push(`tel${i} pageerror: ` + e.message));
  p.on('console', (m) => { if (m.type() === 'error') errori.push(`tel${i}: ` + m.text()); });
  await p.goto(`http://localhost:8765/telefono.html?s=${codice}&rete=locale`);
  try { await p.waitForSelector('#nome', { timeout: 60000 }); } catch (e) { await p.screenshot({ path: `${out}/${P}_tel${i}_errore.png` }); throw e; }
  if (i === 0) await p.screenshot({ path: `${out}/${P}_tel_nome.png` });
  await p.fill('#nome', nomi[i]);
  if (i < 4 && process.env.FACCE) { await p.setInputFiles('#scatto', `${process.env.FACCE}/f${i}.jpg`); await p.waitForTimeout(400); if (i === 0) await p.screenshot({ path: `${out}/${P}_tel_selfie.png` }); }
  await p.click('#entra');
  tel.push(p);
  await tv.waitForTimeout(700);
}
await tv.waitForTimeout(2500);
await foto_tv('sala');
await tel[0].screenshot({ path: `${out}/${P}_tel0_sala.png` });
await tel[1].screenshot({ path: `${out}/${P}_tel1_sala.png` });
await tv.waitForTimeout(Number(process.env.PRIMA || 0) * 1000);
await tel[0].click('[data-k="via"]');
const t0 = Date.now();
const visti = {};
const dichiarato = {};
let fine = false;
let scorre = 0;
while (Date.now() - t0 < DURATA && !fine) {
  for (let i = 0; i < tel.length; i++) {
    const p = tel[i];
    const st = await p.evaluate(() => {
      const scorre = document.documentElement.scrollHeight > window.innerHeight + 2 || document.documentElement.scrollWidth > window.innerWidth + 2;
      const d = document.querySelector('.domanda');
      return { ok: !!document.querySelector('[data-ok]'), titolo: d ? (d.querySelector('h2')?.textContent || '') : '', fine: !!document.querySelector('.fine'), scorre,
        fase: document.querySelector('.fase .t')?.textContent || '', dich: !!document.querySelector('[data-tab="dichiara"]:not([disabled])') };
    });
    if (st.scorre) { scorre++; if (!visti['scorre' + i]) { visti['scorre' + i] = 1; await p.screenshot({ path: `${out}/${P}_tel${i}_SCORRE.png` }); } }
    if (st.fine) { fine = true; continue; }
    if (st.ok) {
      if (!visti['visto' + (i % 2)]) { visti['visto' + (i % 2)] = 1; await p.screenshot({ path: `${out}/${P}_tel${i}_personaggio.png` }); await foto_tv('rivela'); }
      try { await p.click('[data-ok]', { timeout: 2000 }); } catch (e) { /* ok */ }
      continue;
    }
    if (st.titolo) {
      const chiave = st.titolo.replace(/[^A-Za-zàèéìòù]/g, '').slice(0, 14);
      try {
        const quanti = await p.evaluate(() => { const m = document.querySelector('#conferma')?.textContent.match(/\/ (\d+)/); return m ? Number(m[1]) : 1; });
        const chiavi = await p.evaluate(() => [...document.querySelectorAll('[data-s]:not([disabled])')].map((b) => b.dataset.s));
        const scelte = chiavi.sort(() => Math.random() - 0.5).slice(0, quanti);
        for (const k of scelte) await p.click(`[data-s="${k}"]`, { timeout: 2000 });
        if (!visti[chiave + (i % 2)]) { visti[chiave + (i % 2)] = 1; await p.screenshot({ path: `${out}/${P}_tel${i}_${chiave}.png` }); await foto_tv('dom_' + chiave); }
        await p.click('#conferma:not([disabled])', { timeout: 2000 });
      } catch (e) { /* cambiata */ }
      continue;
    }
    const fase = st.fase;
    if (!visti['fase_' + fase.split(' ')[0]]) { visti['fase_' + fase.split(' ')[0]] = 1; await foto_tv('fase_' + fase.replace(/\s+/g, '_')); await p.screenshot({ path: `${out}/${P}_tel${i}_fase_${fase.replace(/\s+/g, '_')}.png` }); }
    // di giorno: dichiara un ruolo con un'informazione, poi guarda il villaggio
    if (st.dich && !dichiarato[i]) {
      try {
        await p.click('[data-tab="dichiara"]', { timeout: 2000 });
        const ruoli = await p.evaluate(() => [...document.querySelectorAll('[data-ruolo]')].map((b) => b.dataset.ruolo).filter((x) => x !== '-'));
        await p.click(`[data-ruolo="${ruoli[Math.floor(Math.random() * ruoli.length)]}"]`, { timeout: 2000 });
        if (!visti.dich1) { visti.dich1 = 1; await p.screenshot({ path: `${out}/${P}_tel${i}_dichiara.png` }); }
        const CL = ['ultimate', 'lupus'].includes(GIOCO);
        await p.click(CL ? '[data-add="sospetto"]' : '[data-add="vista"]', { timeout: 2000 });
        const gg = await p.evaluate(() => [...document.querySelectorAll('[data-dg]')].map((b) => b.dataset.dg));
        await p.click(`[data-dg="${gg[0]}"]`, { timeout: 2000 });
        if (!CL) {
          const rr = await p.evaluate(() => [...document.querySelectorAll('[data-dr]')].map((b) => b.dataset.dr));
          await p.click(`[data-dr="${rr[0]}"]`, { timeout: 2000 });
        }
        if (!visti.dich2) { visti.dich2 = 1; await p.screenshot({ path: `${out}/${P}_tel${i}_bozza.png` }); }
        await p.click('#dinvia', { timeout: 2000 });
        dichiarato[i] = 1;
        if (!visti.annuncio) { visti.annuncio = 1; await tv.waitForTimeout(1200); await foto_tv('annuncio'); }
        await p.waitForTimeout(300);
        if (!visti.vill) { visti.vill = 1; await p.screenshot({ path: `${out}/${P}_tel${i}_villaggio.png` }); }
        if (!visti.tavolo2) { visti.tavolo2 = 1; await tv.waitForTimeout(6000); await foto_tv('tavolo'); }
      } catch (e) { console.log('dichiara', e.message.slice(0, 120)); }
    }
  }
  if (GIOCO === 'ultimate' && !visti['acc' + Math.floor((Date.now() - t0) / 40000)]) {
    for (const p of tel) {
      const ok = await p.evaluate(() => { document.querySelector('[data-tab="villaggio"]')?.click(); return !!document.querySelector('[data-accusa]'); });
      if (ok) {
        visti['acc' + Math.floor((Date.now() - t0) / 40000)] = 1;
        try { await p.click('[data-accusa]', { timeout: 1500 }); await p.click('[data-accusa][data-conferma="1"]', { timeout: 1500 }); } catch (e) { /* */ }
        if (!visti.accusa) { visti.accusa = 1; await p.screenshot({ path: `${out}/${P}_tel_accusa.png` }); await tv.waitForTimeout(1500); await foto_tv('accusa'); }
        break;
      }
    }
  }
  if (!visti.tv_voto) {
    const v = await tel[0].evaluate(() => document.querySelector('.fase .t')?.textContent || '');
    if (/voto/.test(v)) { visti.tv_voto = 1; await tv.waitForTimeout(1500); await foto_tv('voto'); }
  }
  if (process.env.OGNI) { const k = Math.floor((Date.now() - t0) / (1000 * Number(process.env.OGNI))); if (!visti['ogni' + k]) { visti['ogni' + k] = 1; await foto_tv('t' + String(k).padStart(3, '0')); } }
  await new Promise((r) => setTimeout(r, 200));
}
await tv.waitForTimeout(2500);
await foto_tv('fine');
for (let k = 0; k < Number(process.env.REPLAY || 0); k++) { await tv.waitForTimeout(4000); await foto_tv('replay' + String(k).padStart(2, '0')); }
await tel[0].screenshot({ path: `${out}/${P}_tel0_fine.png` });
console.log('schermate viste:', Object.keys(visti).join(', '));
console.log('partita finita:', fine, '- volte con pagina che scorre:', scorre);
console.log('errori:', errori.length ? errori.slice(0, 15).join('\n') : 'nessuno');
await browser.close();
srv.close();
process.exit(fine && !errori.length && !scorre ? 0 : 1);
