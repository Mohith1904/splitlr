// Small helpers for everything that moves: time, colours, pictures.
const TAU = Math.PI * 2, RAD = Math.PI / 180, LEAN = 24 * RAD; // LEAN is the slant of the cut in the logo
const clamp = (v, a = 0, b = 1) => v < a ? a : v > b ? b : v;
const mix = (a, b, t) => a + (b - a) * t;
const inv = (a, b, v) => clamp((v - a) / (b - a));
const io = t => t * t * (3 - 2 * t), io3 = t => t < .5 ? 4 * t ** 3 : 1 - (-2 * t + 2) ** 3 / 2, out3 = t => 1 - (1 - t) ** 3, out5 = t => 1 - (1 - t) ** 5;
const back = t => 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2; // a little too far, then home
const at = (a, b, v, ease = io) => ease(inv(a, b, v));
const hump = (a, b, v) => Math.sin(Math.PI * inv(a, b, v));
const wrap = a => ((a + Math.PI) % TAU + TAU) % TAU - Math.PI;
const rnd = i => { const x = Math.sin(i * 127.1 + 3.7) * 43758.5453; return x - Math.floor(x); }; // the same "random" number every time

const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
const blend = (a, b, t) => { const p = hex(a), q = hex(b); return '#' + p.map((v, i) => Math.round(mix(v, q[i], t)).toString(16).padStart(2, '0')).join(''); };
const keyed = (keys, t, f) => { let i = 0; while (i < keys.length - 2 && t > keys[i + 1][0]) i++; return f(keys[i], keys[i + 1], io(inv(keys[i][0], keys[i + 1][0], t))); };

// ---- pictures. All of them are drawn to one scale (150 pixels to a unit) and know where their feet are.
const PPU = 150, IMG = {}, SMALL = {};
const loadPictures = names => Promise.all(names.filter(n => !(n in IMG)).map(async n => {
  IMG[n] = null;
  const i = new Image(); i.src = `img/${n.replace('@', '_high').replace('+', '_r')}.webp`;
  try { await i.decode(); } catch { return; }
  IMG[n] = i;
  if (PICTURES[n] && i.width > 200) { // half the size, for when the whole coin is in sight: sharper and quicker than shrinking every time
    const c = document.createElement('canvas'); c.width = Math.ceil(i.width / 2); c.height = Math.ceil(i.height / 2);
    const q = c.getContext('2d'); q.imageSmoothingQuality = 'high'; q.drawImage(i, 0, 0, i.width / 2, i.height / 2); SMALL[n] = c; if (self.createImageBitmap) createImageBitmap(c).then(b => { SMALL[n] = b; });
  }
}));

if (!CanvasRenderingContext2D.prototype.roundRect) CanvasRenderingContext2D.prototype.roundRect = function (x, y, w, h, r) { r = Math.min(r, w / 2, h / 2); this.moveTo(x + r, y); this.arcTo(x + w, y, x + w, y + h, r); this.arcTo(x + w, y + h, x, y + h, r); this.arcTo(x, y + h, x, y, r); this.arcTo(x, y, x + w, y, r); this.closePath(); }; // for older phones

let g = null; // the canvas everybody paints on
const on = f => { g.save(); f(); g.restore(); };

// Draws a picture with its feet at x, y. `z` is the size of one unit in pixels (or whatever the canvas is scaled to).
function pic(n, x, y, z, { rot = 0, sx = 1, sy = 1, a = 1, tiny = false } = {}) {
  const im = IMG[n], m = PICTURES[n];
  if (!im || !m || a <= 0 || z <= 0) return;
  g.save(); if (a < 1) g.globalAlpha *= a;
  g.translate(x, y); if (rot) g.rotate(rot); g.scale(z / PPU * sx, z / PPU * sy);
  g.drawImage(tiny && SMALL[n] || im, -m[2], -m[3], m[0], m[1]); g.restore();
}

const shade = (x, y, rx, ry, a, c = '48,30,18') => { // a soft shadow on the ground
  if (a <= 0 || rx <= 0) return;
  g.save(); g.translate(x, y); g.scale(1, ry / rx);
  const q = g.createRadialGradient(0, 0, 0, 0, 0, rx); q.addColorStop(0, `rgba(${c},${a})`); q.addColorStop(.55, `rgba(${c},${a * .5})`); q.addColorStop(1, `rgba(${c},0)`);
  g.fillStyle = q; g.beginPath(); g.arc(0, 0, rx, 0, TAU); g.fill(); g.restore();
};

const WIDE = '"Archivo Wide", Archivo, sans-serif', TEXT = 'Archivo, sans-serif';
const say = (t, x, y, size, col, { font = TEXT, weight = 600, align = 'center' } = {}) => { g.font = `${weight} ${size}px ${font}`; g.textAlign = align; g.textBaseline = 'alphabetic'; g.fillStyle = col; g.fillText(t, x, y); };
const textWidth = (t, size, { font = TEXT, weight = 600 } = {}) => { g.font = `${weight} ${size}px ${font}`; return g.measureText(t).width; };

// A white tag with an amount, its point at x, y.
function tag(t, x, y, size, { e = 1, bg = '#FFFFFF', ink = '#141213', rot = 0, font = TEXT, tip = true } = {}) {
  if (e <= 0) return;
  g.save(); g.translate(x, y); g.rotate(rot); g.scale(e, e);
  const w = textWidth(t, size, { font }) + size * 1.25, h = size * 1.75, r = h / 2, up = tip ? size * .42 : 0;
  g.shadowColor = 'rgba(40,24,14,.24)'; g.shadowBlur = size * .8; g.shadowOffsetY = size * .28;
  g.fillStyle = bg; g.beginPath(); g.roundRect(-w / 2, -h - up, w, h, r);
  if (tip) { g.moveTo(-up, -up - 1); g.lineTo(up, -up - 1); g.lineTo(0, 0); }
  g.fill(); g.shadowColor = 'transparent';
  say(t, 0, -up - h * .33, size, ink, { font }); g.restore();
}

// A small white label with one or two lines, its middle at x, y.
function sticker(t, sub, x, y, size, e = 1) {
  g.save(); g.translate(x, y); g.scale(e, e); const w = Math.max(textWidth(t, size), sub ? textWidth(sub, size * .78, { weight: 500 }) : 0) + size * 1.1, h = size * (sub ? 2.5 : 1.75);
  g.shadowColor = 'rgba(30,18,10,.28)'; g.shadowBlur = size * .6; g.shadowOffsetY = size * .22; g.fillStyle = '#fff'; g.beginPath(); g.roundRect(-w / 2, -h / 2, w, h, size * .8); g.fill(); g.shadowColor = 'transparent';
  if (sub) { say(t, 0, -size * .08, size, '#141213'); say(sub, 0, size * .84, size * .78, '#5F5248', { weight: 500 }); } else say(t, 0, size * .35, size, '#141213'); g.restore();
}

// ---- the friends. q says where the feet are on the screen, how big (u: pixels to a unit), what they look like and how they feel.
const FEEL = {}; // blinking: every friend has their own rhythm
const blinks = (n, T) => { const i = CREW.indexOf(n), c = T + i * 1.37, every = 3.1 + i * .53; return c % every < .13 || (i % 2 && (c + .28) % (every * 2) < .11); };
function friend(q, T) {
  if (q.u <= 0 || q.a === 0) return;
  const base = q.n + (q.high ? '@' : ''), turn = q.look ? (q.high ? 24 : 32) : 0, name = turn ? base + (q.look > 0 ? '+' : '-') + turn : base, n = IMG[name] ? name : IMG[base] ? base : q.n, m = PICTURES[n];
  if (!IMG[n] || !m) return;
  const z = q.u / PPU; g.save(); if (q.a < 1) g.globalAlpha *= q.a;
  g.translate(q.x, q.y); g.rotate(q.rot || 0); g.scale(z * (q.sx || 1), z * (q.sy || 1));
  g.drawImage(IMG[n], -m[2], -m[3], m[0], m[1]);
  const mood = q.mood || (blinks(q.n, T) ? 'b' : ''), f = mood && FACES[n + '~' + mood];
  if (f && IMG.faces) g.drawImage(IMG.faces, f[0], f[1], f[2], f[3], f[4] - m[2], f[5] - m[3], f[2], f[3]);
  g.restore();
}
