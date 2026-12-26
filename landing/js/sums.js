// The sums behind every example on the page. Nothing is written down twice: amounts on the page all come from here.
const CREW = ['You', 'Meena', 'Ravi', 'Priya', 'Dev'];
const rupees = v => (v < 0 ? '−' : '') + '₹' + Math.abs(Math.round(v)).toLocaleString('en-IN');

// Splits a sum by weights into whole rupees. What's left over by rounding goes to those who lost most.
function share(total, weights) {
  const all = weights.reduce((a, b) => a + b, 0);
  if (!all) return weights.map(() => 0);
  const exact = weights.map(w => total * w / all), out = exact.map(Math.floor);
  let rest = Math.round(total - out.reduce((a, b) => a + b, 0));
  exact.map((v, i) => [v - out[i], i]).sort((a, b) => b[0] - a[0] || a[1] - b[1]).forEach(([, i]) => { if (rest > 0 && weights[i]) { out[i]++; rest--; } });
  return out;
}

// Who is up and who is down after some bills: { You: 4500, Dev: -4500, … }
function balances(bills) {
  const net = Object.fromEntries(CREW.map(n => [n, 0]));
  for (const b of bills) {
    const parts = share(b.cost, CREW.map(n => (b.who || CREW).includes(n) ? 1 : 0));
    net[b.by] += b.cost;
    CREW.forEach((n, i) => { net[n] -= parts[i]; });
  }
  return net;
}

// Every pair that owes something before anybody tidies up.
function pairs(bills) {
  const owed = {};
  for (const b of bills) {
    const parts = share(b.cost, CREW.map(n => (b.who || CREW).includes(n) ? 1 : 0));
    CREW.forEach((n, i) => { if (n !== b.by && parts[i]) { const k = [n, b.by].sort().join('|'); owed[k] = (owed[k] || 0) + (n < b.by ? 1 : -1) * parts[i]; } });
  }
  return Object.entries(owed).filter(([, v]) => v).map(([k, v]) => { const [a, b] = k.split('|'); return v > 0 ? { from: a, to: b, sum: v } : { from: b, to: a, sum: -v }; });
}

// The fewest payments that make everybody even, and only ever from somebody who owes to somebody who gets.
// The more little circles that come out even among themselves, the fewer payments: with five friends every way can be tried.
function fewest(net) {
  const names = Object.keys(net).filter(n => net[n]), N = 1 << names.length, sum = m => names.reduce((a, n, i) => a + (m >> i & 1 ? net[n] : 0), 0), best = [[]];
  for (let m = 1; m < N; m++) {
    if (sum(m)) continue;
    best[m] = [m];
    for (let q = (m - 1) & m; q; q = (q - 1) & m) if (best[q] && best[m ^ q] && best[q].length + best[m ^ q].length > best[m].length) best[m] = [...best[q], ...best[m ^ q]];
  }
  const out = [];
  for (const m of best[N - 1] || []) {
    const left = Object.fromEntries(names.filter((_, i) => m >> i & 1).map(n => [n, net[n]])), by = f => Object.keys(left).filter(f).sort((a, b) => Math.abs(left[b]) - Math.abs(left[a]));
    for (;;) {
      const [from] = by(n => left[n] < 0), [to] = by(n => left[n] > 0);
      if (!from) break;
      const v = Math.min(-left[from], left[to]); out.push({ from, to, sum: v }); left[from] += v; left[to] -= v;
    }
  }
  return out.sort((a, b) => b.sum - a.sum);
}

// ---- a bill typed like a text: "cab 860 with everyone", "Meena paid 17200 for flights", "dinner 1.2k with Priya and Dev"
const KINDS = [ // what stands up on the coin, the picture on the bill, and the words that bring it
  ['cab', 'cab', 'cab|taxi|uber|ola|auto|rickshaw|ride|toll'], ['plane', 'takeoff', 'flights?|plane|fly|airport|airfare|air tickets?'], ['boat', 'sailboat', 'boat|ferry|cruise|kayak|sailing'],
  ['table', 'pizza', 'pizza'], ['table', 'tea', 'tea|chai|coffee|cafe'], ['table', 'cheers', 'drinks?|beers?|bar|pub|party'], ['table', 'curry', 'lunch|dinner|breakfast|brunch|food|biryani|thali|dosa|restaurant|meal|snacks?|ice cream'],
  ['stall', 'basket', 'grocer(?:y|ies)|fruits?|veg(?:gies|etables)?|market|milk|shopping'], ['hut', 'hut', 'hut|hotel|room|stay|villa|airbnb|hostel|resort'], ['tent', 'tent', 'camp(?:ing)?|tent|trek'],
  ['flat', 'flat', 'rent|flat|house|maid|deposit'], ['flat', 'bolt', 'electricity|power|gas|water|wi-?fi|internet'], ['', 'clapper', 'movies?|cinema|film|concert|show'], ['', 'gift', 'gifts?|present'], ['', 'cake', 'cake|birthday'], ['', 'petrol', 'petrol|fuel|diesel'], ['', 'cricket', 'cricket|turf|match'],
];
function readBill(text) {
  const t = ' ' + text.toLowerCase().replace(/[₹,]/g, m => m === ',' ? '' : ' ') + ' ';
  const heads = t.match(/\b(?:for|split|between|among|by)\s+(\d{1,2})\b(?!\s*(?:k|rs|rupees|[.\d]))/), sums = [...t.matchAll(/(\d+(?:\.\d+)?)\s*(k|l|lakh)?\b/g)].filter(m => !(heads && m.index >= heads.index && m.index < heads.index + heads[0].length));
  const cost = sums.length ? Math.round(Math.max(...sums.map(m => +m[1] * ({ k: 1e3, l: 1e5, lakh: 1e5 }[m[2]] || 1)))) : heads && !sums.length ? +heads[1] : 0;
  const count = sums.length && heads ? +heads[1] : 0, friends = CREW.slice(1), said = friends.filter(n => new RegExp(`\\b${n.toLowerCase()}\\b`).test(t));
  const paid = t.match(/\b(meena|ravi|priya|dev)\s+(?:has\s+)?paid\b/) || t.match(/\bpaid by (meena|ravi|priya|dev)\b/), by = paid ? friends.find(n => n.toLowerCase() === paid[1]) : 'You';
  const off = [...t.matchAll(/\b(?:without|except|not)\s+((?:(?:meena|ravi|priya|dev|me)\b[\s&]*(?:and\s+)?)+)/g)].flatMap(m => m[1].match(/meena|ravi|priya|dev|me\b/g)).map(m => m === 'me' ? 'You' : friends.find(n => n.toLowerCase() === m));
  const named = said.filter(n => n !== by && !off.includes(n));
  let who = named.length ? CREW.filter(n => n === 'You' || n === by || named.includes(n)) : count > 0 && count < 5 ? CREW.filter((n, i) => i < count || n === by).slice(0, Math.max(count, 1)) : CREW.slice();
  if (count > 0 && count < 5 && !named.length && !who.includes(by)) who = [...who.slice(0, count - 1), by];
  who = who.filter(n => !off.includes(n));
  // somebody after "with" who isn't one of the friends here
  const known = /^(?:meena|ravi|priya|dev|me|you|us|all|everyone|everybody|friends?|the|my|a|an|and|for|of|on|at|from|in|\d.*|)$/, stranger = (t.match(/\bwith\s+([a-z]+(?:\s+and\s+[a-z]+)*)/) || ['', ''])[1].split(/\s+and\s+/).find(w => !known.test(w));
  const kind = KINDS.find(([, , w]) => new RegExp(`\\b(?:${w})\\b`).test(t));
  const rest = t.replace(/\d+(?:\.\d+)?\s*(?:k|l|lakh)?\b/g, ' ').replace(/\b(?:with|and|for|paid|by|split|between|among|the|a|an|of|on|rs|rupees|everyone|everybody|all|us|me|i|we|you|to|meena|ravi|priya|dev|without|except|not|has|ways?|people)\b|[^a-z\s-]/g, ' ').trim().split(/\s+/).slice(0, 3).join(' ');
  const word = rest || (kind ? t.match(new RegExp(`\\b(?:${kind[2]})\\b`))[0] : '');
  return { cost, by, who, stranger, count, what: word ? word[0].toUpperCase() + word.slice(1) : 'Bill', kind: kind ? kind[0] : '', pic: kind ? kind[1] : 'bill', parts: share(cost, CREW.map(n => who.includes(n) ? 1 : 0)) };
}
if (typeof module !== 'undefined') module.exports = { CREW, rupees, share, balances, pairs, fewest, readBill };
