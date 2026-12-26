const { CREW, rupees, share, balances, pairs, fewest, readBill } = require("../../landing/js/sums.js"), a = require('assert');
const TRIP = [['Ravi', 860], ['Meena', 17200], ['You', 12000], ['Priya', 2640], ['Dev', 3000], ['Ravi', 1800]].map(([by, cost]) => ({ by, cost }));
console.log(balances(TRIP), pairs(TRIP).length, fewest(balances(TRIP)));
a.equal(pairs(TRIP).length, 10); a.equal(fewest(balances(TRIP)).length, 3); a.equal(TRIP.reduce((x, b) => x + b.cost, 0), 37500);
for (let i = 0; i < 20000; i++) { // any mess: the payments always make everybody even, there are never more than four, and shares add up
  const bills = Array.from({ length: 1 + Math.floor(Math.random() * 7) }, () => ({ by: CREW[Math.floor(Math.random() * 5)], cost: 1 + Math.floor(Math.random() * 9999), who: CREW.filter(() => Math.random() < .8) })).filter(b => b.who.length);
  const net = balances(bills), f = fewest(net); a.equal(Object.values(net).reduce((x, y) => x + y, 0), 0); a.ok(f.length <= Math.max(0, Object.values(net).filter(Boolean).length - 1));
  const was = { ...net }; for (const p of f) { a.ok(p.sum > 0 && was[p.from] < 0 && was[p.to] > 0); net[p.from] += p.sum; net[p.to] -= p.sum; } a.ok(Object.values(net).every(v => !v));
  const w = CREW.map(() => Math.floor(Math.random() * 5)), t = Math.floor(Math.random() * 1e5); if (w.some(Boolean)) a.equal(share(t, w).reduce((x, y) => x + y, 0), t);
}
for (const [t, want] of [['cab 860 with everyone', [860, 'You', 5, 'cab']], ['lunch 2640 with Priya and Dev', [2640, 'You', 3, 'table']], ['Meena paid 17,200 for flights', [17200, 'Meena', 5, 'plane']], ['boat 3000 for 4', [3000, 'You', 4, 'boat']], ['rent 24k with Ravi', [24000, 'You', 2, 'flat']], ['₹1.2k pizza, Dev paid', [1200, 'Dev', 5, 'table']], ['groceries 1250 split 3 ways', [1250, 'You', 3, 'stall']], ['hotel 8000 without Dev', [8000, 'You', 4, 'hut']], ['movie 900 paid by Priya with Meena', [900, 'Priya', 3, '']], ['chai 60', [60, 'You', 5, 'table']], ['', [0, 'You', 5, '']], ['Priya', [0, 'You', 2, '']], ['balloons 450', [450, 'You', 5, '']], ['dinner 1500 for 2 Dev paid', [1500, 'Dev', 2, 'table']]]) {
  const r = readBill(t); console.log(JSON.stringify(t), '→', r.what, r.cost, r.by, r.who.join(','), r.kind || '-', r.pic); a.deepEqual([r.cost, r.by, r.who.length, r.kind], want, t);
}
for (const [q, w] of [['birthday cake 650', 'Birthday cake'], ['cab 860 with everyone', 'Cab'], ['Meena paid 17200 for flights', 'Flights'], ['rent 24k with Ravi', 'Rent'], ['wi-fi 999', 'Wi-fi'], ['650', 'Bill']]) a.equal(readBill(q).what, w, q);
for (const [q, w] of [['gift 1000 without me and Ravi', 'Meena,Priya,Dev'], ['tea 60 without Ravi, Dev and me', 'Meena,Priya'], ['hotel 8000 without Ravi', 'You,Meena,Priya,Dev'], ['dinner 1200 for 6', 'You,Meena,Ravi,Priya,Dev']]) a.equal(readBill(q).who.join(), w, q);
for (const [q, w] of [['dinner 500 with Amit', 'amit'], ['dinner 500 with Dev and Amit', 'amit'], ['lunch 90 with friends', undefined], ['cab 860 with everyone', undefined], ['pizza 900 with Dev', undefined], ['lunch 2640 with Priya and Dev', undefined], ['tea with milk 60', 'milk']]) a.equal(readBill(q).stranger, w, q);
a.equal(readBill('movie tickets 900 for 3').pic, 'clapper'); a.equal(readBill('dinner 1200 for 6').count, 6);
console.log(share(12000, [2, 1, 1, 1, 1]), share(12000, [30, 25, 20, 15, 10]), 'all right');
