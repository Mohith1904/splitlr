const { chromium } = require('playwright'), fs = require('fs'), dir = process.argv[2];
(async () => { const b = await chromium.launch(), p = await b.newPage(), out = {};
  for (const f of fs.readdirSync(dir)) { await p.setContent(fs.readFileSync(dir + '/' + f, 'utf8'));
    out[f.replace('.svg', '')] = await p.evaluate(() => [...document.querySelectorAll('svg *')].filter(e => e.getTotalLength).flatMap(e => { // every stroke as its own line of points, split where the pen is lifted
      const L = e.getTotalLength(), n = Math.max(2, Math.ceil(L / .35)), lines = [[]]; let last = null; for (let i = 0; i <= n; i++) { const q = e.getPointAtLength(L * i / n); if (last && Math.hypot(q.x - last.x, q.y - last.y) > .75) lines.push([]); lines.at(-1).push([+q.x.toFixed(3), +q.y.toFixed(3)]); last = q; } return lines.filter(l => l.length > 1); })); }
  fs.writeFileSync(process.argv[3], JSON.stringify(out)); console.log(Object.entries(out).map(([k, v]) => k + ':' + v.length).join(' ')); await b.close(); })();
