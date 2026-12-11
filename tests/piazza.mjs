// Fotografa la prova della piazza 3D: node tests/piazza.mjs build/web /tmp/piazza
import { createRequire } from 'module';
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PW || 'playwright');
import http from 'http';
import fs from 'fs';
import path from 'path';
const dir = path.resolve(process.argv[2] || 'build/web');
const out = path.resolve(process.argv[3] || '/tmp/piazza');
fs.mkdirSync(out, { recursive: true });
const tipi = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.css': 'text/css', '.ttf': 'font/ttf', '.webp': 'image/webp', '.json': 'application/json' };
const srv = http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p.endsWith('/')) p += 'index.html';
  const f = path.join(dir, p);
  if (!fs.existsSync(f)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': tipi[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
}).listen(8767);
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const LARG = Number(process.env.LARG || 1920), ALT = Number(process.env.ALT || 1080);
const p = await browser.newPage();
p.on('console', (m) => { if (/error|ERROR/.test(m.text())) console.log('console:', m.text().slice(0, 200)); });
await p.setViewportSize({ width: LARG, height: ALT });
await p.goto(`http://localhost:8767/index.html?rete=locale&auto=1&noschermo&muto=1&${process.env.PIAZZA || 'piazza3d'}${process.env.NP ? '&n=' + process.env.NP : ''}`);
await p.waitForTimeout(Number(process.env.ATTESA || 12000));
const N = Number(process.env.N || 14), PASSO = Number(process.env.PASSO || 3000);
for (let i = 0; i < N; i++) {
  await p.screenshot({ path: `${out}/p${String(i).padStart(2, '0')}.jpg`, quality: 80 });
  await p.waitForTimeout(PASSO);
}
await browser.close();
srv.close();
