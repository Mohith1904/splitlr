// The conductor. One canvas lies behind all pages; `p` says where the visitor is (2.4 is on the way from the third page to the fourth).
// Every page tells where the coin lies and where the friends stand, and on the way they hop from one to the next.
const Stage = (() => {
  const cv = document.getElementById('stage'), box = document.getElementById('pages');
  const TRIP = 0, TYPE = 1, CUT = 2, SCAN = 3, DEBTS = 4, PAY = 5, YOURS = 6, SMALL = 7, END = 8;
  const SKIES = { 1: ['#CFE1E2', '#F1ECDD'], 2: ['#66544A', '#46382F'], 3: ['#F3D6A2', '#EBBE78'], 4: ['#34655F', '#234543'], 5: ['#F4EADD', '#E4CFB6'], 7: ['#F1E7DB', '#E5CFB4'], 8: ['#54453A', '#54453A'] };
  const NIGHT = ['#1F1A22', '#4B302E'], DAWN = ['#CFE0E0', '#F9DDB8'];
  let W = 0, H = 0, D = 1, k = 1, tall = false, T = 0, p = 0, last = 0, raf = 0, boot = 0, lap = 0, laps = 0, playing = true, sharp = 1, slow = [], still = false, mouse = { x: 1e5, y: 1e5 }, friendsNow = {}, tapped = {}, treat = null;

  const page = f => on(() => { g.setTransform(D, 0, 0, D, 0, 0); f(); });
  const pair = (a, b, e) => [blend(a[0], b[0], e), blend(a[1], b[1], e)];
  const fillSky = c => { const s = g.createLinearGradient(0, 0, 0, H * .95); s.addColorStop(0, c[0]); s.addColorStop(1, c[1]); g.fillStyle = s; g.fillRect(0, 0, W, H); };

  // ---- where things are on each page
  const top = () => H * (tall ? H < 700 ? .755 : .735 : .775);
  const mid = () => W * (tall ? .5 : .60);
  function tripView(t) {
    const o = World.wideAt(t), near = 1 + .14 * at(40.8, 42.2, t) * (1 - at(48.2, 48.9, t)), size = tall ? Math.min(W * .27, H * .15) : Math.min(H * .235, W * .165), zoom = Math.exp(mix(Math.log(near), Math.log(size / World.R / k), o)), K = k * zoom, lift = World.lift(t);
    const close = top() + lift * 1.02 * k * (1 - o) + (tall ? 46 * k * at(8.6, 9.6, t) * (1 - at(16.2, 17, t)) : 0), far = H * (tall ? .69 : .57) - size;
    return { o, zoom, K, cx: mix(mid(), W * (tall ? .5 : .67), o), cy: mix(close, far, o) + World.R * K, chunk: 1 + 1.15 * o, turn: World.wheel(t) * RAD };
  }
  const table = { // the lying coin, page by page
    2: () => tall ? { x: W * .5, y: H * .70, r: Math.min(W * .40, H * .23) } : { x: W * .69, y: H * .60, r: Math.min(W * .245, H * .42) },
    3: () => tall ? { x: W * .5, y: H * .88, r: Math.min(W * .35, H * .178) } : { x: W * .81, y: H * .66, r: Math.min(W * .158, H * .30) },
    4: () => tall ? { x: W * .5, y: H * .66, r: Math.min(W * .40, H * .23) } : { x: W * .69, y: H * .60, r: Math.min(W * .245, H * .42) },
    5: () => tall ? { x: W * .135, y: H * .885, r: Math.min(70, W * .145) } : { x: W * .51, y: H * .80, r: Math.min(150, W * .10, H * .17) },
  };
  const other = () => tall ? { x: W * .865, y: H * .885, r: Math.min(70, W * .145) } : { x: W * .865, y: H * .80, r: Math.min(150, W * .10, H * .17) }; // the coin Meena stands on when you pay
  const mixTable = (a, b, e) => ({ x: mix(a.x, b.x, e), y: mix(a.y, b.y, e), r: mix(a.r, b.r, e) });

  // from the measure of the coin world to the screen
  const lay = (q, v) => { const th = q.x / World.R, h = World.R + q.y - (q.ride ? 0 : 24); return { ...q, x: v.cx + h * v.K * Math.sin(th), y: v.cy - h * v.K * Math.cos(th), rot: th + (q.turn || 0), u: World.U * v.K * q.size, floor: q.ride || q.behind ? null : { x: v.cx + (World.R - 26) * v.K * Math.sin(th), y: v.cy - (World.R - 26) * v.K * Math.cos(th), rot: th, h: q.y / 130 } }; };
  const headOf = q => ({ x: q.x + Math.sin(q.rot || 0) * q.u * 2.28 * (q.sy || 1), y: q.y - Math.cos(q.rot || 0) * q.u * 2.28 * (q.sy || 1) });
  const breathe = (q, i) => { const b = Math.sin(T * 2.1 + i * 1.7) * .011; q.sy = (q.sy || 1) + b; q.sx = (q.sx || 1) - b * .6; return q; };

  // hop from one place on the screen to another; everyone starts a little after the one before
  function between(a, b, f, i, high = .34) {
    const e = at(.10 + i * .045, .74 + i * .045, f, t => t); if (e <= 0) return a; if (e >= 1) return b;
    const m = io(e), hop = Math.min(H * high, 60 + Math.hypot(b.x - a.x, b.y - a.y) * .35), h = Math.sin(Math.PI * e);
    return { ...(e < .5 ? a : b), n: a.n, x: mix(a.x, b.x, m), y: mix(a.y, b.y, m) - hop * 4 * e * (1 - e), u: mix(a.u, b.u, m), rot: mix(a.rot || 0, b.rot || 0, m) + clamp((b.x - a.x) / W, -.5, .5) * .7 * h, sx: 1 - .05 * h, sy: 1 + .08 * h, look: Math.abs(b.x - a.x) > 40 ? Math.sign(b.x - a.x) : 0, high: e < .5 ? a.high : b.high, floor: null, mood: '', a: mix(a.a ?? 1, b.a ?? 1, m) };
  }

  // ---- friends on every page
  const cast = {
    [TYPE](n, i) { return lay(Typed.place(n, i, T), typeView()); },
    [CUT](n) { const t = table[2](), j = Table.RING.indexOf(n), all = Table.RING.reduce((a, m) => a + Cut.now[m], 0), a0 = Math.PI / 2 - Cut.now.You / all * Math.PI + Table.RING.slice(0, j).reduce((a, m) => a + Cut.now[m] / all * TAU, 0), a = a0 + Cut.now[n] / all * Math.PI, on_ = Table.seat(t, a, mix(.72, .60, inv(.06, .2, Cut.now[n] / all)), Cut.gap * t.r), e = Cut.away(n, T); if (!e) return { n, ...on_, floor: { x: on_.x, y: on_.y, h: 0 }, a: 1 }; const off = Cut.row(n, t), h = Math.sin(Math.PI * e), q = { ...(e > .5 ? off : on_), x: mix(on_.x, off.x, io(e)), y: mix(on_.y, off.y, io(e)) - t.r * .42 * h, u: mix(on_.u, off.u, e), sy: 1 + .07 * h, sx: 1 - .04 * h }; return { n, ...q, floor: e < 1 ? null : { x: q.x, y: q.y, h: 0 }, a: 1 }; },
    [SCAN](n) { const q = Table.seat(table[3](), Table.DINERS[n] * RAD, .84); return { n, ...q, u: q.u * 1.08, floor: { x: q.x, y: q.y, h: 0 }, mood: Scan.happy(n, T) ? 'j' : '' }; },
    [DEBTS](n) { const t = table[4](), a = Math.PI / 2 + Table.RING.indexOf(n) * TAU / 5, q = Table.seat(t, a, .70); return { n, ...q, floor: { x: q.x, y: q.y, h: 0 }, mood: Knot.even(T) ? 'j' : '' }; },
    [PAY](n, i) { const a = table[5](), b = other(), t = n === 'You' ? a : b, u = a.r / (tall ? 1.55 : 1.5); if (n === 'You' || n === 'Meena') return { n, x: t.x, y: t.y + t.r * .05, u, high: true, look: n === 'You' ? 1 : -1, floor: { x: t.x, y: t.y + t.r * .05, h: 0 }, mood: n === 'Meena' && Pay.landed(T) ? 'j' : '' }; return { n, x: W * (n === 'Ravi' ? .3 : n === 'Dev' ? .62 : .95), y: H * 1.5, u, look: 0, a: 1 }; },
    [YOURS](n) { const v = campView(), d = Camp.day(T), q = n === 'You' ? { x: tall ? -118 : -150, y: 0, size: 1.06, turn: 0 } : n === 'Dev' ? { x: tall ? 128 : 168, y: 0, size: 1.06, turn: mix(.13, 0, d) } : { x: n === 'Ravi' ? -900 : n === 'Priya' ? -1000 : 1000, y: 0, size: 1, turn: 0 }, s = lay({ n, ...q }, v); return { ...s, look: n === 'You' ? 1 : d > .5 ? -1 : 0, mood: n === 'Dev' && d < .55 ? 'b' : n === 'Dev' && Camp.saw(T) ? 'j' : '', asleep: n === 'Dev' && d < .3 }; },
    [SMALL](n, i) { const s = tall ? Math.min(W * .19, 130) : Math.min(210, W * .105), u = tall ? Math.min(W / 8.6, 74) : Math.min(130, W / 15, H / 7.5); return { n, x: W * .5 + (World.WHO.indexOf(n) - 2) * s, y: H + u * (tall ? .95 : 1.05), u, look: 0, mood: Change.glad(n, T) ? 'j' : '' }; },
    [END](n) { return { n, ...End.place(n, T, W, H, tall), look: 0, mood: End.glad(T) ? 'j' : '', floor: null }; },
  };
  const typeView = () => ({ cx: W * (tall ? .5 : .66), cy: top() + (tall ? H * .03 : 0) + World.R * k, K: k, zoom: 1, o: 0, chunk: 1, turn: World.wheel(lap) * RAD });
  const campView = () => ({ cx: W * (tall ? .5 : .64), cy: top() + (tall ? H * .02 : 0) + World.R * k, K: k, zoom: 1, o: 0, chunk: 1, turn: 285.6 * RAD });

  function jump(q, n) { const c = tapped[n]; if (c === undefined) return q; const e = (T - c) / .5; if (e >= 1) { delete tapped[n]; return q; } q.y -= Math.sin(Math.PI * e) * q.u * .55; if (q.floor) q.floor = { ...q.floor, h: Math.sin(Math.PI * e) * .4 }; if (e < .9) q.mood = 'j'; return q; }
  const groundShade = q => { if (!q.floor || q.a === 0) return; const h = clamp(q.floor.h || 0); on(() => { g.translate(q.floor.x, q.floor.y); if (q.floor.rot) g.rotate(q.floor.rot); shade(q.u * .16, q.high ? -q.u * .02 : q.u * .02, q.u * .74 * (1 - h * .4), q.u * (q.high ? .30 : .17) * (1 - h * .4), .40 * (1 - h * .75)); }); };
  const drawFriend = q => { q = jump({ ...q }, q.n); friendsNow[q.n] = q; groundShade(q); friend(q, T); };
  const byDepth = l => l.slice().sort((a, b) => a.y - b.y);

  // ---- the coin world: the trip, the typed bills and the camp all happen on it
  function world(v, s) { // v: where the camera is, s: what there is to see
    const { cx, cy, K, zoom, o, chunk, turn } = v, reach = o > .02 ? 9 : W / K / World.R / 2 + .26, scale = World.U;
    g.save(); g.translate(cx, cy); g.scale(K, K);
    const far = (1 - o) * (s.far ?? 1); if (far > 0 && s.farCol) on(() => { g.globalAlpha = far; World.hills(turn, s.farCol); });
    if (far > 0) for (const [x, y, z, sp, n] of World.CLOUDS) { const span = 3300, q = ((x - turn * World.R * sp - T * 6 * (1 + sp)) % span + span * 1.5) % span - span / 2; pic(n, q, -World.R - y + (s.lift || 0) * .9, scale * z, { a: far * (1 - s.night * .75) * .95 }); }
    const thing = ([d, n, z, front], want) => { if ((front === 1) !== want) return; const th = wrap(d * RAD - turn); if (Math.abs(th) > reach) return; const e = s.things(d, th); if (e <= 0) return; const sway = n.startsWith('palm') || n === 'lights' ? Math.sin(T * 1.2 + d) * .012 + clamp(-World.wv, -40, 40) * .0009 : 0; World.onCoin(th, front ? -44 : -16, () => pic(n, 0, 0, scale * z * e * chunk, { rot: sway, tiny: zoom < .5 })); if (s.night > 0 && n === 'flat') World.glow(th, 190, 190, '255,176,90', s.night * .3); };
    for (const t of World.THINGS) thing(t, false);
    s.behind?.();
    World.coin(turn, zoom, zoom < .5);
    if (s.sea > 0) World.sea('wave3', 44, .55, 1.15, s.sea, turn, T, v);
    s.under?.();
    const list = byDepth(s.friends), draw = l => page(() => l.forEach(drawFriend)), sit = list.filter(q => q.ride || q.behind).sort((a, b) => (a.front ? 1 : 0) - (b.front ? 1 : 0)), stand = list.filter(q => !q.ride && !q.behind);
    draw(sit); s.rides?.(scale, reach); draw(stand); s.over?.(scale);
    for (const t of World.THINGS) thing(t, true);
    s.front?.(scale);
    if (s.sea > 0) { World.sea('wave2', 86, .8, 1.1, s.sea, turn, T, v); World.sea('wave1', 146, 1.15, 1.2, s.sea, turn, T, v, H); }
    s.money?.();
    if (s.night > 0) {
      page(() => { g.globalCompositeOperation = 'multiply'; g.fillStyle = `rgba(66,52,84,${s.night * (s.dim ?? .66)})`; g.fillRect(0, 0, W, H); });
      g.globalCompositeOperation = 'screen'; const fr = wrap(285.6 * RAD - turn), fl = 1 + Math.sin(T * 11) * .05 + Math.sin(T * 17) * .04; if (Math.abs(fr) < reach) { World.glow(fr, 62, 390 * fl, '255,128,44', s.night * .74); World.glow(fr, 205, 300, '255,170,84', s.night * .2); World.glow(fr - 8.2 * RAD, 60, 220, '255,150,70', s.night * .4); } World.glow(wrap(318 * RAD - turn), 310, 260, '255,196,110', s.night * .5); g.globalCompositeOperation = 'source-over';
      if (Math.abs(fr) < reach && s.fire !== 0) World.onCoin(fr, -46, () => pic('fire', 0, 0, scale * .95 * (s.fire ?? 1), { sy: 1 + Math.sin(T * 9) * .02, a: s.night * .9 }));
    }
    s.last?.();
    g.restore();
  }
  const fireOn = (turn, reach, e = 1) => { const fr = wrap(285.6 * RAD - turn); if (Math.abs(fr) < reach) World.onCoin(fr, -46, () => pic('fire', 0, 0, World.U * .95 * e, { sy: 1 + Math.sin(T * 9) * .02 })); };
  function sunAt(x, y, a = 1, z = 1.15) { on(() => { g.globalAlpha *= a; g.translate(x, y); g.scale(k, k); g.rotate(T * .12); const q = g.createRadialGradient(0, 0, 40, 0, 0, 260); q.addColorStop(0, 'rgba(255,214,150,.55)'); q.addColorStop(1, 'rgba(255,214,150,0)'); g.fillStyle = q; g.fillRect(-260, -260, 520, 520); pic('sun', 0, 98 * z / 1.15, World.U * z); }); }
  const stars = a => { if (a <= 0) return; on(() => { g.fillStyle = '#fff'; for (let i = 0; i < 70; i++) { g.globalAlpha = a * (.35 + .35 * Math.sin(T * 1.5 + i)); g.fillRect((Math.sin(i * 91.7) * .5 + .5) * W, (Math.sin(i * 47.3 + 2) * .5 + .5) * H * .62, 1.8, 1.8); } }); };

  function trip(f) { // f: how far the visitor is on the way to the next page
    const t = lap, a = tripView(t), b = typeView(), e = at(.05, .85, f), v = e ? { ...a, o: a.o * (1 - e), zoom: Math.exp(mix(Math.log(a.zoom), 0, e)), chunk: mix(a.chunk, 1, e) } : a;
    if (e) { v.K = k * v.zoom; v.cx = mix(a.cx, b.cx, e); v.cy = mix(a.cy - World.R * a.K, b.cy - World.R * k, e) + World.R * v.K; }
    if (boot < 1.2) { const r = 1 - at(0, 1.15, boot, out5); v.cy += r * H * .5; }
    const nt = World.nightAt(t) * (1 - e), sky = keyed(World.SKY, t, (x, y, u) => [blend(x[1], y[1], u), blend(x[2], y[2], u)]); fillSky(e ? pair(sky, SKIES[1], e) : sky); stars(nt);
    { const u = inv(-3.2, 32.7, t < 48 ? t : t - World.LAP); if (u < 1) { const x = W * mix(tall ? .2 : .47, tall ? .86 : .72, u), y = H * (.80 - (tall ? .42 : .64) * Math.sin(Math.PI * mix(.04, 1, u)) ** .8); sunAt(mix(x, W * (tall ? .86 : .90), e), mix(y, H * (tall ? .5 : .30), e)); } else if (e > 0) sunAt(W * (tall ? .86 : .90), H * (tall ? .5 : .30), e); }
    if (nt > 0) { const mu = inv(33.6, 40.6, t); on(() => { g.globalAlpha = nt * at(0, .15, mu) * (1 - at(.85, 1, mu)); g.translate(W * mix(tall ? .60 : .60, tall ? .86 : .70, mu), H * (tall ? .47 : .36) - Math.sin(mu * 3) * H * .03); g.scale(k, k); const q = g.createRadialGradient(0, 0, 30, 0, 0, 210); q.addColorStop(0, 'rgba(245,236,220,.35)'); q.addColorStop(1, 'rgba(245,236,220,0)'); g.fillStyle = q; g.fillRect(-210, -210, 420, 420); g.fillStyle = '#F3EADC'; g.beginPath(); g.arc(0, 0, 56, -Math.PI / 2 + LEAN, Math.PI / 2 + LEAN); g.closePath(); g.fill(); }); }
    const speed = World.wv, farCol = keyed(World.FAR, t, (x, y, u) => blend(x[1], y[1], u)), joy = (t > World.EVEN && t < World.EVEN + 2.3) || (t > 13.3 && t < 15.6), pos = {};
    const list = World.WHO.map((n, i) => {
      let q = World.travel(n, t, T, speed, v.chunk); if (boot < 2.2) { const d = inv(.75 + i * .1, 1.2 + i * .1, boot); q.y += (1 - d * d) * 900; if (d >= 1) World.settle(q, inv(1.2 + i * .1, 1.5 + i * .1, boot)); }
      if (f > 0) { const m = Typed.place(n, i, T), h = at(.10 + i * .045, .74 + i * .045, f, x => x); if (q.x > Math.PI * World.R) q.x -= TAU * World.R; if (h >= 1) q = m; else if (h > 0) q = { n, ...World.hopped(q, m, h, 150) }; }
      pos[n] = q; return { ...lay(q, v), look: q.ride ? (v.o > .5 && q.x > Math.PI * World.R * .5 ? 1 : 1) : speed > 2 && !q.behind ? 1 : speed < -2 && !q.behind ? -1 : 0, mood: joy ? 'j' : '' };
    });
    const pops = d => boot < 1.6 ? at(.45 + Math.abs(wrap(d * RAD)) * .5, .85 + Math.abs(wrap(d * RAD)) * .5, boot, back) : 1, gone = 1 - at(.08, .5, f), threads = (1 - at(0, .3, f)) * (1 - at(0, .3, v.o));
    world(v, {
      night: nt, far: gone * (1 - at(39.2, 40.8, t) * (1 - at(50, 52.4, t))), farCol, lift: World.lift(t) * (1 - e), friends: list, sea: Math.max(at(26.9, 28, t, out3) * (1 - at(33.1, 33.8, t, x => x * x)) * gone, 0), fire: gone,
      things: d => pops(d) * gone,
      under: () => { const s0 = at(40.5, 40.9, t, back) * (1 - at(48.7, 49, t)) * gone; if (s0 > 0) World.onCoin(0, -26, () => pic('stool', 0, 0, World.U * 1.06 * s0)); if (v.o > .5 || World.orbitAt(t) > 0) World.ropes.forEach(r => { r.pts = null; }); else World.ropes.forEach(r => World.rope(r, pos, t, T)); if (threads > .02) on(() => { g.globalAlpha = threads; World.ropes.filter((_, i) => i % 2).forEach(r => World.drawRope(r, t, T)); }); },
      rides: (scale, reach) => {
        const ride = (key, th, e2, h = 0, tl = 0) => { if (e2 <= 0 || Math.abs(th) > reach + .25) return; World.onCoin(th, h - 24 + (key === 'boat' && v.o < .5 ? Math.sin(T * 1.7) * 7 - 26 : 0), () => { if (key === 'cab' && World.wv > 2 && t > 2.2 && t < 7) g.translate(0, Math.sin(T * 26) * 1.1); pic(World.RIDES[key].pic, 0, 0, scale * e2 * v.chunk, { rot: tl }); }); };
        const swap = at(48.8, 49.2, t), wait = key => wrap((World.wheel(World.RIDES[key].from) + 720) * RAD - v.turn);
        for (const key of ['cab', 'plane']) { const r = World.RIDES[key]; ride(key, wrap(World.rideAt(r, t)) + (key === 'plane' && t > 13 && t < 17 ? World.orbitAt(t) : 0), (1 - swap) * gone * pops(key === 'cab' ? 22 : 93), key === 'plane' ? World.lift(t) * (1 - e) : 0, World.tiltOf(key, t, T)); if (swap > 0) ride(key, wait(key), swap * gone); }
        if (v.o > .05) ride('boat', wrap(242 * RAD - v.turn), v.o * gone); else if (t > 26.7 && t < 34) ride('boat', World.rideAt(World.RIDES.boat, t), gone, 0, World.tiltOf('boat', t, T));
        const tb = wrap(184.6 * RAD - v.turn); if (Math.abs(tb) < reach) World.onCoin(tb, -40, () => pic('table', 0, 0, scale * gone * v.chunk));
        if (v.o < .4) fireOn(v.turn, reach, gone);
        if (f > 0) Typed.prop(scale, T, f);
      },
      over: () => { if (threads > .02) on(() => { g.globalAlpha = threads; World.ropes.filter((_, i) => !(i % 2)).forEach(r => World.drawRope(r, t, T)); }); },
      money: () => { if (f > .3 || v.o > .4) return; for (const b of World.bills) { const q = pos[b.by], u = inv(b.t - .45, b.t + .05, t); if (q && u > 0 && u < 1) World.money(q.x, q.y + 90, q.x + (b.what === 'Flight' ? -120 : 130), q.y + 110, u); } World.pays.forEach((y, i) => { const u = inv(World.PAID(i), World.PAID(i) + .42, t), q = pos[y.from], r = pos[y.to]; if (u > 0 && u < 1) World.money(q.x, q.y + 60, r.x, r.y + 60, u, 26); }); },
      last: () => { if (t > World.EVEN && t < World.EVEN + 2.4 && f < .5) confetti(inv(World.EVEN, World.EVEN + 2.4, t)); },
    });
    const heads = Object.fromEntries(CREW.map(n => [n, headOf(friendsNow[n] || list[0])])), z = clamp(k, .74, 1.5) * (tall ? .92 : 1);
    if (f < .4 && v.o < .3) on(() => { g.globalAlpha = 1 - at(.05, .35, f); for (const b of World.bills) World.ticket(b, t - b.t, heads, z, partsOf(b), CREW, World.HOLD, tall ? Card.bottom + 4 : 0); });
    if (treat && f < .3) { const u = T - treat.t, e2 = at(0, .22, u, back) * (1 - at(1.8, 2.1, u)); if (e2 > 0) tag(treat.what, heads[treat.n].x, heads[treat.n].y - 8 * z, 16 * z, { e: e2, bg: '#141213', ink: '#F5F1ED' }); else if (u > 2.1) treat = null; }
  }
  const partsOf = b => { const s = share(b.cost, CREW.map(n => (b.who || CREW).includes(n) ? 1 : 0)); return Object.fromEntries(CREW.map((n, i) => [n, s[i]])); };
  function confetti(e) { for (let i = 0; i < 70; i++) { const u = i * 2.399, x = Math.sin(u) * (120 + (i * 53) % 420) * out3(clamp(e * 2.2)), y = 210 + ((i * 37) % 260) * out3(clamp(e * 2.6)) - 620 * e * e; World.onCoin(x / World.R, y, () => { g.rotate(u + T * (1 + i % 3)); g.scale(1, Math.cos(T * 4 + i)); g.globalAlpha = 1 - at(.75, 1, e); g.fillStyle = ['#E2693F', '#F1E6D7', '#5FA97C', '#E3A83B', '#7FA9A6'][i % 5]; g.fillRect(-6, -9, 12, 18); }); } }

  function typed(f) { // f on the way to the page where the coin is cut
    const v = typeView(), e = at(.08, .92, f, io), leave = 1 - at(0, .32, f), to = table[2](); fillSky(f ? pair(SKIES[1], SKIES[2], e) : SKIES[1]); sunAt(W * (tall ? .86 : .90) + e * W * .1, H * (tall ? .5 : .30) - e * H * .5, 1 - at(0, .5, f));
    const list = CREW.map((n, i) => { const a = { n, ...cast[TYPE](n, World.WHO.indexOf(n)) }; return f ? between(a, cast[CUT](n), f, i) : a; });
    if (!f) { world(v, { night: 0, far: 0, friends: list, sea: Typed.sea(T), things: () => 0, rides: scale => Typed.prop(scale, T, 1), }); Typed.after(T, list, headOf, clamp(k, .74, 1.5)); return; }
    // the coin tips over backwards, away from you, and shrinks into a table
    const R0 = World.R * k, r = Math.exp(mix(Math.log(R0), Math.log(to.r), e)), flat = mix(1, Table.Q, at(.15, .95, f, io)), topY = mix(v.cy - R0, to.y - to.r * Table.Q, e), cx = mix(v.cx, to.x, e), cy = topY + r * flat, h = Table.EDGE * r * at(.15, .95, f, io);
    if (f > .5) on(() => { g.globalAlpha = at(.6, 1, f); Table.shadow({ x: cx, y: cy, r }); });
    const face = a => on(() => { g.globalAlpha = a; g.fillStyle = '#B9A58F'; g.beginPath(); g.ellipse(cx, cy + h, r, r * flat, 0, 0, TAU); g.fill(); g.fillRect(cx - r, cy, r * 2, h); g.translate(cx, cy); g.scale(r / World.R, r / World.R * flat); World.coin(wrap(v.turn) * (1 - e), r / World.R / k, r / World.R / k < .62); });
    const real = at(.80, .97, f); if (real < 1) { if (f < .2) on(() => { g.translate(cx, cy); g.scale(r / World.R, r / World.R * flat); if (leave > 0) Typed.prop(World.U, T, leave, true); }); face(1); } if (real > 0) Table.whole({ x: cx, y: cy, r }, real);
    if (leave > 0) on(() => { g.translate(cx, cy); g.scale(r / World.R, r / World.R * flat); Typed.prop(World.U, T, leave); });
    byDepth(list).forEach(drawFriend);
  }

  // ---- the pages on which the coin lies flat
  function lying(P, f) {
    const a = table[P](), b = f && table[P + 1] ? table[P + 1]() : a, e = at(.05, .92, f), t = mixTable(a, b, e), sky = f ? pair(SKIES[P], SKIES[P + 1] || NIGHT, e) : SKIES[P]; fillSky(sky); Table.shadow(t);
    const gap = P === CUT ? Cut.gap * (1 - at(0, .3, f)) : 0;
    if (P === CUT && gap > .002) { Table.pie(t, Table.cutsFor(Table.RING.map(n => Cut.now[n])), gap * t.r); } else Table.whole(t);
    if (P === CUT && !f) Cut.flash(t, T);
    const come = i => P === CUT ? at(.62 + i * .06, .9 + i * .03, f, back) : P === SCAN ? 1 - at(0 + i * .04, .24 + i * .04, f) : 0; Table.DISH.forEach(([x, y], i) => { const e2 = come(i) * Scan.served(i, T, P === CUT); if (e2 <= 0) return; const s = P === CUT ? mixTable(a, b, e) : t, q = Scan.dishAt(i, T), z = s.r / 3.4; shade(s.x + q.x * s.r + z * .06, s.y + q.y * s.r * Table.Q, z * .46 * e2, z * .20 * e2, .34); drawDish(i, s.x + q.x * s.r, s.y + q.y * s.r * Table.Q, z * .98 * e2); });
    const list = CREW.map((n, i) => { const q = { n, ...cast[P](n, i) }; return breathe(f ? between(q, cast[P + 1](n, i), f, i) : q, i); }), deep = byDepth(list);
    if (P === PAY - 1 && f > .3) second(at(.45, .95, f, back));
    if (P === DEBTS || (P === SCAN && f > .6)) { const me = deep.find(q => q.n === 'You'); deep.filter(q => q !== me).forEach(drawFriend); if (P === DEBTS) Knot.draw(friendsNow, T, 1 - at(0, .3, f), mouse); drawFriend(me); if (P === DEBTS && !f) Knot.after(friendsNow, headOf, T, clamp(k, .74, 1.4)); } else deep.forEach(q => { drawFriend(q); if (P === CUT) Cut.sticker(friendsNow[q.n], T, 1 - at(0, .2, f)); });
    if (P === SCAN) Scan.after(friendsNow, headOf, T, clamp(k, .74, 1.4), 1 - at(0, .2, f));
  }
  const drawDish = (i, x, y, z) => { const im = IMG['dish-' + i]; if (im) g.drawImage(im, x - z / 2, y - z * .82, z, z); };
  const second = e => { if (e <= 0) return; const o = other(), t = { ...o, r: o.r * e }; Table.shadow(t); Table.whole(t); };

  function paying(f) {
    const e = at(.08, .9, f), v = campView(), dn = Camp.day(T), sky = pair(NIGHT, DAWN, dn); fillSky(f ? pair(SKIES[5], sky, e) : SKIES[5]);
    const list = CREW.map((n, i) => { const q = breathe({ n, ...cast[PAY](n, i) }, i); return f ? between(q, { n, ...cast[YOURS](n) }, f, i, .3) : q; });
    const a = table[5](), s = 1 - at(.05, .4, f); if (s > 0) { const t = { ...a, r: a.r * s }; Table.shadow(t); Table.whole(t); second(s); }
    if (f > .12) camp(at(.12, .9, f, out3), list, true); else byDepth(list).forEach(drawFriend);
    if (!f) Pay.coin(friendsNow, headOf, T, tall, W, H);
  }

  function camp(up, friends, passing) { // up: how far the ground has come up from below; passing: the visitor is on the way
    const v = campView(), d = Camp.day(T), nt = (1 - d) * up; v.cy += (1 - up) * H * .55; const list = friends || [];
    stars(nt);
    
    if (up > 0 && d > 0) { const r = Camp.moon(W, H, tall); sunAt(r.x, mix(H * .8, r.y, at(.25, 1, d)), at(0, .3, d), 1.15 * r.r / 66 / k); }
    world(v, { night: nt, dim: .54, far: up, farCol: blend('#33262A', '#E3C9A6', d), friends: list, sea: 0, things: () => 1, rides: () => fireOn(v.turn, 1, 1 - at(.3, .9, d) * .3) });
    if (up > 0 && d < 1) on(() => { g.globalAlpha = (1 - at(.2, .8, d)) * at(.3, 1, up); const r = Camp.moon(W, H, tall), z = r.r * (1 + .02 * Math.sin(T * 1.6)), q = g.createRadialGradient(r.x, r.y, z * .6, r.x, r.y, z * 3.4); q.addColorStop(0, 'rgba(245,236,220,.38)'); q.addColorStop(1, 'rgba(245,236,220,0)'); g.fillStyle = q; g.fillRect(r.x - z * 3.4, r.y - z * 3.4, z * 6.8, z * 6.8); pic('moon', r.x, r.y + z, z / 1.5); });
    if (!passing) Camp.after(friendsNow, headOf, T, clamp(k, .74, 1.4));
  }
  function yours(f) {
    const d = Camp.day(T), sky = pair(NIGHT, DAWN, d), e = at(.08, .9, f); fillSky(f ? pair(sky, SKIES[7], e) : sky);
    const list = CREW.map((n, i) => { const q = breathe({ n, ...cast[YOURS](n) }, i); return f ? between(q, cast[SMALL](n, i), f, i, .3) : q; });
    if (f < .92) camp(1 - at(.05, .9, f, u => u * u), list, f > 0); else byDepth(list).forEach(drawFriend);
  }
  function small(f) {
    fillSky(f ? pair(SKIES[7], SKIES[8], at(.05, .7, f)) : SKIES[7]);
    if (f > .40) End.paint(T, W, H, tall, at(.40, .80, f, out3));
    const list = CREW.map((n, i) => { const q = breathe({ n, ...cast[SMALL](n, i) }, i); return f ? between(q, { n, ...cast[END](n) }, f, i, .22) : q; }); byDepth(list).forEach(drawFriend);
  }
  function end() { fillSky(SKIES[8]); End.paint(T, W, H, tall, 1); byDepth(CREW.map((n, i) => breathe({ n, ...cast[END](n) }, i))).forEach(drawFriend); End.after(T, W, H); }

  function paint() {
    g.setTransform(D, 0, 0, D, 0, 0); const n = Math.min(END, Math.floor(p + 1e-4)), f = clamp(p - n) < 1e-3 ? 0 : clamp(p - n);
    if (n === TRIP) trip(f); else if (n === TYPE) typed(f); else if (n <= DEBTS) lying(n, f); else if (n === PAY) paying(f); else if (n === YOURS) yours(f); else if (n === SMALL) small(f); else end();
  }

  // ---- time and place
  let moving = null;
  const pageH = () => box.clientHeight || innerHeight;
  function go(n, quick, push = 0) { // push: how fast a finger let go, in pixels a millisecond
    n = clamp(Math.round(n), 0, END); const from = box.scrollTop, to = n * pageH(); if (Math.abs(to - from) < 2) { box.classList.remove('gliding'); return; }
    if (quick || still) { box.scrollTop = to; box.classList.remove('gliding'); return; }
    const far = Math.abs(to - from) / pageH(), dur = push ? clamp(1.5 * Math.abs(to - from) / Math.max(.6, Math.abs(push)), 420, 800) : Math.min(2.6, .95 + .38 * (far - 1)) * 1000; box.classList.add('gliding'); moving = { from, to, t0: performance.now(), dur, n, ease: push ? out3 : io3 };
  }
  // a finger: the page follows it, and a small pull or a quick flick is enough to go on
  function touch() {
    let d = null; const y = e => e.touches[0].clientY, x = e => e.touches[0].clientX;
    box.addEventListener('touchstart', e => { d = e.touches.length > 1 || e.target.closest('[role=slider]') ? null : { x: x(e), y: y(e), top: box.scrollTop, n: moving ? moving.n : Math.round(box.scrollTop / pageH()), lock: 0, v: 0, ly: y(e), lt: e.timeStamp }; }, { passive: true });
    box.addEventListener('touchmove', e => {
      if (!d || e.touches.length > 1) { d = null; return; } const dy = y(e) - d.y, dx = x(e) - d.x;
      if (!d.lock) { if (Math.hypot(dx, dy) < 8) return; d.lock = Math.abs(dy) > Math.abs(dx) ? 1 : -1; if (d.lock === 1) { moving = null; d.top = box.scrollTop; d.y = y(e); box.classList.add('gliding'); return; } } if (d.lock < 0) return;
      const t = Math.max(1, e.timeStamp - d.lt); d.v = mix(d.v, (d.ly - y(e)) / t, .45); d.ly = y(e); d.lt = e.timeStamp; const H1 = pageH(); box.scrollTop = clamp(d.top - (y(e) - d.y), Math.max(0, d.n - 1) * H1, Math.min(END, d.n + 1) * H1);
    }, { passive: true });
    const up = e => { if (!d || d.lock !== 1) { d = null; return; } const off = box.scrollTop / pageH() - d.n, v = e.timeStamp - d.lt > 120 ? 0 : d.v, next = off > .13 || (off > .02 && v > .3) ? 1 : off < -.13 || (off < -.02 && v < -.3) ? -1 : 0; go(d.n + next, false, next ? v || .6 : .6); d = null; };
    box.addEventListener('touchend', up); box.addEventListener('touchcancel', up);
  }
  function step(now) {
    raf = requestAnimationFrame(step); const dt = Math.min(.05, (now - last) / 1000 || .016); last = now;
    if (moving) { const u = clamp((now - moving.t0) / moving.dur); box.scrollTop = mix(moving.from, moving.to, moving.ease(u)); if (u >= 1) { moving = null; box.classList.remove('gliding'); } }
    const want = clamp(box.scrollTop / pageH(), 0, END); p = Math.abs(want - p) < .0006 || moving ? want : p + (want - p) * (1 - Math.exp(-dt * 16));
    T += dt; boot += dt; tick(dt); paint(); Pages.tick(p, T, lap, dt);
    slow.push(now - (step.was || now)); step.was = now; if (slow.length === 50) { const a = slow.slice(5).sort((x, y) => x - y)[22]; slow = []; if (a > 24 && sharp > .5) { sharp *= .8; size(); } } // too much for this device: a little less sharp, but smooth
  }
  function tick(dt) {
    if (playing && p < .55 && boot > 1.7) { const was = World.wheel(lap); lap += dt; if (lap >= World.LAP) { lap -= World.LAP; laps++; World.deal(laps); } const v = (World.wheel(lap) - was) / dt; World.wv = mix(World.wv, Math.abs(v) > 400 ? 0 : v, .25); } else World.wv = mix(World.wv, 0, .15);
    const m = p < 1 ? tripView(lap) : typeView(); World.mouse = { x: (mouse.x - m.cx) / m.K, y: (mouse.y - m.cy) / m.K + World.R };
  }
  function size() {
    W = box.clientWidth; H = pageH(); const dpr = Math.min(2, devicePixelRatio || 1), most = Math.sqrt(3.6e6 / (W * H)); D = Math.max(.75, Math.min(dpr, most) * sharp); cv.width = Math.round(W * D); cv.height = Math.round(H * D); ({ k, tall } = World.size(W, H)); document.documentElement.classList.toggle('tall', tall); Pages.size(W, H, tall);
  }
  const hit = (x, y) => CREW.filter(n => { const q = friendsNow[n]; return q && Math.abs(q.x - x) < q.u * .55 && y < q.y && y > q.y - q.u * 2.4; }).sort((a, b) => friendsNow[b].y - friendsNow[a].y || Math.abs(friendsNow[a].x - x) - Math.abs(friendsNow[b].x - x))[0];
  const TREATS = ['Chai ₹120', 'Auto ₹90', 'Ice cream ₹240', 'Sunscreen ₹350', 'Postcards ₹60', 'Vada pav ₹80', 'Parking ₹50']; let treats = 0;

  function start(quiet) {
    g = cv.getContext('2d'); still = quiet; if (still) { lap = 24.9; boot = 9; } World.deal(0); size(); World.ready();
    addEventListener('resize', () => { const n = moving ? moving.n : Math.round(p); moving = null; box.classList.remove('gliding'); size(); box.scrollTop = n * pageH(); p = n; });
    box.addEventListener('pointermove', e => { mouse = { x: e.clientX, y: e.clientY }; box.style.cursor = !e.target.closest('button,a,input,.phone') && hit(e.clientX, e.clientY) ? 'pointer' : ''; }, { passive: true }); box.addEventListener('pointerleave', () => { mouse = { x: 1e5, y: 1e5 }; });
    box.addEventListener('click', e => { if (e.target.closest('button,a,input,.phone,.card')) return; const n = hit(e.clientX, e.clientY); if (!n) return; tapped[n] = T; if (p < .3) treat = { n, t: T, what: `${n}: ${TREATS[treats++ % TREATS.length]}` }; Pages.tapped(Math.round(p), n); if (still) once(); });
    touch();
    // a wheel or the keys turn one page at a time
    let was = 0, last_ = 0, sum = 0, spent = false; // spent: this push has turned its page already, what still rolls in is only its echo
    box.addEventListener('wheel', e => {
      if (e.ctrlKey) return; e.preventDefault(); const now = performance.now(), d = e.deltaY * (e.deltaMode ? 34 : 1), again = now - was > 160 || (Math.abs(d) > Math.abs(last_) * 1.7 + 14); was = now; last_ = d;
      if (moving) { spent = true; return; } if (again) { sum = 0; spent = false; } if (spent) return;
      sum += d; if (Math.abs(sum) > 24) { spent = true; go(Math.round(p) + Math.sign(sum)); }
    }, { passive: false });
    addEventListener('keydown', e => { if (e.target.closest('input') || e.metaKey || e.ctrlKey || e.altKey) return; const at_ = moving ? moving.n : Math.round(p), to = { ArrowDown: at_ + 1, PageDown: at_ + 1, ArrowUp: at_ - 1, PageUp: at_ - 1, Home: 0, End: END }[e.key] ?? (e.key === ' ' && !e.target.closest('button,a,[role=slider]') ? at_ + (e.shiftKey ? -1 : 1) : undefined); if (to === undefined || (e.target.closest('[role=slider]') && /Arrow|Home|End/.test(e.key))) return; e.preventDefault(); go(to); });
    if (still) { box.addEventListener('scroll', () => once(), { passive: true }); once(); } else { document.addEventListener('visibilitychange', () => { last = performance.now(); step.was = 0; }); raf = requestAnimationFrame(step); }
  }
  const once = () => { cancelAnimationFrame(raf); raf = requestAnimationFrame(() => { p = Math.round(clamp(box.scrollTop / pageH(), 0, END)); T += 20; paint(); Pages.tick(p, T, lap, 1); }); };
  return { start, go, size, once, END, get p() { return p; }, get T() { return T; }, get H() { return H; }, get W() { return W; }, get tall() { return tall; }, get still() { return still; }, get lap() { return lap; }, set lap(v) { lap = v; boot = 9; }, get playing() { return playing; }, set playing(v) { playing = v; }, table: n => table[n](), friends: () => friendsNow, set p(v) { box.scrollTop = v * pageH(); p = v; }, set T(v) { T = v; }, paint, tick, stop() { cancelAnimationFrame(raf); }, get sharp() { return D; }, tap(n) { tapped[n] = T; } };
})();
