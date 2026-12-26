// look.js <out> <w,h[,dpr]> <shot> ... : pictures of the page. A shot is p[@lap][+seconds], e.g. 0@3.9  1+2.5  2.5
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path');
const root = path.join(__dirname, '../../landing'), T = { html: 'text/html', js: 'text/javascript', css: 'text/css', webp: 'image/webp', svg: 'image/svg+xml', woff2: 'font/woff2' };
const srv = http.createServer((q, r) => { const f = path.join(root, decodeURIComponent(q.url.split('?')[0]).replace(/\/$/, '/index.html')); fs.readFile(f, (e, d) => { if (e) { r.writeHead(404); r.end(); return; } r.writeHead(200, { 'content-type': T[f.split('.').pop()] || 'application/octet-stream' }); r.end(d); }); });
(async () => {
  const [out, size, ...shots] = process.argv.slice(2), [w, h, d] = size.split(',').map(Number); await new Promise(r => srv.listen(0, r)); const url = `http://127.0.0.1:${srv.address().port}/`;
  const b = await chromium.launch(), c = await b.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: d || 1, reducedMotion: process.env.STILL ? 'reduce' : 'no-preference', hasTouch: w < 600 }), pg = await c.newPage(), bad = [];
  pg.on('pageerror', e => bad.push('ERROR ' + (e.stack || e).slice(0, 400))); pg.on('console', m => { if (m.type() === 'error' || m.type() === 'warning') bad.push(m.text().slice(0, 300)); }); pg.on('requestfailed', q => bad.push('failed ' + q.url())); pg.on('response', r => { if (r.status() >= 400) bad.push(r.status() + ' ' + r.url()); });
  await pg.goto(url); await pg.waitForFunction(() => document.documentElement.classList.contains('ready')); await pg.waitForFunction(() => IMG.lying && IMG['dish-3'], { timeout: 20000 }).catch(() => bad.push('pictures late'));
  let i = 0; const files = [];
  for (const s of shots) {
    const m = s.match(/^([\d.]+)(?:@([\d.]+))?(?:\+([\d.]+))?(?:!(.*))?$/), p = +m[1], lap = m[2] ? +m[2] : null, secs = m[3] ? +m[3] : .5;
    await pg.evaluate(([p, lap, secs]) => { Stage.stop(); Stage.p = p; if (lap !== null) { Stage.lap = Math.max(0, lap - secs); } const dt = 1 / 30, n = Math.round(secs * 30); for (let i = 0; i < n; i++) { Stage.T += dt; Stage.tick(dt); if (i % 4 === 0) Stage.paint(); Pages.tick(p, Stage.T, Stage.lap, dt); } Stage.paint(); }, [p, lap, secs]);
    if (m[4]) { await pg.evaluate(m[4]); await pg.evaluate(() => { const dt = 1 / 30; for (let i = 0; i < 45; i++) { Stage.T += dt; Stage.tick(dt); if (i % 4 === 0) Stage.paint(); Pages.tick(Stage.p, Stage.T, Stage.lap, dt); } Stage.paint(); }); }
    await pg.waitForTimeout(1000); const f = path.join(__dirname, 's', `${out}-${i++}.png`); await pg.screenshot({ path: f }); files.push(f);
  }
  console.log([...new Set(bad)].join('\n') || 'no errors'); await b.close(); srv.close();
  const cols = +(process.env.COLS || (w > h ? 2 : 4)); require('child_process').execFileSync('montage', [...files, '-geometry', `${process.env.G || (w > h ? 960 : 390)}x+8+8`, '-tile', `${cols}x`, '-background', '#888', path.join(__dirname, 's', out + '.png')]);
})();
