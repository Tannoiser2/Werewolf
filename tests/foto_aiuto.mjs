// Fotografa le pagine di aiuto della TV: node tests/foto_aiuto.mjs build/web /tmp/aiuto
import { createRequire } from 'module';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PW || 'playwright');
import http from 'http';
import fs from 'fs';
import path from 'path';
const dir = path.resolve(process.argv[2] || 'build/web');
const out = path.resolve(process.argv[3] || '/tmp/aiuto');
fs.mkdirSync(out, { recursive: true });
const tipi = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.css': 'text/css', '.ttf': 'font/ttf', '.webp': 'image/webp', '.json': 'application/json' };
const srv = http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p.endsWith('/')) p += 'index.html';
  const f = path.join(dir, p);
  if (!fs.existsSync(f)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': tipi[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
}).listen(8766);
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const LARG = Number(process.env.LARG || 1920), ALT = Number(process.env.ALT || 1080);
for (const [sez, pag] of [['tutorial', 0], ['tutorial', 4], ['regole', 0], ['ruoli', 0], ['notte', 0], ['artefatti', 0]]) {
  const p = await browser.newPage();
  await p.setViewportSize({ width: LARG, height: ALT });
  await p.goto(`http://localhost:8766/index.html?rete=locale&auto=1&noschermo&muto=1&aiuto=${sez}&pag=${pag}${process.env.MAZZO ? "&mazzo=" + process.env.MAZZO : ""}`);
  await p.waitForTimeout(14000);
  await p.screenshot({ path: `${out}/${sez}_${pag}_${LARG}.png` });
  await p.close();
}
const t = await browser.newPage();
await t.setViewportSize({ width: 390, height: 844 });
await browser.close();
srv.close();
