// Runs the worker against a local Firestore with the real security rules.
// Google's sign-in and notification servers are stand-ins.
import { generateKeyPairSync, verify } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import worker, { describe, show } from './worker.js';

const DB = 'http://127.0.0.1:8080/v1/projects/demo-push/databases/(default)/documents';
const real = globalThis.fetch;
const pair = generateKeyPairSync('rsa', { modulusLength: 2048 });
const env = {
  SERVICE_ACCOUNT: JSON.stringify({
    project_id: 'demo-push',
    client_email: 'push@demo-push.iam.gserviceaccount.com',
    private_key: pair.privateKey.export({ type: 'pkcs8', format: 'pem' }),
  }),
};

let sent, signIns, gone;
globalThis.fetch = async (input, init = {}) => {
  const url = String(input);
  if (url.startsWith('https://firestore.googleapis.com/')) {
    const headers = { ...init.headers };
    if (headers.authorization === 'Bearer the-app') headers.authorization = 'Bearer owner';
    // The local Firestore believes every sign-in. The real one doesn't.
    if (headers.authorization.endsWith('.forged')) return Response.json({ error: { status: 'UNAUTHENTICATED' } }, { status: 401 });
    return real(url.replace('https://firestore.googleapis.com', 'http://127.0.0.1:8080'), { ...init, headers });
  }
  if (url === 'https://oauth2.googleapis.com/token') {
    signIns++;
    const [head, claims, signature] = init.body.get('assertion').split('.');
    assert.ok(verify('RSA-SHA256', Buffer.from(`${head}.${claims}`), pair.publicKey, Buffer.from(signature, 'base64url')));
    assert.equal(JSON.parse(Buffer.from(claims, 'base64url')).iss, 'push@demo-push.iam.gserviceaccount.com');
    return Response.json({ access_token: 'the-app', expires_in: 3600 });
  }
  if (url === 'https://fcm.googleapis.com/v1/projects/demo-push/messages:send') {
    assert.equal(init.headers.authorization, 'Bearer the-app');
    const { message } = JSON.parse(init.body);
    if (gone.has(message.fid)) return Response.json({ error: { status: 'UNREGISTERED' } }, { status: 404 });
    sent.push(message);
    return Response.json({ name: 'ok' });
  }
  throw new Error(`Unexpected request to ${url}`);
};
after(() => { globalThis.fetch = real; });

const value = (v) =>
  v === null ? { nullValue: null }
  : v instanceof Date ? { timestampValue: v.toISOString() }
  : typeof v === 'string' ? { stringValue: v }
  : typeof v === 'boolean' ? { booleanValue: v }
  : typeof v === 'number' ? (Number.isInteger(v) ? { integerValue: `${v}` } : { doubleValue: v })
  : Array.isArray(v) ? { arrayValue: { values: v.map(value) } }
  : { mapValue: { fields: fields(v) } };
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, value(v)]));
const put = async (path, data) => {
  const res = await real(`${DB}/${path}`, {
    method: 'PATCH',
    headers: { authorization: 'Bearer owner', 'content-type': 'application/json' },
    body: JSON.stringify({ fields: fields(data) }),
  });
  assert.equal(res.status, 200, await res.text());
};

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const signIn = (uid) => {
  const now = Math.floor(Date.now() / 1000);
  const claims = {
    iss: 'https://securetoken.google.com/demo-push', aud: 'demo-push', sub: uid, user_id: uid,
    iat: now, auth_time: now, exp: now + 3600, firebase: { sign_in_provider: 'google.com', identities: {} },
  };
  return `Bearer ${b64({ alg: 'none', typ: 'JWT' })}.${b64(claims)}.`;
};
const post = async (uid, body) => {
  const res = await worker.fetch(new Request('https://push.test/', {
    method: 'POST',
    headers: uid ? { authorization: signIn(uid) } : {},
    body: typeof body === 'string' ? body : JSON.stringify(body),
  }), env);
  return { status: res.status, ...(await res.json()) };
};

const group = {
  name: 'Goa trip', kind: 'trip', currency: 'INR', deleted: false,
  members: {
    a: { name: 'Asha', uid: 'asha', left: false },
    r: { name: 'Ravi', uid: 'ravi', left: false },
    p: { name: 'Priya', uid: 'priya', left: false },
    k: { name: 'Kiran', uid: null, left: false },
  },
  uids: ['asha', 'ravi', 'priya'],
};
const change = (over = {}) => ({
  type: 'added', by: 'Ravi', byUid: 'ravi', entryId: 'e1', title: 'Tea stall', amount: 10000, currency: 'INR',
  changes: [], at: new Date(), updatedAt: new Date(), ...over,
});

before(async () => {
  const rules = readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8');
  const res = await real('http://127.0.0.1:8080/emulator/v1/projects/demo-push:securityRules', {
    method: 'PUT', body: JSON.stringify({ rules: { files: [{ name: 'firestore.rules', content: rules }] } }),
  });
  assert.equal(res.status, 200, await res.text());
});

beforeEach(async () => {
  sent = []; signIns = 0; gone = new Set();
  await real('http://127.0.0.1:8080/emulator/v1/projects/demo-push/databases/(default)/documents', { method: 'DELETE' });
  await Promise.all([
    put('groups/goa', group),
    put('groups/goa/entries/e1', {
      kind: 'expense', title: 'Tea stall', amount: 10000, currency: 'INR', paid: { r: 10000 }, owed: { a: 2500, r: 7500 },
    }),
    put('groups/goa/activity/x1', change()),
    put('users/asha/devices/phone', { uid: 'asha', fid: 'asha-phone' }),
    put('users/asha/devices/tablet', { uid: 'asha', fid: 'asha-tablet' }),
    put('users/ravi/devices/phone', { uid: 'ravi', fid: 'ravi-phone' }),
    put('users/priya/devices/phone', { uid: 'priya', fid: 'priya-phone' }),
    put('users/meera/devices/phone', { uid: 'meera', fid: 'meera-phone' }),
  ]);
});
const to = (fid) => sent.find((m) => m.fid === fid);

test('everyone else in the group hears about an expense, each with their own share', async () => {
  assert.deepEqual(await post('ravi', { group: 'goa', activity: 'x1' }), { status: 200, message: 'Done', sent: 3 });
  assert.deepEqual(sent.map((m) => m.fid).sort(), ['asha-phone', 'asha-tablet', 'priya-phone']);
  assert.deepEqual(to('asha-phone').notification, { title: 'Goa trip', body: 'Ravi added Tea stall, ₹100. You owe ₹25' });
  assert.equal(to('priya-phone').notification.body, "Ravi added Tea stall, ₹100. You're not part of it");
  assert.equal(to('asha-phone').data.path, '/groups/goa/e/e1');
  assert.deepEqual(to('asha-phone').android.notification, { channel_id: 'friends', tag: 'x1', visibility: 'PRIVATE' });
});

test("outsiders can't announce anything", async () => {
  assert.equal((await post('meera', { group: 'goa', activity: 'x1' })).status, 403);
  assert.equal((await post(null, { group: 'goa', activity: 'x1' })).status, 401);
  assert.equal(sent.length, 0);
});

test("nobody can announce someone else's change, an old one, or one that didn't happen", async () => {
  await put('groups/goa/activity/old', change({ at: new Date(Date.now() - 2 * 86400000) }));
  assert.equal((await post('asha', { group: 'goa', activity: 'x1' })).status, 403);
  assert.equal((await post('ravi', { group: 'goa', activity: 'old' })).status, 400);
  assert.equal((await post('ravi', { group: 'goa', activity: 'nope' })).status, 403);
  assert.equal(sent.length, 0);
});

test('odd requests are turned away', async () => {
  assert.equal((await post('ravi', { group: '../users/asha', activity: 'x1' })).status, 400);
  assert.equal((await post('ravi', { group: 'goa', activity: 'x1/../../secrets' })).status, 400);
  assert.equal((await post('ravi', { group: 'goa' })).status, 400);
  assert.equal((await post('ravi', 'not json')).status, 400);
  const get = await worker.fetch(new Request('https://push.test/'), env);
  assert.equal(get.status, 405);
  const ask = await worker.fetch(new Request('https://push.test/', { method: 'OPTIONS' }), env);
  assert.equal(ask.headers.get('access-control-allow-headers'), 'authorization, content-type');
  assert.equal(sent.length, 0);
});

test("listing your phone under a friend's name doesn't get you their notifications", async () => {
  await put('users/meera/devices/sneaky', { uid: 'asha', fid: 'meera-sneaky' });
  await post('ravi', { group: 'goa', activity: 'x1' });
  assert.equal(to('meera-sneaky'), undefined);
  assert.equal(sent.length, 3);
});

test('asking to join tells everyone in the group', async () => {
  assert.equal((await post('meera', { group: 'goa', asking: true })).status, 403); // Hasn't asked.
  await put('groups/goa/requests/meera', { name: 'Meera', updatedAt: new Date() });
  assert.equal((await post('meera', { group: 'goa', asking: true })).sent, 4);
  assert.equal(to('ravi-phone').notification.body, 'Meera wants to join. Open the app to let them in.');
});

test('someone who joined with a number is announced to who waits for them, and to nobody else', async () => {
  const card = { name: 'Rohan K', photoUrl: null, phoneKey: '1'.repeat(64), updatedAt: new Date() };
  await put('users/rohan', { name: 'Rohan K', updatedAt: new Date() });
  assert.equal((await post('rohan', { hello: 'ravi' })).status, 403);
  assert.equal(sent.length, 0);
  await put('users/ravi/hellos/rohan', card);
  assert.equal((await post('rohan', { hello: 'ravi' })).status, 200);
  assert.deepEqual([...new Set(sent.map((m) => m.fid))].every((f) => f.startsWith('ravi')), true);
  assert.equal(sent[0].notification.title, 'Rohan K joined Splitlr');
  assert.equal(sent[0].data.path, '/activity');
  // Not again once it was answered, nor much later.
  await put('users/ravi/hellos/rohan', { ...card, no: true });
  assert.equal((await post('rohan', { hello: 'ravi' })).status, 400);
  await put('users/ravi/hellos/rohan', { ...card, updatedAt: new Date(Date.now() - 3 * 24 * 3600e3) });
  assert.equal((await post('rohan', { hello: 'ravi' })).status, 400);
  // The answer is told like any other change.
  assert.equal((await post('stranger', { hello: 'ravi' })).status, 403);
});

test('nobody can say hello with a sign-in they made up', async () => {
  await put('users/rohan', { name: 'Rohan K', updatedAt: new Date() });
  await put('users/ravi/hellos/rohan', { name: 'Rohan K', photoUrl: null, phoneKey: '1'.repeat(64), updatedAt: new Date() });
  const res = await worker.fetch(new Request('https://push.test/', {
    method: 'POST', headers: { authorization: `${signIn('rohan')}forged` }, body: JSON.stringify({ hello: 'ravi' }),
  }), env);
  assert.equal(res.status, 401);
  assert.equal(sent.length, 0);
  assert.equal((await post('rohan', { hello: 'ravi' })).status, 200);
});

test('a phone without the app any more is skipped', async () => {
  gone.add('asha-tablet');
  assert.equal((await post('ravi', { group: 'goa', activity: 'x1' })).sent, 2);
});

test('it signs in to Google once, not every time', async () => {
  await post('ravi', { group: 'goa', activity: 'x1' });
  await post('ravi', { group: 'goa', activity: 'x1' });
  assert.equal(signIns, 0); // Still signed in from the first test.
});

test('wording', () => {
  const g = { ...group, id: 'goa' };
  const say = (over, uid = 'asha', entry = null, where = g) => describe(change(over), where, entry, uid).body;
  assert.equal(say({ type: 'paid', title: 'Ravi paid Asha', amount: 50000 }), 'Ravi paid Asha, ₹500. Recorded by Ravi');
  assert.equal(say({ type: 'commented', changes: ['Was this for all of us?'] }), 'Ravi on Tea stall: Was this for all of us?');
  assert.equal(say({ type: 'joined', by: 'Asha', title: 'Priya', amount: null }, 'priya'), 'Asha let you in');
  assert.equal(say({ type: 'joined', by: 'Asha', title: 'Priya', amount: null }, 'ravi'), 'Asha let Priya in');
  assert.equal(say({ type: 'joined', by: 'Priya', title: 'Priya', amount: null }), 'Priya joined');
  assert.equal(say({ type: 'shown', title: '3 entries', amount: 162000 }), 'Ravi shared 3 entries with you, ₹1,620');
  assert.equal(say({ type: 'shown', title: '3 entries', amount: null }), 'Ravi shared 3 entries with you');
  assert.equal(say({ type: 'created', title: 'Goa trip', amount: null }), 'Ravi added you to the group');
  const mine = { kind: 'expense', currency: 'INR', paid: { a: 10000 }, owed: { a: 2500, r: 7500 } };
  assert.equal(say({}, 'asha', mine), 'Ravi added Tea stall, ₹100. You get back ₹75');

  // Until when it's free, for those who have to pay.
  const late = { ...mine, interest: { freeUntil: '2027-01-05', rate: 2, per: 'month' } };
  assert.equal(say({}, 'ravi', late), 'Ravi added Tea stall, ₹100. You owe ₹75, free until 5 Jan, then 2% a month');
  assert.equal(say({}, 'asha', late), 'Ravi added Tea stall, ₹100. You get back ₹75');
  // Whoever was put into the bill later has a day of their own.
  const joined = { ...late, interest: { ...late.interest, later: { r: '2027-01-20' } } };
  assert.equal(say({}, 'ravi', joined), 'Ravi added Tea stall, ₹100. You owe ₹75, free until 20 Jan, then 2% a month');
  for (const odd of [null, 5, {}, { freeUntil: 'soon', rate: 2 }, { freeUntil: '2027-01-05', rate: 0 }]) {
    assert.equal(say({}, 'ravi', { ...mine, interest: odd }), 'Ravi added Tea stall, ₹100. You owe ₹75');
  }
  const paid = { kind: 'payment', currency: 'INR', paid: { r: 50000 }, owed: { a: 50000 }, letGo: 3000 };
  const pay = { type: 'paid', title: 'Ravi paid Asha', amount: 50000, by: 'Asha' };
  assert.equal(say(pay, 'ravi', paid), 'Ravi paid Asha, ₹500. Recorded by Asha, who let the ₹30 interest go');
  assert.equal(say(pay, 'priya', paid), 'Ravi paid Asha, ₹500. Recorded by Asha');
  const changes = ['Free for 2 weeks, then 2% a month, for new bills', 'Also for the 3 bills that are not paid yet, free until 7 Jan'];
  assert.equal(say({ type: 'interest', amount: null, changes }), `Ravi changed the interest. ${changes.join('. ')}`);
  assert.equal(describe(change(), { ...g, kind: 'direct' }, null, 'asha').title, 'Ravi');
  assert.ok(say({ type: 'commented', changes: ['x'.repeat(1000)] }).length <= 240);
});

test('amounts look the same as in the app', () => {
  assert.equal(show(12345650, 'INR'), '₹1,23,456.50');
  assert.equal(show(12345600, 'USD'), '$123,456');
  assert.equal(show(1200, 'JPY'), '¥1,200');
  assert.equal(show(1500, 'KWD'), 'KWD\u00A01.500');
  const dart = readFileSync(new URL('../lib/core/money.dart', import.meta.url), 'utf8');
  const list = [...dart.matchAll(/Currency\('([A-Z]{3})', r?'([^']+)', '[^']+'(?:, (\d))?\)/g)];
  assert.ok(list.length > 40);
  for (const [, code, symbol, decimals = '2'] of list) {
    const gap = /[A-Za-z]$/.test(symbol) ? '\u00A0' : '';
    assert.equal(show(10 ** Number(decimals), code), `${symbol}${gap}1`, code);
  }
});
