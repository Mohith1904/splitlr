// The coin lying down, seen a little from above. It gets cut into shares, becomes a lunch table, and holds a knot of threads.
const Table = (() => {
  const Q = Math.sin(26 * RAD), EDGE = .467 / 3.4; // how flat a circle looks from here, and how thick the coin is for its size
  const spot = (t, a, d = 1) => [t.x + Math.cos(a) * d * t.r, t.y + Math.sin(a) * d * t.r * Q]; // 90° points at you
  const unit = t => t.r / 3.4;

  const shadow = (t, a = 1) => { shade(t.x + t.r * .10, t.y + t.r * (EDGE + .05), t.r * 1.28, t.r * Q * 1.32, .42 * a); };
  const whole = (t, a = 1) => pic('lying', t.x, t.y + EDGE * t.r, unit(t), { a });

  // one slice: its piece of the top, the outside wall under it, and the two faces the cut has opened
  function slice(t, a0, a1, gap) {
    const m = (a0 + a1) / 2, dx = Math.cos(m) * gap, dy = Math.sin(m) * gap * Q, h = EDGE * t.r, c = { x: t.x + dx, y: t.y + dy, r: t.r }, E = (a, d = 1.012) => spot(c, a, d);
    const face = (a, side) => { // side: which way this face looks
      if (Math.cos(a) * side <= 0) return; const [x, y] = E(a, .995), lit = -Math.sin(a) * side, q = g.createLinearGradient(c.x, c.y, x, y);
      q.addColorStop(0, blend('#A3836A', '#D9BFA3', .5 + lit * .5)); q.addColorStop(1, blend('#B79678', '#E6CFB6', .5 + lit * .5)); g.fillStyle = q; g.beginPath(); g.moveTo(c.x, c.y); g.lineTo(x, y); g.lineTo(x, y + h * .97); g.lineTo(c.x, c.y + h * .97); g.closePath(); g.fill();
      g.strokeStyle = 'rgba(255,248,238,.55)'; g.lineWidth = Math.max(1, t.r * .006); g.beginPath(); g.moveTo(c.x, c.y); g.lineTo(x, y); g.stroke();
    };
    face(a0, -1); face(a1, 1);
    on(() => {
      const n = Math.max(6, Math.ceil((a1 - a0) / .06)); g.beginPath(); g.moveTo(c.x, c.y); let was = null;
      for (let i = 0; i <= n; i++) { const a = mix(a0, a1, i / n), low = Math.sin(a) > 0, [x, y] = E(a); if (i === 0) { g.lineTo(x, y); if (low) g.lineTo(x, y + h * 1.06); } else { if (was !== low) { const s = Math.round(a / Math.PI) * Math.PI, [sx, sy] = E(s); g.lineTo(sx, was ? sy + h * 1.06 : sy); g.lineTo(sx, low ? sy + h * 1.06 : sy); } g.lineTo(x, low ? y + h * 1.06 : y); if (i === n && low) g.lineTo(x, y); } was = low; }
      g.closePath(); g.clip(); whole(c);
    });
  }
  // cuts are angles going round, the last slice ends where the first begins
  function pie(t, cuts, gap) { const list = cuts.map((a, i) => [a, i + 1 < cuts.length ? cuts[i + 1] : cuts[0] + TAU]); list.sort((a, b) => Math.sin((a[0] + a[1]) / 2) - Math.sin((b[0] + b[1]) / 2)); for (const [a, b] of list) if (b - a > .03) slice(t, a, b, gap); }
  // the first friend of the ring sits right in front
  const cutsFor = w => { const all = w.reduce((a, b) => a + b, 0), out = []; let a = Math.PI / 2 - w[0] / all * Math.PI; for (const v of w) { out.push(a); a += v / all * TAU; } return out; };

  // where friends stand: on the middle of their slice, along the back of the lunch table, or in a ring for the threads
  const RING = ['You', 'Ravi', 'Meena', 'Dev', 'Priya']; // clockwise on the screen, starting in front
  const seat = (t, a, d, gap = 0) => { const [x, y] = spot(t, a, d); return { x: x + Math.cos(a) * gap, y: y + Math.sin(a) * gap * Q, u: unit(t) * 1.1, high: true, look: Math.abs(Math.cos(a)) < .5 ? 0 : Math.cos(a) > 0 ? -1 : 1 }; };
  const DINERS = { Ravi: -166, Meena: -127, You: -90, Dev: -53, Priya: -14 };
  const DISH = [[-.44, .26], [-.16, .46], [.18, .46], [.46, .26]];

  // threads between friends, in screen pixels
  function hang(r, A, B, slack, mouse) {
    const n = 14; if (!r.pts) r.pts = Array.from({ length: n }, (_, i) => { const u = i / (n - 1), x = mix(A.x, B.x, u), y = mix(A.y, B.y, u); return { x, y, px: x, py: y }; });
    const P = r.pts, seg = Math.hypot(B.x - A.x, B.y - A.y) * slack / (n - 1);
    for (let q = 0; q < 2; q++) {
      for (let i = 1; i < n - 1; i++) { const p = P[i], vx = (p.x - p.px) * .95, vy = (p.y - p.py) * .95 + .30; p.px = p.x; p.py = p.y; p.x += clamp(vx, -24, 24); p.y += clamp(vy, -24, 24); const mx = mouse.x - p.x, my = mouse.y - p.y, md = Math.hypot(mx, my) || 1; if (md < 54) { p.x -= mx / md * (54 - md) * .3; p.y -= my / md * (54 - md) * .3; } }
      for (let it = 0; it < 8; it++) { Object.assign(P[0], { x: A.x, y: A.y }); Object.assign(P[n - 1], { x: B.x, y: B.y }); for (let i = 0; i < n - 1; i++) { const p = P[i], o = P[i + 1], dx = o.x - p.x, dy = o.y - p.y, l = Math.hypot(dx, dy) || 1, f = (l - seg) / l * (l > seg ? .5 : .1); if (i) { p.x += dx * f; p.y += dy * f; } if (i < n - 2) { o.x -= dx * f; o.y -= dy * f; } } }
    }
    return P;
  }
  return { Q, EDGE, RING, DINERS, DISH, spot, unit, shadow, whole, pie, cutsFor, seat, hang };
})();
