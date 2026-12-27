// What can be played with on each page. Every little piece keeps its own state here; the stage only reads it and paints.
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const face = (n, c = '') => `<img class="face ${c}" src="img/a-${n}.webp" alt="${n}" width="34" height="34">`;
const picture = n => `<img src="img/b-${n}.webp" alt="" width="38" height="38">`;
const put = (e, t) => { if (e && e.textContent !== t) e.textContent = t; };
const signed = v => (v > 0 ? '+' : '') + rupees(v).replace('₹', '');

// ---- 1. the trip: the bills as the app shows them
const Card = (() => {
  let shown = null;
  const box = $('#live'), sum = $('#live-sum'), rows = $('#live-rows'), nets = $('#live-nets'), roll = {};
  nets.innerHTML = CREW.map(n => `<span>${face(n)}<b data-n="${n}">0</b></span>`).join('');
  return { bottom: 0, tick(t, dt, p) {
    const bills = t > 49.4 ? [] : World.bills.filter(b => t > b.t + World.CUT + .1), few = t > World.MESS + 1.4 && t < 49.4, last = bills.slice(-2).reverse(), key = few ? 'few' + World.pays.filter((_, i) => t > World.PAID(i) + .4).length : t > 49.4 ? '' : last.map(b => b.what + b.by).join();
    if (key !== shown) {
      const more = !few && last.length && key.length > 0; shown = key;
      rows.innerHTML = few ? World.pays.map((y, i) => `<li class="pay ${t > World.PAID(i) + .4 ? 'done' : ''}">${face(y.from)}<span>${y.from === 'You' ? 'You pay' : y.from + ' pays'} ${y.to === 'You' ? 'you' : y.to}</span><strong>${rupees(y.sum)}</strong><i class="tick"></i></li>`).join('')
        : last.map((b, i) => `<li class="${more && i === 0 ? 'new' : ''}">${picture(b.pic)}<span>${b.what}<small>${b.by} paid</small></span><strong>${rupees(b.cost)}</strong></li>`).join('') || '<li class="empty">First bill coming up</li>';
      this.bottom = box.getBoundingClientRect().bottom + p * Stage.H;
      put($('#live-title'), few ? (World.pays.every((_, i) => t > World.PAID(i) + .4) ? 'All even' : `${World.pays.length} payments`) : 'Goa trip');
    }
    const done = few ? World.pays.filter((_, i) => t > World.PAID(i) + .4) : [], net = t > 49.4 ? balances([]) : balances(World.bills.filter(b => t > b.t + World.CUT + World.FLY + .1)); for (const y of done) { net[y.from] += y.sum; net[y.to] -= y.sum; }
    const total = t > 49.4 ? 0 : World.bills.filter(b => t > b.t + World.CUT).reduce((a, b) => a + b.cost, 0), near = (k, v) => { const w = roll[k] ?? 0; roll[k] = Math.abs(v - w) < 1 ? v : w + (v - w) * (1 - Math.exp(-dt * 9)); return Math.round(roll[k]); };
    put(sum, few ? '' : rupees(near('sum', total))); for (const b of $$('b', nets)) { const v = near(b.dataset.n, net[b.dataset.n]); put(b, signed(v)); b.className = v > 0 ? 'up' : v < 0 ? 'down' : ''; }
    box.classList.toggle('away', !Stage.tall && p < .5 && World.wideAt(t) > .25);
  } };
})();

// ---- 2. a bill typed like a text
const Typed = (() => {
  const RIDE = { cab: 1, plane: 1, boat: 1 }, STANDS = { flat: [150, -50, .92], stall: [292, -140, 1], hut: [140, -40, 1.12], tent: [250, -130, 1.1], icon: [250, -120, 1] };
  let kind = 'foot', was = 'foot', who = CREW, whoWas = CREW, t0 = -9, bill = null, billT = -9, now = 0;
  const shift = v => v * (Stage.tall ? .5 : 1);
  function spot(n, kd, group, T) {
    if (!group.includes(n)) { const j = World.WHO.filter(m => !group.includes(m)).indexOf(n); return { x: -(Stage.tall ? 330 : 380) - j * 82, y: 0, size: .92 }; }
    if (RIDE[kd]) return World.place(n, kd, 0, T, 1, true);
    const inn = World.WHO.filter(m => group.includes(m)), x = (inn.indexOf(n) - (inn.length - 1) / 2) * 92;
    if (kd === 'table') return { x: x - 4, y: 6, size: .96, behind: true };
    return Stage.tall && inn.length > 3 ? { x: x * .92, y: 0, size: 1 } : { x: x + (STANDS[kd] ? shift(STANDS[kd][1]) : 0), y: 0, size: 1 };
  }
  function place(n, i, T) {
    const s = t0 + i * .07, e = inv(s, s + .5, T), b = spot(n, kind, who, T); now = T;
    if (e < 1) return { n, ...World.hopped(spot(n, was, whoWas, T), b, e) };
    const q = World.settle({ n, ...b, sx: 1, sy: 1, turn: 0 }, inv(s + .5, s + .8, T)), br = Math.sin(T * 2.1 + i * 1.7) * .012; q.sy += br; q.sx -= br * .6; return q;
  }
  function one(kd, e, scale, T, pc) {
    if (e <= 0 || kd === 'foot') return; const s = STANDS[kd];
    if (RIDE[kd]) World.onCoin(0, (kd === 'plane' ? 60 + Math.sin(T * 1.7) * 10 : 0) - 24 + (kd === 'boat' ? Math.sin(T * 1.7) * 7 - 26 : 0), () => { pic(World.RIDES[kd].pic, 0, 0, scale * e, { rot: kd === 'plane' ? Math.sin(T * 1.3) * .03 : World.tiltOf(kd, 0, T) }); });
    else if (kd === 'table') World.onCoin(0, -40, () => pic('table', 0, 0, scale * e));
    else if (kd === 'icon') World.onCoin((Stage.tall && who.length > 3 ? 0 : shift(s[0])) / World.R, -16 + (Stage.tall && who.length > 3 ? 150 : 0) + (1 - Math.min(1, e)) ** 2 * 300, () => { const im = IMG['big-' + pc] || IMG['b-' + pc], z = 176 * Math.min(1, e); shade(6, 4, z * .46, z * .1, .3); if (im) g.drawImage(im, -z / 2, -z, z, z); });
    else World.onCoin(shift(s[0]) / World.R, -16, () => pic(kd, 0, 0, scale * s[2] * e));
  }
  let pc = '', pcWas = '';
  const E = T => [at(t0 + .1, t0 + .6, T, back), 1 - at(t0, t0 + .28, T)];

  // the field: types by itself until somebody takes over
  const field = $('#bill'), out = $('#bill-out'), form = $('#bill-form'), LINES = ['cab 860 with everyone', 'lunch 2640 with Priya and Dev', 'Meena paid 17200 for flights', 'boat 3000 for 4', 'rent 24000 with Ravi']; let demo = { on: true, i: 0, at: 0, next: .4 };
  function show(text, T, mine) {
    const b = readBill(text), no = !b.cost ? 'Add an amount, like “tea 60”.' : b.cost > 9999999 ? 'That’s a lot of tea. Try a smaller amount.' : b.stranger ? 'In this example your friends are Meena, Ravi, Priya and Dev.' : ''; if (no) { put($('#bill-hint'), no); out.classList.remove('in'); return; }
    put($('#bill-hint'), b.count > 5 ? 'You are five here, so it’s split by five.' : ''); was = kind; whoWas = who; pcWas = pc; kind = b.kind || 'icon'; who = b.who.length ? b.who : ['You']; pc = b.pic; bill = b; t0 = T; billT = T + .55; loadPictures(b.kind ? [`b-${b.pic}`] : [`b-${b.pic}`, `big-${b.pic}`]);
    const inn = who.includes(b.by) ? who.length : who.length + 1; out.innerHTML = `${picture(b.pic)}<span>${''}<b></b><small></small></span><strong>${rupees(b.cost)}</strong>`; $('b', out).textContent = b.what; $('small', out).textContent = `${b.by} paid, ${who.length === 1 ? 'for ' + (who[0] === 'You' ? 'you' : who[0]) : 'for ' + who.length}`; out.classList.remove('in'); void out.offsetWidth; out.classList.add('in'); if (mine) out.setAttribute('aria-live', 'polite');
  }
  const own = () => { if (demo.on) { demo.on = false; field.value = ''; field.placeholder = 'pizza 900 with Dev'; } };
  field.addEventListener('focus', own); form.addEventListener('submit', e => { e.preventDefault(); if (demo.on) own(); if (field.value.trim()) show(field.value, Stage.T, true); if (Stage.still) { t0 -= 9; billT -= 1.5; Stage.once(); } });
  $$('#bill-tries button').forEach(b => b.addEventListener('click', () => { own(); field.value = b.textContent; show(b.textContent, Stage.T, true); if (Stage.still) { t0 -= 9; billT -= 1.5; Stage.once(); } }));
  return { place, sea: T => Math.max(kind === 'boat' ? at(t0, t0 + .7, T, out3) : 0, was === 'boat' ? 1 - at(t0, t0 + .4, T) : 0),
    prop(scale, T, f, front) { if (front) return; const [a, b] = E(T); one(was, b * f, scale, T, pcWas); one(kind, a * f, scale, T, pc); },
    after(T, list, headOf, z) { if (!bill) return; const heads = Object.fromEntries(list.map(q => [q.n, headOf(q)])), parts = Object.fromEntries(CREW.map((n, i) => [n, bill.parts[i]])); World.ticket(bill, T - billT, heads, z, parts, who, 60, Stage.tall ? out.getBoundingClientRect().bottom + 6 : 0); },
    tick(T, dt) { if (!demo.on) return; demo.at += dt; const line = LINES[demo.i], n = Math.floor((demo.at - demo.next) / .055); if (n < 0) return; const s = line.slice(0, n); if (field.value !== s && n <= line.length) field.value = s; const end = demo.next + line.length * .055 + .35; if (demo.at > end && !demo.sent) { demo.sent = true; form.classList.add('press'); setTimeout(() => form.classList.remove('press'), 220); show(line, T); } if (demo.at > end + 4.4) { demo = { on: true, i: (demo.i + 1) % LINES.length, at: 0, next: .5 }; field.value = ''; } },
    rest() { field.value = LINES[1]; demo.on = false; show(LINES[1], Stage.T); t0 -= 9; billT -= 1.6; },
    leave() { if (demo.on) { demo = { on: true, i: demo.i, at: 0, next: .4 }; } } };
})();

// ---- 3. the coin, cut into shares
const Cut = (() => {
  const TOTAL = 12000, WAYS = { equal: { You: 1, Ravi: 1, Meena: 1, Dev: 1, Priya: 1 }, shares: { You: 2, Ravi: 1, Meena: 1, Dev: 1, Priya: 1 }, percent: { You: 30, Ravi: 25, Meena: 10, Dev: 20, Priya: 15 }, exact: { You: 4150, Ravi: 2480, Meena: 1620, Dev: 2000, Priya: 1750 } }, ORDER = ['equal', 'shares', 'percent', 'exact'];
  const R = Table.RING, tabs = $$('#ways button'), knobs = $('#knobs'), by = f => Object.fromEntries(R.map((n, i) => [n, f(n, i)]));
  let mode = 'equal', full = { ...WAYS.equal }, out = new Set(), now = by(() => 20), t0 = 1e9, gap = 0, auto = true, next = 4.2, held = -1, saved = null; // saved: the exact sums, while somebody is out
  const moved = by(() => -9), slot = by(() => 0); // when somebody last stepped on or off, and where they stand beside the coin
  // `full` keeps a part for everybody, also for those who are out, so that coming back brings the old part back
  const weights = () => R.map(n => out.has(n) ? 0 : full[n]), percents = () => { const s = share(100, weights()); return by((n, i) => s[i]); }, held_ = () => mode === 'percent' ? percents() : by((n, i) => weights()[i]);
  const parts = () => { const w = held_(), s = share(TOTAL, R.map(n => w[n])); return by((n, i) => s[i]); }, before = i => { for (let j = 1; j < 5; j++) { const n = R[(i - j + 5) % 5]; if (!out.has(n)) return n; } };
  const label = () => { tabs.forEach(b => b.setAttribute('aria-pressed', String(b.dataset.way === mode))); const p = percents(); $$('button', knobs).forEach((k, i) => { const a = before(i); k.hidden = out.has(R[i]) || !a; k.setAttribute('aria-label', `Between ${a} and ${R[i]}`); k.setAttribute('aria-valuenow', p[a]); k.setAttribute('aria-valuetext', `${a} ${p[a]}%`); }); if (Stage.still) settle(); };
  function pick(m, T) { mode = m; saved = null; full = { ...WAYS[m] }; for (const n of out) moved[n] = T; out.clear(); t0 = Math.min(t0, T); label(); }
  // tapped out, a friend steps off the coin; tapped again, they are back
  function toggle(n, T) { auto = false; if (out.has(n)) { out.delete(n); if (!out.size && saved) { mode = 'exact'; full = saved; saved = null; } } else { if (out.size > 2) return; if (mode === 'exact') { saved = full; const s = share(100, R.map(m => full[m])); full = by((m, i) => s[i]); mode = 'percent'; } const w = R.filter(m => out.has(m)).length; out.add(n); slot[n] = w; } moved[n] = T; label(); }
  // moving a cut takes from one neighbour what it gives to the other, in steps of five percent
  function shift(i, d) { const a = before(i), b = R[i]; if (!a || out.has(b)) return; const p = percents(), v = clamp(Math.round(d / 5) * 5, 5 - p[a], p[b] - 5); if (Math.abs(v) < 2.5) return; const all = share(100, R.map(n => full[n])); auto = false; saved = null; mode = 'percent'; full = by((n, j) => out.has(n) ? all[j] : p[n] + (n === a ? v : n === b ? -v : 0)); label(); }
  tabs.forEach(b => b.addEventListener('click', () => { auto = false; pick(b.dataset.way, Stage.T); }));
  knobs.innerHTML = R.map((n, i) => `<button role="slider" aria-valuemin="0" aria-valuemax="100" data-i="${i}"></button>`).join('');
  $$('button', knobs).forEach((k, i) => {
    k.addEventListener('pointerdown', e => { held = i; k.setPointerCapture(e.pointerId); e.preventDefault(); k.focus({ preventScroll: true }); });
    k.addEventListener('pointermove', e => { if (held !== i) return; const t = Stage.table(2), a = Math.atan2((e.clientY - t.y) / Table.Q, e.clientX - t.x), p = percents(); shift(i, wrap(a - Table.cutsFor(R.map(n => p[n]))[i]) / TAU * 100); });
    for (const n of ['pointerup', 'pointercancel']) k.addEventListener(n, () => { held = -1; });
    k.addEventListener('keydown', e => { const d = { ArrowRight: 5, ArrowUp: 5, ArrowLeft: -5, ArrowDown: -5 }[e.key]; if (d) { e.preventDefault(); shift(i, d); } });
  });
  const goal = () => { const w = held_(), all = R.reduce((a, n) => a + w[n], 0); return by(n => w[n] / all * 100); }, settle = () => { now = goal(); gap = .07; t0 = -9; for (const n of R) moved[n] = -9; Stage.once(); };
  return { get now() { return now; }, get gap() { return gap; }, get parts() { return parts(); }, toggle,
    // 0 on the coin, 1 beside it, and on the way in between
    away: (n, T) => { const e = inv(moved[n], moved[n] + .5, T); return out.has(n) ? e : 1 - e; },
    row: (n, t) => { const u = Table.unit(t) * 1.04; return Stage.tall ? { x: t.x + (slot[n] - (Math.max(1, out.size) - 1) / 2) * t.r * .56, y: Math.min(Stage.H - 10, t.y + t.r * (Table.Q + Table.EDGE) + u * 2.1), u, high: true, look: 0 } : { x: t.x - t.r * 1.13 - slot[n] * t.r * .31, y: t.y + t.r * Table.Q * (.82 + slot[n] * .10), u, high: true, look: 1 }; },
    tick(T, dt) { const w = goal(), s = 1 - Math.exp(-dt * 8); for (const n of R) now[n] += (w[n] - now[n]) * s; let j = 0; for (const n of R) if (out.has(n)) slot[n] += (j++ - slot[n]) * s; gap = .07 * at(t0 + .55, t0 + 1.05, T, back); if (auto && T > t0 + next) { next += 3.4; pick(ORDER[(ORDER.indexOf(mode) + 1) % 4], T); } const t = Stage.table(2), c = Table.cutsFor(R.map(n => now[n])), on_ = gap > .04; $$('button', knobs).forEach((k, i) => { const [x, y] = Table.spot(t, c[i], 1.0); k.style.transform = `translate(${x}px,${y + Table.EDGE * t.r * (Math.sin(c[i]) > 0 ? .5 : 0)}px) translate(-50%,-50%) scale(${on_ ? 1 : 0})`; k.classList.toggle('held', held === i); }); },
    enter(T) { t0 = T + .15; gap = 0; next = 4.2; label(); }, rest() { settle(); },
    flash(t, T) { const u = T - t0; if (u < 0 || u > .9) return; Table.cutsFor(R.map(n => now[n])).forEach((a, i) => { const h = inv(i * .05, i * .05 + .22, u), l = inv(i * .05 + .24, i * .05 + .44, u); if (h <= 0 || l >= 1) return; const [x0, y0] = Table.spot(t, a, l * 1.02), [x1, y1] = Table.spot(t, a, h * 1.02); g.lineWidth = Math.max(2, t.r * .014); g.lineCap = 'round'; g.strokeStyle = '#fff'; g.beginPath(); g.moveTo(x0, y0); g.lineTo(x1, y1); g.stroke(); }); },
    // the price is a sticker on its owner's front, so it can never lie on somebody else
    sticker(q, T, a) { const e = at(t0 + .8, t0 + 1.2, T, back) * a * (1 - this.away(q.n, T)); if (e <= .01) return; const w = held_()[q.n], sub = mode === 'shares' ? w + (w === 1 ? ' share' : ' shares') : mode === 'percent' ? w + '%' : '', z = q.u; sticker(rupees(parts()[q.n]), sub, q.x, q.y - z * .62, clamp(z * .215, 11.5, 19), e); } };
})();

// ---- 4. the bill that reads itself, and who had what
const Scan = (() => {
  const ITEMS = [['Fish thali × 2', 760, ['You', 'Dev']], ['Masala dosa', 260, ['Priya']], ['Prawn curry', 980, ['Meena', 'Ravi']], ['Lime soda × 5', 400, CREW]], TAX = 240, list = $('#receipt-rows'), paper = $('#receipt');
  let own = ITEMS.map(() => []), t0 = 1e9, touched = false, given = 0, glad = {}, at_ = Table.DISH.map(([x, y]) => ({ x, y }));
  list.innerHTML = ITEMS.map(([n, c], i) => `<li><span>${n}</span><b>${rupees(c)}</b><div role="group" aria-label="Who had ${n}">${CREW.map(m => `<button data-i="${i}" data-n="${m}" aria-pressed="false" aria-label="${m}">${face(m)}</button>`).join('')}</div></li>`).join('') + `<li class="tax"><span>Tax</span><b>${rupees(TAX)}</b></li><li class="total"><span>Total</span><b>${rupees(ITEMS.reduce((a, x) => a + x[1], TAX))}</b></li>`;
  const draw = () => $$('button', list).forEach(b => b.setAttribute('aria-pressed', String(own[b.dataset.i].includes(b.dataset.n))));
  list.addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; if (!touched) { touched = true; own = ITEMS.map((x, i) => i < given ? own[i] : x[2].slice()); given = 4; } const o = own[b.dataset.i], n = b.dataset.n; if (o.includes(n)) { if (o.length > 1) o.splice(o.indexOf(n), 1); } else { o.push(n); glad[n] = Stage.T; } draw(); if (Stage.still) Stage.once(); });
  const sums = () => { const s = Object.fromEntries(CREW.map(n => [n, 0])); ITEMS.forEach(([, c], i) => { if (own[i].length) share(c, CREW.map(n => own[i].includes(n) ? 1 : 0)).forEach((v, j) => { s[CREW[j]] += v; }); }); const some = own.filter((o, i) => o.length).length, had = CREW.map(n => s[n]); if (some === 4) share(TAX, had).forEach((v, j) => { s[CREW[j]] += v; }); return s; };
  const shown = {};
  return { get total() { return Math.round(CREW.reduce((a, n) => a + shown[n], 0)); }, happy: (n, T) => T - (glad[n] ?? -9) < .8, dishAt: i => at_[i], served: (i, T, coming) => coming ? 1 : 1,
    enter(T) { if (touched) return; t0 = T; given = 0; own = ITEMS.map(() => []); draw(); paper.classList.remove('read'); void paper.offsetWidth; paper.classList.add('read'); },
    rest() { own = ITEMS.map(x => x[2].slice()); draw(); paper.classList.add('still'); Object.assign(shown, sums()); },
    tick(T, dt) { const u = T - t0; if (!touched && u > 0) { const n = clamp(Math.floor((u - 1.9) / .75) + 1, 0, 4); if (n > given) { given = n; own[n - 1] = ITEMS[n - 1][2].slice(); own[n - 1].forEach(m => { glad[m] = T; }); draw(); } if (u > 9.5) { this.enter(T); } } $$('li', list).forEach((l, i) => l.classList.toggle('got', u > .35 + i * .17 || touched));
      ITEMS.forEach((_, i) => { const o = own[i], q = at_[i], h = Table.DISH[i]; let x = h[0], y = h[1]; if (o.length && o.length < 5) { x = 0; y = 0; for (const n of o) { x += Math.cos(Table.DINERS[n] * RAD); y += Math.sin(Table.DINERS[n] * RAD); } x = x / o.length * .52 + h[0] * .10; y = y / o.length * .34 + .26; } else if (o.length === 5) { x = 0; y = .70; } q.x += (x - q.x) * (1 - Math.exp(-dt * 7)); q.y += (y - q.y) * (1 - Math.exp(-dt * 7)); });
      const s = sums(); for (const n of CREW) { const v = shown[n] ?? 0; shown[n] = Math.abs(s[n] - v) < 1 ? s[n] : v + (s[n] - v) * (1 - Math.exp(-dt * 10)); } },
    after(f, headOf, T, z, a) { for (const n of CREW) if (shown[n] >= 1) { const h = headOf(f[n]); tag(rupees(shown[n]), h.x, h.y - 5 * z, 14.5 * z, { e: a }); } } };
})();

// ---- 5. a knot of debts, and the few payments that undo it
const Knot = (() => {
  const TRIP = [['Ravi', 860], ['Meena', 17200], ['You', 12000], ['Priya', 2640], ['Dev', 3000], ['Ravi', 1800]].map(([by, cost]) => ({ by, cost })), COL = ['#E8784D', '#F1E6D7', '#7CC29A', '#E9C48F', '#F0B94A', '#A8CFC9', '#E3A597', '#FFFFFF', '#D8553A', '#B6D48A'];
  let ropes = [], pays = [], phase = 'none', t0 = 0, auto = true, seed = 0; const btn = $('#untangle'), list = $('#knot-pays'), N = $('#knot-n'), M = $('#knot-m');
  const mess = T => { let bills = TRIP; if (seed) { const r = i => rnd(seed * 31 + i); do { bills = CREW.map((by, i) => ({ by, cost: Math.round((300 + r(i) ** 2 * 9000) / 10) * 10 })); seed++; } while (fewest(balances(bills)).length > 3 || pairs(bills).length < 9); } seed++;
    pays = fewest(balances(bills)); ropes = pairs(bills).map((q, i) => ({ ...q, c: COL[i % 10], s: T + .15 + i * .09, keep: pays.findIndex(y => (y.from === q.from && y.to === q.to) || (y.from === q.to && y.to === q.from)), pts: null, go: 0 })); for (const [i, y] of pays.entries()) if (!ropes.some(r => r.keep === i)) ropes.push({ from: y.from, to: y.to, sum: y.sum, c: COL[i + 6], s: 1e9, keep: i, extra: true, pts: null, go: 0 }); phase = 'mess'; t0 = T; label(); };
  const label = () => { put(btn, phase === 'mess' ? 'Untangle' : 'Mix again'); list.innerHTML = phase === 'mess' ? '' : pays.map((y, i) => `<li style="--i:${i}">${face(y.from)}<span>${y.from === 'You' ? 'You pay' : y.from + ' pays'} ${y.to === 'You' ? 'you' : y.to}</span><strong>${rupees(y.sum)}</strong><i class="tick"></i></li>`).join(''); };
  function few(T) { phase = 'few'; t0 = T; let i = 0; for (const r of ropes) { if (r.keep < 0) r.go = T + i++ * .13; if (r.extra) r.s = T + .5; } label(); }
  btn.addEventListener('click', () => { auto = false; phase === 'mess' ? few(Stage.T) : mess(Stage.T); if (Stage.still) { ropes.forEach(r => { r.s = -9; if (r.go) r.go = -9; }); t0 -= 9; for (let i = 0; i < 60; i++) Stage.once(); } });
  const count = T => phase === 'mess' ? ropes.filter(r => !r.extra && T > r.s + .1).length : ropes.filter(r => (r.keep >= 0) || T < r.go + .1).length, paidAt = i => t0 + 3.4 + i * .6;
  return { even: T => phase === 'few' && T > paidAt(pays.length) - .1 && T < paidAt(pays.length) + 2.2,
    enter(T) { seed = 0; auto = true; mess(T); }, rest() { seed = 0; mess(-20); few(-19); ropes.forEach(r => { r.s = -20; if (r.go) r.go = -19; }); t0 = Stage.T + 60; $$('li', list).forEach(l => l.classList.add('in')); },
    tick(T) { if (phase === 'none') return; if (phase === 'mess' && auto && T > t0 + 3.1) few(T); if (phase === 'few' && auto && T > paidAt(pays.length) + 2.8) mess(T); put(N, String(phase === 'mess' ? Math.max(2, count(T)) : ropes.filter(r => !r.extra).length)); put(M, String(pays.length)); btn.parentElement.parentElement.classList.toggle('few', phase === 'few'); $$('li', list).forEach((l, i) => l.classList.toggle('done', T > paidAt(i) + .45)); },
    draw(f, T, alpha, mouse) { if (alpha <= 0) return; on(() => { g.globalAlpha = alpha; for (const r of ropes) { const a = f[r.from], b = f[r.to], grow = inv(r.s, r.s + .35, T); if (!a || !b || grow <= 0) { r.pts = null; continue; } const gone = r.go ? inv(r.go, r.go + .32, T) : r.keep >= 0 && phase === 'few' ? inv(paidAt(r.keep), paidAt(r.keep) + .5, T) : 0; if (gone >= 1) { r.pts = null; continue; } const hand = q => ({ x: q.x, y: q.y - q.u * .92 }), tight = r.keep >= 0 && phase === 'few' ? at(t0 + 1.1, t0 + 1.7, T) : 0, P = Table.hang(r, hand(a), hand(b), mix(1.20, 1.015, tight), mouse), n = P.length, i0 = Math.floor(gone * gone * (n - 1)), i1 = Math.max(i0 + 1, Math.ceil(grow * (n - 1))); yarn(P.slice(i0, i1 + 1), r.c, a.u * mix(.075, .095, tight)); if (r.keep >= 0 && phase === 'few') { const u = gone; if (u > 0 && u < 1) { const q = P[Math.min(n - 1, Math.round((pays[r.keep].from === r.from ? u : 1 - u) * (n - 1)))]; pic('sun', q.x, q.y + a.u * .25, a.u * .22); } } } }); },
    after(f, headOf, T, z) { if (phase !== 'few' || Stage.tall) return; for (const r of ropes) if (r.keep >= 0 && r.pts) { const m = r.pts[Math.floor(r.pts.length / 2)], e = at(t0 + 1.6 + r.keep * .1, t0 + 1.9 + r.keep * .1, T, back) * (1 - at(paidAt(r.keep) - .2, paidAt(r.keep), T)); if (e > 0) tag(rupees(pays[r.keep].sum), m.x, m.y + 15 * z, 15 * z, { e, tip: false }); } } };
})();

// ---- 6. paying in your own app
const Pay = (() => {
  const phone = $('#phone'), STEPS = ['sheet', 'app', 'back', 'done']; let step = 'sheet', t0 = 1e9, auto = true, flew = -9;
  const to = (s, T) => { step = s; t0 = T; phone.dataset.step = s; $$('.screen', phone).forEach(x => { x.inert = x.dataset.s !== s; }); if (s === 'done') flew = T; };
  $$('[data-to]', phone).forEach(b => b.addEventListener('click', e => { if (e.isTrusted) auto = false; to(b.dataset.to, Stage.T); if (Stage.still) { flew -= 9; Stage.once(); } }));
  return { landed: T => step === 'done' && T > flew + 1.1 && T < flew + 3.4,
    enter(T) { auto = true; to('sheet', T); }, rest() { to('sheet', 0); },
    tick(T) { if (!auto || t0 > 1e8) return; const u = T - t0, [wait, next] = { sheet: [2.2, 'app'], app: [2.0, 'back'], back: [1.7, 'done'], done: [4.4, 'sheet'] }[step]; phone.classList.toggle('tap', u > wait - .45 && step !== 'done' && step !== 'app'); if (u > wait) to(next, T); },
    coin(f, headOf, T, tall, W, H) { const u = T - flew; if (step !== 'done' || u < 0 || u > 1.25) { if (step === 'done') return; const h = headOf(f.You), b = Math.sin(T * 2.4) * 5; on(() => { g.translate(h.x, h.y - f.You.u * .62 + b); g.scale(Math.cos(T * 1.6), 1); pic('sun', 0, f.You.u * .5, f.You.u * .42); }); return; } const r = $('#phone').getBoundingClientRect(), a = headOf(f.You), b = headOf(f.Meena), x1 = r.left + r.width / 2, y1 = r.top + r.height * .42, first = u < .6, e = first ? inv(0, .55, u) : inv(.62, 1.2, u), x = first ? mix(a.x, x1, e) : mix(x1, b.x, e), y = (first ? mix(a.y - f.You.u * .3, y1, e) : mix(y1, b.y - f.You.u * .3, e)) - H * .10 * 4 * e * (1 - e); on(() => { g.translate(x, y); g.scale(Math.cos(u * 14), 1); pic('sun', 0, f.You.u * .5, f.You.u * .42); }); } };
})();

// ---- 7. what only you can see, until you want to show it
const Camp = (() => {
  const box = $('#yours'), btn = $('#show'), moonBtn = $('#moon'); let shown = false, // in the app a debt that was shown stays shown; here the sun starts the scene again
    t1 = -99, t2 = -99;
  const day = T => { const a = at(t1, t1 + 1.7, T), b = at(t2, t2 + 1.4, T); return shown ? a : 1 - b; };
  const flip = () => { shown = !shown; if (shown) t1 = Stage.T; else t2 = Stage.T; if (Stage.still) { t1 -= 9; t2 -= 9; Stage.once(); } label(); };
  const label = () => { box.classList.toggle('shown', shown); btn.disabled = shown; put($('span', btn), shown ? 'Shown' : 'Let Dev see it'); put($('#yours-who'), shown ? 'Dev sees it too' : 'Only you see this'); moonBtn.setAttribute('aria-label', shown ? 'Play it again' : 'Let Dev see it'); };
  btn.addEventListener('click', flip); moonBtn.addEventListener('click', flip);
  const moon = (W, H, tall) => tall ? { x: W * .86, y: H * (H < 700 ? .59 : .512), r: Math.min(W * .085, 46) } : { x: W * .84, y: H * .27, r: Math.min(H * .095, 84) };
  return { day: T => shown ? at(t1, t1 + 1.7, T) : t2 < 0 ? 0 : 1 - at(t2, t2 + 1.4, T), saw: T => shown && T > t1 + 1.5 && T < t1 + 3.6, moon, enter() { }, leave() { if (shown) { shown = false; t2 = Stage.T - 9; label(); } },
    size(W, H, tall) { const m = moon(W, H, tall); moonBtn.style.cssText = `left:${m.x}px;top:${m.y}px;width:${m.r * 2.2}px;height:${m.r * 2.2}px`; },
    after(f, headOf, T, z) { const d = this.day(T), h = headOf(f.Dev); if (d < .35) for (let i = 0; i < 3; i++) { const u = (T * .45 + i / 3) % 1; on(() => { g.globalAlpha = Math.sin(Math.PI * u) * (1 - d / .35) * .9; g.translate(h.x + f.Dev.u * (.35 + u * .5), h.y - f.Dev.u * u * .9 + f.Dev.u * .2); g.rotate(.2); say('z', 0, 0, f.Dev.u * (.24 + u * .2), '#F3EADC', { font: WIDE }); }); } const e = shown ? at(t1 + 1.6, t1 + 2.0, T, back) : 0; if (e > 0) tag('You lent me ₹500', h.x, h.y - 6 * z, 15 * z, { e }); } };
})();

// ---- 8. small change
const Change = (() => {
  const LIST = [['repeat', 'rust', 'Rent repeats', 'Set it once. It adds itself every month.'], ['piggy-bank', 'sun', 'One pot', 'Everyone puts in once. Tea and tips come out of it.'], ['wifi-off', 'teal', 'No signal', 'Keep adding on the boat. It catches up on land.'], ['globe', 'sand', 'Any currency', 'Pay in baht, settle in rupees.'], ['percent', 'sun', 'Interest', 'Give a friend 30 days. It only starts after that.'], ['link', 'teal', 'Join by link', 'Friends open a link, and you let them in.'], ['bell', 'sand', 'Kind reminders', 'Splitlr writes them, so you don’t have to.'], ['fingerprint', 'rust', 'Locked', 'Opens with your finger, if you like.']];
  const box = $('#coins'), glad = {}; let k = 0;
  box.innerHTML = LIST.map(([s, c, t, d]) => `<li><button class="coin ${c}" aria-expanded="false"><span class="flip"><img src="img/c-${s}.webp" alt="" loading="lazy" width="150" height="150"><span class="rear"><img src="img/c-${c}.webp" alt="" loading="lazy" width="150" height="150"><em>${d}</em></span></span><b>${t}</b></button></li>`).join('');
  box.addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; const open = b.getAttribute('aria-expanded') !== 'true'; $$('button', box).forEach(x => x.setAttribute('aria-expanded', String(x === b && open))); put($('#coin-note'), open && Stage.tall ? $('em', b).textContent : 'Turn a coin.'); if (open) { const n = World.WHO[k++ * 2 % 5]; glad[n] = Stage.T; Stage.tap(n); } });
  // on the way in they come out of the moon, on the way out they melt into one coin
  const li = $$('li', box); let spots = [], clear = true;
  const measure = () => { spots = $$('.flip', box).map(f => ({ x: box.offsetLeft + f.offsetLeft + f.offsetWidth / 2, y: box.offsetTop + f.offsetTop + f.offsetHeight / 2, r: f.offsetHeight / 2 })); };
  function fly(p, W, H, tall) {
    if (p <= 6 || p >= 8 || Math.abs(p - 7) < .002) { if (!clear) { clear = true; li.forEach(l => { l.style.cssText = ''; }); } return; }
    if (clear) measure(); clear = false; const f = p < 7 ? p - 6 : p - 7, m = Camp.moon(W, H, tall);
    li.forEach((l, i) => { const s = spots[i]; let x, y, e, z, a, t;
      if (p < 7) { e = at(.20 + i * .045, .70 + i * .040, f, io3); x = mix(m.x, s.x, e); y = mix(m.y, s.y, e) + H * .10 * Math.sin(Math.PI * e) - s.y - (1 - f) * H; z = mix(.3, 1, e); a = at(.18 + i * .045, .24 + i * .045, f); t = at(.8, 1, e); }
      else { e = at(.03 + i * .04, .46 + i * .038, f, io3); x = mix(s.x, W / 2, e); y = mix(s.y, H * .45, e) - H * .10 * Math.sin(Math.PI * e) - s.y + f * H; z = mix(1, .34, e); a = 1 - at(.93, 1, e); t = 1 - at(0, .18, f); }
      l.style.cssText = `transform-origin:50% ${s.r}px;transform:translate(${(x - s.x).toFixed(1)}px,${y.toFixed(1)}px) scale(${z.toFixed(3)}) rotate(${((1 - (p < 7 ? e : 1 - e)) * (i % 2 ? 160 : -160)).toFixed(1)}deg);opacity:${a.toFixed(3)};--label:${t.toFixed(3)}`; });
  }
  return { glad: (n, T) => T - (glad[n] ?? -9) < 1.4, fly };
})();

// ---- 9. one coin, cut: the logo
const End = (() => {
  const paths = NAME.map(([, d]) => new Path2D(d)), SEATS = { You: [0, 24.5, 72.4], Meena: [1, 105, 53.8], Ravi: [2, 165.2, 72.4], Priya: [4, 226, 68], Dev: [6, 302, 53.8] }; let t0 = 1e9;
  const geo = (W, H, tall) => { const z = tall ? Math.min(W * .70 / NAME_WIDTH, H * .00135) : Math.min(W * .46 / NAME_WIDTH, H * .0030), mark = 33.5 * 1.5 * z / 1.341, w = NAME_WIDTH * z, gapW = mark * 2.1; return tall ? { z, x: W / 2 - w / 2, y: H * .49, mx: W / 2, my: H * .49 - 205 * z, r: mark * 1.2 } : { z, x: W / 2 - (w - gapW) / 2 + 6 * z, y: H * .50, mx: W / 2 - (w - gapW) / 2 - mark * 1.05, my: H * .50 - 36.2 * z, r: mark }; };
  return { glad: T => T - t0 > 2.3 && T - t0 < 4.6,
    place(n, T, W, H, tall) { // they come up from below once the name is there, and land on its letters
      const q = geo(W, H, tall), [, x, h] = SEATS[n], i = Object.keys(SEATS).indexOf(n), s = t0 + 1.55 + [2, 1, 3, 0, 4][i] * .11, e = inv(s, s + .72, T), l = inv(s + .72, s + 1.05, T), X = q.x + x * q.z, Y = q.y - h * q.z + q.z * .6, u = q.z * (tall ? 31 : 30), from = { x: W / 2 + (X - W / 2) * 1.5, y: H * 1.45 };
      if (e < 1) return { x: mix(from.x, X, e), y: mix(from.y, Y, e) - H * .42 * 4 * e * (1 - e), u, rot: (1 - e) * (X > W / 2 ? .5 : -.5), sy: 1.06, sx: .97, a: 1 };
      const w = l < 1 ? Math.sin(l * Math.PI * 2.2) * (1 - l) * .17 : 0; return { x: X, y: Y, u, rot: 0, sy: 1 - w, sx: 1 + w * .6, a: 1 }; },
    enter(T) { t0 = T; }, leave() { t0 = 1e9; }, rest() { t0 = -99; },
    paint(T, W, H, tall, up) { const q = geo(W, H, tall), u = T - t0, r0 = Math.min(W, H) * .26 * mix(.34, 1, up), cut = u >= .42, t = clamp((u - .42) / .9) * 1.5, sl = cut ? 1 - Math.exp(-7.5 * t) * Math.cos(12.5 * t) : 0, flat = at(.5, .85, u), go = at(.62, 1.35, u, x => x < .5 ? 16 * x ** 5 : 1 - (-2 * x + 2) ** 5 / 2), r = mix(r0, q.r, go), X = mix(W / 2, q.mx, go), Y = mix(H * .45, q.my, go);
      if (go > .02) on(() => { if (!tall) { const e = X + r * .18, tn = Math.tan(LEAN); g.beginPath(); g.moveTo(e + tn * 900, Y - 900); g.lineTo(W + 900, Y - 900); g.lineTo(W + 900, Y + 900); g.lineTo(e - tn * 900, Y + 900); g.clip(); } paths.forEach((d, i) => { const e = at(.85 + (6 - i) * .03, 1.45 + (6 - i) * .02, u, out5); if (e <= 0) return; g.save(); if (tall) { g.globalAlpha = e; g.translate(q.x, q.y + (1 - e) * 40); } else g.translate(q.x - (NAME_WIDTH * q.z + r * 2) * (1 - e), q.y); g.scale(q.z, q.z); g.fillStyle = '#F5F1ED'; g.fill(d); g.restore(); }); });
      on(() => { g.globalAlpha = clamp(up * 4); g.translate(X, Y); const stone = () => pic('moon', 0, r, r / 1.5); if (!cut) stone(); else for (const s of [-1, 1]) on(() => { const U = [Math.sin(LEAN), -Math.cos(LEAN)]; g.translate(-U[0] * r * .418 * sl * s, -U[1] * r * .418 * sl * s); const a = Math.atan2(U[1], U[0]), d = Math.asin(.0896); g.beginPath(); g.arc(0, 0, r, a + s * d, a + s * (Math.PI - d), s < 0); g.closePath(); if (flat < 1) on(() => { g.clip(); stone(); }); g.globalAlpha *= flat; g.fillStyle = '#F5F1ED'; g.fill(); }); });
      const b = inv(.26, .54, u); if (b > 0 && b < 1) on(() => { g.translate(W / 2, H * .45); g.rotate(LEAN); g.fillStyle = '#fff'; const h = out3(clamp(b / .6)), l = clamp((b - .3) / .7), L = Math.max(W, H) * .8; g.fillRect(-2, mix(-L, L, l), 4, mix(-L, L, h) - mix(-L, L, l)); }); },
    after() { } };
})();

// ---- which page is on, the rail, the colours of the header
const Pages = (() => {
  const all = $$('.page'), rail = $('#rail'), root = document.documentElement, PARTS = [null, Typed, Cut, Scan, Knot, Pay, Camp, null, End]; let cur = -1, tone = '', was = [0, 1];
  rail.innerHTML = all.map((s, i) => `<button aria-label="${s.dataset.name}"><span>${s.dataset.name}</span></button>`).join(''); $$('button', rail).forEach((b, i) => b.addEventListener('click', () => Stage.go(i)));
  document.addEventListener('click', e => { const b = e.target.closest('[data-go]'); if (b) { e.preventDefault(); Stage.go(+b.dataset.go); } });
  const toneOf = (n, T, t) => n === 0 ? (t > 31.6 && t < 49.7 ? 'light' : 'dark') : n === 6 ? (Camp.day(T) > .5 ? 'dark' : 'light') : [2, 4, 8].includes(n) ? 'light' : 'dark';
  return { size(W, H, tall) { Camp.size(W, H, tall); Card.bottom = $('#live').getBoundingClientRect().bottom + Math.max(0, $('#pages').scrollTop); },
    tapped(n, who) { if (n === 2) Cut.toggle(who, Stage.T); },
    tick(p, T, t, dt) {
      const n = Math.round(p), near = Math.abs(p - n) < .08; if (p < .6) Card.tick(t, dt, p);
      if (n !== cur && (near || Stage.still)) { PARTS[cur]?.leave?.(T); cur = n; Stage.still ? PARTS[n]?.rest?.(T) : PARTS[n]?.enter?.(T); all.forEach((s, i) => { s.classList.toggle('on', i === n); }); $$('button', rail).forEach((b, i) => b.setAttribute('aria-current', i === n ? 'true' : 'false')); }
      for (const m of new Set([Math.floor(p), Math.ceil(p)])) PARTS[m]?.tick?.(T, dt);
      const f0 = Math.floor(p), out = Stage.still ? 1 : 1 - at(.03, .30, p - f0); if (out !== was[1] || f0 !== was[0]) { if (was[0] !== f0) all[was[0]]?.style.removeProperty('--out'); all[f0].style.setProperty('--out', out.toFixed(3)); was = [f0, out]; }
      Change.fly(Stage.still ? 7 : p, Stage.W, Stage.H, Stage.tall);
      const c = toneOf(n, T, t); if (c !== tone) { tone = c; root.classList.toggle('light', c === 'light'); }
      root.classList.toggle('left', p > .3);
    } };
})();
