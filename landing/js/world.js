// The world is one giant coin. Five friends go once around it, a bill at every stop, and at home everybody is even. Then again.
// Everything here is worked out from `t`, the seconds since the lap began. Only the threads have a life of their own.
const World = (() => {
  const R = 1500, U = 70, HOP = .5, LAG = .07, LAP = 55; // R: the coin, U: one unit of a toy, both in "world" pixels
  const WHO = ['Dev', 'Priya', 'You', 'Meena', 'Ravi'], STAND = { Dev: -190, Priya: -98, You: -4, Meena: 88, Ravi: 180 };

  // ---- when, and how far the coin has turned
  const TURN = [[0, 0], [.7, 0], [2.1, 21], [2.6, 22.5], [6.5, 62], [7.0, 64], [8.3, 84], [8.9, 85.5], [9.8, 89], [13.0, 104], [16.4, 131], [16.9, 132], [17.7, 142], [20.9, 146], [22.7, 183], [26.3, 187], [27.9, 222], [28.5, 224], [32.4, 262], [33.0, 264], [34.4, 282], [38.3, 286], [40.6, 360], [49.4, 360], [54.2, 720], [LAP, 720]];
  const slope = k => { const p = TURN[Math.max(0, k - 1)], c = TURN[k], n = TURN[Math.min(TURN.length - 1, k + 1)], d0 = (c[1] - p[1]) / Math.max(1e-6, c[0] - p[0]), d1 = (n[1] - c[1]) / Math.max(1e-6, n[0] - c[0]); return d0 * d1 <= 0 ? 0 : 2 * d0 * d1 / (d0 + d1); };
  const wheel = t => { let i = 0; while (i < TURN.length - 2 && t > TURN[i + 1][0]) i++; const [a, x] = TURN[i], [b, y] = TURN[i + 1], h = b - a, u = inv(a, b, t), u2 = u * u, u3 = u2 * u; return (2 * u3 - 3 * u2 + 1) * x + (u3 - 2 * u2 + u) * h * slope(i) + (-2 * u3 + 3 * u2) * y + (u3 - u2) * h * slope(i + 1); };
  const SKY = [[0, '#EFE3D6', '#F7D8BB'], [3, '#E4E9E6', '#F4E3CC'], [9.5, '#CFE0E4', '#EDF1EC'], [18.5, '#D9E8E2', '#F4EEDC'], [24, '#EEE6CF', '#F8DDAE'], [29.5, '#F0C595', '#F2A673'], [32.6, '#6B4A4A', '#C97650'], [34.6, '#1F1A22', '#4B302E'], [38, '#241D1E', '#5A3B30'], [40.8, '#54453A', '#54453A'], [48.6, '#54453A', '#54453A'], [51.6, '#E9CDB2', '#F2C7A0'], [LAP, '#EFE3D6', '#F7D8BB']];
  const FAR = [[0, '#EBCDB0'], [3, '#E3D6C1'], [9.5, '#C6D6D2'], [18.5, '#CBDCC9'], [24, '#E6CF9E'], [29.5, '#DB8F62'], [32.6, '#7D4C42'], [34.6, '#33262A'], [39, '#46342D'], [40.8, '#54453A'], [50, '#54453A'], [LAP, '#EBCDB0']];
  const nightAt = t => at(32.4, 34.4, t) * (1 - at(39, 40.8, t));
  const wideAt = t => at(12.7, 13.9, t, io3) * (1 - at(15.5, 16.7, t, io3)) + at(48.7, 49.9, t, io3) * (1 - at(53.6, 54.9, t, io3));
  const orbitAt = t => TAU * at(13.2, 16.1, t, u => mix(u, io(u), .7)) % TAU; // the plane goes all the way round

  // what stands on the coin: [where, picture, size, in front of the friends]
  const THINGS = [[15.2, 'flat', .92], [-11.4, 'sign', 1], [3.4, 'bags', .92], [-16.4, 'palm2', .9], [29.5, 'stall', 1], [38, 'palm2', .9], [47, 'tower', .98], [69, 'sign', .9], [112, 'palm2', 1], [120, 'rocks', 1, 1], [127.5, 'palm1', 1.05], [139.8, 'hut', 1.12], [152, 'palm1', 1], [156, 'palm2', .92], [161, 'rocks', .9, 1], [171.5, 'palm2', 1], [193, 'stall', .95], [197.8, 'palm1', 1.02], [213, 'tower', 1.05], [219, 'rocks', 1, 1], [268, 'rocks', 1, 1], [271, 'palm1', 1], [277.4, 'tent', 1.1], [286, 'lights', 1.02], [293.5, 'palm2', 1], [299, 'palm1', .95], [306, 'rocks', 1, 1], [318, 'tower', .95], [331, 'stall', 1], [338, 'palm1', .9]];
  const STOPS = [[0, 'HOME'], [40, 'CAB'], [97, 'FLIGHT'], [143.5, 'HUT'], [185, 'LUNCH'], [240, 'BOAT'], [284, 'CAMP']];

  // ---- the rides. They wait on the coin, stay under the friends for a while, and are left behind. Seats in units.
  const RIDES = {
    cab: { pic: 'cab0', from: 2.15, to: 7.2, home: 22.5, size: .86, seats: { Ravi: [-1.45, 1.02], Dev: [-.56, 1.06], Priya: [.32, 1.02], Meena: [-1.02, .66], You: [.62, .66] }, front: ['Meena', 'You'] },
    plane: { pic: 'plane0', from: 8.4, to: 17.2, home: 93, size: .80, seats: { Dev: [-1.86, 1.70], Priya: [-.98, 1.72], You: [-.10, 1.74], Meena: [.78, 1.72], Ravi: [1.62, 1.66] }, front: [] },
    boat: { pic: 'boat0', from: 27.95, to: 33.2, home: 242, size: .82, seats: { Priya: [-1.75, .58], Meena: [-1.02, .40], Ravi: [.62, .58], You: [1.12, .40], Dev: [1.70, .62] }, front: ['Meena', 'You'] },
  };
  const lift = t => at(9.5, 10.5, t) * (1 - at(15.4, 16.35, t)) * mix(230, 720, wideAt(t));
  const tiltOf = (key, t, T) => key === 'cab' ? Math.sin(T * 9) * .006 : key === 'plane' ? -.17 * hump(9.35, 10.6, t) + .11 * hump(15.4, 16.5, t) : Math.sin(T * 1.7 + .6) * .025;
  const rideAt = (r, t) => (t < r.from ? wheel(r.from) - wheel(t) : t > r.to ? wheel(r.to) - wheel(t) : 0) * RAD;

  // ---- where everybody is: on foot, in a ride, behind the table, round the fire, on the seat
  const TABLE = { Dev: -178, Priya: -92, You: -4, Meena: 84, Ravi: 172 }, FIRE = { Dev: 118, Priya: -128, Ravi: 214, Meena: -222, You: 24 }, SEAT = { Dev: [-150, 62], Priya: [-78, 74], You: [0, 78], Meena: [78, 74], Ravi: [150, 62] };
  const PLACES = [[0, 'foot'], [2.2, 'cab'], [6.5, 'foot'], [8.4, 'plane'], [16.4, 'foot'], [22.7, 'table'], [26.3, 'foot'], [28, 'boat'], [32.5, 'foot'], [34.5, 'fire'], [38.2, 'foot'], [40.8, 'seat'], [48.6, 'foot']];
  function place(n, kind, t, T, chunk = 1, still = false) { // x along the edge, y above it
    const r = RIDES[kind];
    if (r) {
      const [a, b] = r.seats[n], tl = still ? (kind === 'plane' ? Math.sin(T * 1.3) * .03 : tiltOf(kind, 0, T)) : tiltOf(kind, t, T), c = Math.cos(tl), s = Math.sin(tl), x = a * U * chunk, y = b * U * chunk;
      const base = still ? 0 : rideAt(r, t) * R + (kind === 'plane' ? orbitAt(t) * R : 0), up = kind === 'plane' ? (still ? 60 + Math.sin(T * 1.7) * 10 : lift(t)) : kind === 'boat' ? Math.sin(T * 1.7) * 7 - 44 : 0;
      return { x: base + x * c + y * s, y: up + y * c - x * s, size: r.size * chunk, ride: kind, front: r.front.includes(n) };
    }
    if (kind === 'table') return { x: TABLE[n], y: 6, size: .96 * chunk, behind: true };
    if (kind === 'fire') return { x: FIRE[n], y: 0, size: chunk, behind: n === 'You' || n === 'Dev' };
    if (kind === 'seat') return { x: SEAT[n][0], y: SEAT[n][1], size: 1 };
    return { x: STAND[n] * chunk, y: 0, size: chunk };
  }
  const cheer = {}; // somebody was tapped, or has just paid: a little jump
  function hopped(a, b, e, high = 120) { // from one place to the next, in an arc
    const q = { ...b }, h = Math.sin(Math.PI * e);
    q.x = mix(a.x, b.x, e); q.y = mix(a.y, b.y, e) + high * 4 * e * (1 - e); q.size = mix(a.size, b.size, e);
    q.turn = clamp((b.x - a.x) / 900, -.5, .5) * h; q.sy = 1 + .09 * h; q.sx = 1 - .05 * h;
    q.behind = e > .5 ? b.behind : a.behind; q.ride = e > .72 ? b.ride : e < .28 ? a.ride : null; q.air = 1;
    return q;
  }
  const settle = (q, u) => { if (u < 1) { const w = Math.sin(u * Math.PI * 2.2) * (1 - u) * .16; q.sy -= w; q.sx += w * .6; } return q; };
  function travel(n, t, T, speed, chunk) {
    const i = WHO.indexOf(n); let k = PLACES.length - 1; while (k > 0 && t < PLACES[k][0] + i * LAG) k--;
    const t0 = PLACES[k][0] + i * LAG, e = k ? inv(t0, t0 + HOP, t) : 1, b = place(n, PLACES[k][1], t, T, chunk);
    if (e < 1) return { n, ...hopped(place(n, PLACES[k - 1][1], t, T, chunk), b, e) };
    const q = settle({ n, ...b, sx: 1, sy: 1, turn: 0 }, k ? inv(t0 + HOP, t0 + HOP + .3, t) : 1);
    if (PLACES[k][1] === 'foot') { const w = clamp(Math.abs(speed) / 9), ph = wheel(t) * mix(.62, .34, clamp((Math.abs(speed) - 22) / 40)) + i * 1.9, h = Math.abs(Math.sin(ph)); q.y += h * 17 * w * chunk; q.turn += Math.sin(ph) * .07 * w; q.sy += (h - .35) * .05 * w; q.walk = w; }
    const br = Math.sin(T * 2.1 + i * 1.7) * .012; q.sy += br; q.sx -= br * .6;
    if (b.ride) q.y += Math.sin(T * 7 + i * 2) * 1.6;
    return q;
  }

  // ---- six bills a lap. Who pays changes from lap to lap; the sums are worked out, not written down.
  const BASE = [{ t: 3.3, by: 'Ravi', cost: 860, what: 'Cab', pic: 'cab' }, { t: 9.75, by: 'Meena', cost: 17200, what: 'Flight', pic: 'takeoff' }, { t: 17.75, by: 'You', cost: 12000, what: 'Hut', pic: 'hut' }, { t: 23.3, by: 'Priya', cost: 2640, what: 'Lunch', pic: 'curry' }, { t: 29.3, by: 'Dev', cost: 3000, what: 'Boat', pic: 'sailboat' }, { t: 35.1, by: 'Ravi', cost: 1800, what: 'Camp', pic: 'tent' }];
  const CASTS = [{}, { Ravi: 'You', You: 'Dev', Dev: 'Ravi' }, { Ravi: 'Priya', Priya: 'Meena', Meena: 'You', You: 'Ravi' }];
  const CUT = .85, FLY = .45, HOLD = 2.95; // after the ticket pops up: cut, shares land, all gone
  const MESS = 42.6, PAID = i => 45 + i * .42, EVEN = 46.5;
  let lap = -1, bills = [], ropes = [], pays = [];
  const WOOL = ['#E2693F', '#F1E6D7', '#5FA97C', '#C9AE93', '#E3A83B', '#7FA9A6', '#D59483', '#F1E6D7', '#E2693F', '#5FA97C'];
  function deal(n) { // a new lap: the same trip, other friends pay
    if (n === lap) return; lap = n; const c = CASTS[((n % 3) + 3) % 3];
    bills = BASE.map(b => ({ ...b, by: c[b.by] || b.by })); pays = fewest(balances(bills)); ropes = []; const seen = new Set();
    for (const b of bills) for (const o of CREW) { const k = [o, b.by].sort().join(); if (o !== b.by && !seen.has(k)) { seen.add(k); ropes.push({ a: o, b: b.by, s: b.t + CUT + FLY + (ropes.length % 4) * .09, c: WOOL[ropes.length % WOOL.length], pts: null, keep: pays.findIndex(p => (p.from === o && p.to === b.by) || (p.to === o && p.from === b.by)) }); } }
    let away = 0; ropes.forEach(r => { r.go = r.keep < 0 ? MESS + away++ * .19 : 0; });
  }
  const debts = t => ropes.filter(r => t > r.s + .1 && !(r.go && t > r.go + .1) && !(r.keep >= 0 && t > PAID(r.keep) + .3)).length;

  // ---- drawing, in the coin's own measure: its middle at 0,0, the friends at the top
  let W = 0, H = 0, k = 1, tall = false, stone = null, whole = null, wv = 0, sway = 0, mouse = { x: 1e5, y: 1e5 }, view = { cx: 0, cy: 0, K: 1, zoom: 1, wide: 0 };
  const onCoin = (th, h, f) => on(() => { g.rotate(th); g.translate(0, -R - h); f(); });
  const disc = r => { g.beginPath(); g.arc(0, 0, r, 0, TAU); };
  function ring(t, mid, r, size) { // words cut into the stone, letter by letter along the edge
    g.font = `600 ${size}px ${WIDE}`; g.textAlign = 'center'; g.textBaseline = 'alphabetic'; let w = 0; const cw = [...t].map(c => { const q = g.measureText(c).width * 1.08; w += q; return q; }); let a = mid - w / r / 2;
    [...t].forEach((c, i) => { on(() => { g.rotate(a + cw[i] / r / 2); g.translate(0, -r); g.fillStyle = 'rgba(255,252,246,.95)'; g.fillText(c, 0, 1.8); g.fillStyle = 'rgba(92,70,52,.34)'; g.fillText(c, 0, -1.4); g.fillStyle = '#CDBEAC'; g.fillText(c, 0, 0); }); a += cw[i] / r; });
  }
  function coin(turn, zoom, simple) { // a ribbed edge to travel on, a rim, words in the stone
    if (simple && whole) { on(() => { g.rotate(-turn); const m = g.getTransform(); g.drawImage(Math.hypot(m.a, m.b) * R * 2 < 900 ? smaller : whole, -R, -R, R * 2, R * 2); }); return; }
    on(() => { g.rotate(-turn); disc(R); g.fillStyle = '#E4D9CB'; g.fill(); if (stone) { g.clip(); g.scale(.5, .5); g.fillStyle = stone; g.globalAlpha *= .9; g.fillRect(-R * 2, -R * 2, R * 4, R * 4); } });
    on(() => { const q = g.createRadialGradient(0, 0, R - 74, 0, 0, R); q.addColorStop(0, 'rgba(90,66,48,.42)'); q.addColorStop(.10, 'rgba(255,250,242,0)'); q.addColorStop(.16, 'rgba(255,250,242,.55)'); q.addColorStop(.8, 'rgba(255,250,242,.35)'); q.addColorStop(1, 'rgba(255,255,255,.9)'); g.beginPath(); g.arc(0, 0, R, 0, TAU); g.arc(0, 0, R - 74, 0, TAU, true); g.fillStyle = q; g.fill(); });
    const a0 = simple ? -Math.PI : -W / k / zoom / R / 2 - .12, a1 = -a0, step = 1.5 * RAD, off = ((-turn % step) + step) % step; g.lineWidth = 5; g.strokeStyle = 'rgba(96,72,54,.26)'; g.lineCap = 'round'; g.beginPath();
    for (let a = Math.floor(a0 / step) * step + off; a < a1; a += step) { const x = Math.sin(a), y = -Math.cos(a); g.moveTo(x * (R - 14), y * (R - 14)); g.lineTo(x * (R - 56), y * (R - 56)); } g.stroke();
    for (const [r, w] of [[R - 74, 7], [R - 168, 8]]) { g.lineWidth = w; g.strokeStyle = 'rgba(96,72,54,.22)'; disc(r); g.stroke(); g.lineWidth = w * .6; g.strokeStyle = 'rgba(255,252,246,.75)'; disc(r - w * .9); g.stroke(); }
    for (const [d, t] of STOPS) { const q = wrap(d * RAD - turn); if (simple || Math.abs(q) < .8) ring(t, q, R - 142, 50); }
    for (const d of [20, 70, 122, 164, 212, 262, 322]) { const q = wrap(d * RAD - turn); if (simple || Math.abs(q) < .8) onCoin(q, -122, () => { g.fillStyle = 'rgba(92,70,52,.30)'; g.beginPath(); g.arc(0, 0, 8, 0, TAU); g.fill(); }); }
    if (simple) on(() => { g.rotate(-turn); g.font = `600 1300px ${WIDE}`; g.textAlign = 'center'; g.textBaseline = 'middle'; const y = 60; g.fillStyle = 'rgba(255,252,246,.95)'; g.fillText('₹', 0, y + 14); g.fillStyle = 'rgba(92,70,52,.36)'; g.fillText('₹', 0, y - 12); g.fillStyle = '#D2C4B3'; g.fillText('₹', 0, y); });
  }
  // the whole coin is painted once, in two sizes, and then only turned
  let smaller = null; const keepAs = (c, f) => { f(c); if (self.createImageBitmap) createImageBitmap(c).then(f); };
  function bake() { const keep = g, paper = n => { const c = document.createElement('canvas'); c.width = c.height = n; g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; return c; }; whole = smaller = null; const c = paper(2048); g.translate(1024, 1024); g.scale(1022 / R, 1022 / R); coin(0, .3, true); const d = paper(800); g.drawImage(c, 0, 0, 800, 800); g = keep; keepAs(c, v => { whole = v; }); keepAs(d, v => { smaller = v; }); }
  const hills = (turn, col) => on(() => { g.rotate(-turn * .55); g.fillStyle = col; g.beginPath(); for (let i = 0; i <= 360; i++) { const a = i * RAD, h = R + 66 + 34 * Math.sin(i * .26) + 22 * Math.sin(i * .61 + 1) + 15 * Math.sin(i * 1.13 + 2); g.lineTo(Math.sin(a) * h, -Math.cos(a) * h); } g.fill(); });
  const glow = (th, h, r, col, a) => { if (a <= 0) return; onCoin(th, h, () => { const q = g.createRadialGradient(0, 0, 0, 0, 0, r); q.addColorStop(0, `rgba(${col},${a})`); q.addColorStop(.4, `rgba(${col},${a * .35})`); q.addColorStop(1, `rgba(${col},0)`); g.fillStyle = q; g.fillRect(-r, -r, r * 2, r * 2); }); };
  const CLOUDS = [[-520, 470, .95, .16, 'cloud3'], [240, 560, .8, .12, 'cloud1'], [900, 420, 1.05, .2, 'cloud2'], [1500, 520, .9, .15, 'cloud3'], [2100, 610, .7, .1, 'cloud1'], [2700, 400, 1.1, .22, 'cloud2']];
  const WAVE = { wave1: 1.5, wave2: 1.25, wave3: 1 }; // how long one wave is, in units
  function sea(n, base, drift, z, up, turn, T, v, deep) { // from edge to edge of the window, and with `deep` down to its bottom
    const im = IMG[n], m = PICTURES[n]; if (up <= 0 || !im) return;
    const u = U * z, one = WAVE[n] * u, units = Math.floor(11 / WAVE[n]) * WAVE[n], k1 = u / PPU, y = -R + base + mix(330, 0, up) + Math.sin(T * 1.4 + drift * 5) * 4, left = -v.cx / v.K, right = (W - v.cx) / v.K, x0 = (((-turn * R * .8 * drift - T * 14 * drift) % one) + one) % one;
    if (deep) { g.fillStyle = '#33625F'; g.fillRect(left - 20, y + 28, right - left + 40, (deep - v.cy) / v.K - y); }
    // only whole waves are cut out of the picture, so that one piece goes on exactly where the last one ended
    for (let x = left - one + x0; x < right; x += units * u) g.drawImage(im, .45 * PPU, 0, units * PPU + 2, m[1], x, y - m[3] * k1, (units * PPU + 2) * k1, m[1] * k1);
  }

  // ---- threads: who owes whom. Little ropes that hang, swing and can be pushed about.
  function rope(r, pos, t, T) {
    const a = pos[r.a], b = pos[r.b]; if (!a || !b) return;
    const w = p => ({ x: p.x + Math.sin(p.turn) * 46, y: -p.y - (p.ride ? 52 : 34) * p.size }), A = w(a), B = w(b), n = 15, grow = inv(r.s, r.s + .3, t), gone = r.go ? inv(r.go, r.go + .25, t) : r.keep >= 0 ? inv(PAID(r.keep), PAID(r.keep) + .42, t) : 0;
    if (grow <= 0 || gone >= 1) { r.pts = null; return; }
    const d = Math.hypot(B.x - A.x, B.y - A.y), tight = r.keep >= 0 ? at(44, 44.7, t) : 0, L = (d * 1.10 + 120 * (1 - tight) * grow * (1 - .3 * sway)) * mix(1, .92, tight);
    if (!r.pts) r.pts = Array.from({ length: n }, (_, i) => { const u = i / (n - 1), x = mix(A.x, B.x, u), y = mix(A.y, B.y, u) - 60 * Math.sin(Math.PI * u); return { x, y, px: x, py: y }; });
    const P = r.pts, seg = L / (n - 1), wind = -clamp(wv, -40, 40) * .035;
    for (let q = 0; q < 2; q++) {
      for (let i = 1; i < n - 1; i++) { const p = P[i], vx = (p.x - p.px) * .955 + wind * (.6 + .4 * Math.sin(T * 9 + i)) * .5, vy = (p.y - p.py) * .955 + .34; p.px = p.x; p.py = p.y; p.x += clamp(vx, -30, 30); p.y += clamp(vy, -30, 30); const mx = mouse.x - p.x, my = mouse.y - p.y, md = Math.hypot(mx, my); if (md < 62) { p.x -= mx / md * (62 - md) * .3; p.y -= my / md * (62 - md) * .3; } const floor = p.x * p.x / 2 / R - 7; if (p.y > floor) { p.y = floor; p.px = mix(p.px, p.x, .5); } }
      for (let it = 0; it < 9; it++) { P[0].x = A.x; P[0].y = A.y; P[n - 1].x = B.x; P[n - 1].y = B.y; for (let i = 0; i < n - 1; i++) { const p = P[i], o = P[i + 1], dx = o.x - p.x, dy = o.y - p.y, l = Math.hypot(dx, dy) || 1, f = (l - seg) / l * (l > seg ? .5 : .12); if (i) { p.x += dx * f; p.y += dy * f; } if (i < n - 2) { o.x -= dx * f; o.y -= dy * f; } } }
    }
    r.from = gone * gone; r.to = grow; r.live = true;
  }
  function drawRope(r, t, T) {
    if (!r.live || !r.pts) return; r.live = false;
    const n = r.pts.length, ai = CREW.indexOf(r.a), bi = CREW.indexOf(r.b), curl = at(41.2, 42.2, t) * (1 - (r.keep >= 0 ? at(44, 44.7, t) : 0)) * 58, p = curl < 1 ? r.pts : r.pts.map((q, i) => { const u = Math.sin(Math.PI * i / (n - 1)), f = i * 1.35 * (ai % 2 ? 1 : -1) + ai * 2.1 + bi * 1.3 + Math.sin(T * .7 + bi) * .25; return { x: q.x + Math.cos(f) * curl * u, y: q.y - 34 * u * curl / 58 + Math.sin(f) * curl * .8 * u }; }), a = Math.floor(r.from * (n - 1)), b = Math.max(a + 1, Math.ceil(r.to * (n - 1)));
    yarn(p.slice(a, b + 1).map(q => ({ x: q.x, y: q.y - R })), r.c, 6.2);
  }

  // a coin that turns over on its way from one hand to another
  function money(x0, y0, x1, y1, e, h = 130) { if (e <= 0 || e >= 1) return; const x = mix(x0, x1, e), y = mix(y0, y1, e) + h * 4 * e * (1 - e); onCoin(x / R, y, () => { g.scale(Math.max(.12, Math.abs(Math.cos(e * 19))), 1); pic('sun', 0, 40, U * .42); }); }

  // the bill: it pops up over whoever paid, is cut along the slant of the logo, and everybody gets their share
  function ticket(b, u, heads, size, parts, who, hold = HOLD, roof = 0) { // heads: where the shares go, in the measure of the canvas now; roof: nothing goes higher
    if (u <= 0 || u >= hold) return;
    const e = at(0, .3, u, back), word = rupees(b.cost), fs = 27 * size, h = 52 * size, ic = 34 * size, w = textWidth(word, fs, { font: WIDE }) + ic + 44 * size, p = { x: clamp(heads[b.by].x, w / 2 + 10, Math.max(w / 2 + 10, W - w / 2 - 10)), y: heads[b.by].y }, y = Math.max(p.y - (roof ? 40 : 64) * size, roof + h * 1.05), c = inv(CUT, CUT + .16, u), apart = at(CUT + .06, CUT + .34, u, out3), fade = 1 - at(CUT + .16, CUT + .36, u);
    if (fade > 0) for (const s of c > 0 ? [-1, 1] : [0]) on(() => {
      g.translate(p.x, y); g.scale(e, e); g.rotate(Math.sin(u * 2) * .02); g.globalAlpha *= fade;
      if (s) { g.translate(s * Math.cos(LEAN) * 16 * size * apart, s * Math.sin(LEAN) * 16 * size * apart); const t = Math.tan(LEAN) * h; g.beginPath(); g.moveTo(t, -h * 1.5); g.lineTo(s * w, -h * 1.5); g.lineTo(s * w, h * .8); g.lineTo(-t, h * .8); g.closePath(); g.clip(); }
      g.shadowColor = 'rgba(40,24,14,.28)'; g.shadowBlur = 22 * size; g.shadowOffsetY = 8 * size; g.fillStyle = '#fff'; g.beginPath(); g.roundRect(-w / 2, -h, w, h, h / 2); g.moveTo(-9 * size, -1); g.lineTo(9 * size, -1); g.lineTo(0, 11 * size); g.fill(); g.shadowColor = 'transparent';
      if (IMG['b-' + b.pic]) g.drawImage(IMG['b-' + b.pic], -w / 2 + 12 * size, -h / 2 - ic / 2, ic, ic); say(word, w / 2 - 20 * size, -h * .32, fs, '#141213', { font: WIDE, align: 'right' });
    });
    if (c > 0 && c < 1) on(() => { g.translate(p.x, y - h / 2); g.rotate(LEAN); const L = h * 1.5; g.fillStyle = '#B4502F'; g.fillRect(-1.6 * size, mix(-L, L, clamp(c * 1.6 - .6)), 3.2 * size, L * 2 * (clamp(c * 1.6) - clamp(c * 1.6 - .6))); });
    who.forEach((n, i) => { const u0 = CUT + .1 + i * .045, q = heads[n]; if (!q || u < u0) return; const f = inv(u0, u0 + FLY, u), l = at(u0 + FLY, u0 + FLY + .22, u, back), z = u < u0 + FLY ? mix(.7, 1, f) : 1 + .12 * (1 - l), half = textWidth(rupees(parts[n]), 17 * size) / 2 + 13 * size, x = clamp(mix(p.x, q.x, io(f)), half + 4, W - half - 4), yy = Math.max(mix(y - 14 * size, q.y - 6 * size, io(f)) - 46 * size * 4 * f * (1 - f), roof + 32 * size); tag(rupees(parts[n]), x, yy, 17 * size, { e: z * at(u0, u0 + .1, u) * (1 - at(hold - .35, hold - .1, u)), rot: Math.sin(Math.PI * f) * (q.x - p.x) / 900 }); });
  }

  const pop = (n, x, y, z, e, o) => { if (e > 0) pic(n, x, y, z * e, o); };

  return { R, U, LAP, WHO, THINGS, RIDES, MESS, EVEN, PAID, CUT, FLY, HOLD, HOP, LAG, SKY, FAR, wheel, wideAt, orbitAt, nightAt, lift, tiltOf, rideAt, place, hopped, settle, travel, deal, debts, cheer, onCoin, coin, hills, glow, sea, rope, drawRope, money, ticket, pop, CLOUDS,
    get bills() { return bills; }, get pays() { return pays; }, get ropes() { return ropes; }, get whole() { return whole; }, get view() { return view; }, get wv() { return wv; }, set wv(v) { wv = v; sway = clamp(Math.abs(v) / 30); }, set mouse(v) { mouse = v; },
    size(w, h) { W = w; H = h; tall = h > w * .87; k = tall ? clamp(Math.min(w / 500, h / 1000), .60, 1.3) : clamp(Math.min(w / 1280, h / 760), .5, 1.7); return { k, tall }; },
    ready() { if (IMG.tile) stone = g.createPattern(IMG.tile, 'repeat'); bake(); } };
})();

// wool: a soft shadow, the thread, and its twist
function yarn(p, col, w) {
  const path = () => { g.beginPath(); g.moveTo(p[0].x, p[0].y); for (let i = 1; i < p.length - 1; i++) g.quadraticCurveTo(p[i].x, p[i].y, (p[i].x + p[i + 1].x) / 2, (p[i].y + p[i + 1].y) / 2); g.lineTo(p.at(-1).x, p.at(-1).y); };
  if (p.length < 2) return; g.lineCap = g.lineJoin = 'round'; path(); g.lineWidth = w * 1.2; g.strokeStyle = 'rgba(50,32,20,.20)'; on(() => { g.translate(w * .24, w * .65); g.stroke(); });
  g.lineWidth = w; g.strokeStyle = col; g.stroke(); g.lineWidth = w * .55; g.setLineDash([w * .55, w * .74]); g.strokeStyle = 'rgba(255,255,255,.26)'; g.stroke(); g.setLineDash([]);
}
