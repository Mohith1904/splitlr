// Who can see and change what, tried as several different people.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { assertFails as no, assertSucceeds as yes, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  Bytes, Timestamp, arrayRemove, arrayUnion, collection, collectionGroup, deleteDoc, deleteField, doc, getDoc, getDocs, query,
  runTransaction, serverTimestamp, setDoc, setLogLevel, updateDoc, where, writeBatch,
} from 'firebase/firestore';

setLogLevel('silent');
const now = serverTimestamp;
const TOKEN = 'a'.repeat(24);
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-rules',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080 },
  });
});
after(() => env.cleanup());

const as = (uid) => env.authenticatedContext(uid).firestore();
const nobody = () => env.unauthenticatedContext().firestore();
/** Writes past the rules, to set a scene. */
const setUp = (fn) => env.withSecurityRulesDisabled((c) => fn(c.firestore()));

const group = (over = {}) => ({
  name: 'Goa trip', kind: 'trip', currency: 'INR',
  members: {
    a: { name: 'Asha', uid: 'asha', left: false },
    r: { name: 'Ravi', uid: 'ravi', left: false },
    p: { name: 'Priya', uid: null, left: false },
  },
  uids: ['asha', 'ravi'], simplify: true, deleted: false, createdBy: 'asha', createdAt: now(), updatedAt: now(), ...over,
});
const act = (uid, over = {}) => ({ type: 'added', by: uid, byUid: uid, title: 'Dinner', at: now(), updatedAt: now(), ...over });
const entry = (over = {}) => ({ title: 'Dinner', amount: 120000, paid: { a: 120000 }, owed: { r: 120000 }, deleted: false, createdAt: now(), updatedAt: now(), ...over });

beforeEach(async () => {
  await env.clearFirestore();
  await setUp(async (db) => {
    await setDoc(doc(db, 'groups/goa'), group());
    await setDoc(doc(db, 'groups/goa/entries/e1'), entry());
    await setDoc(doc(db, 'groups/goa/activity/x1'), act('ravi'));
    await setDoc(doc(db, 'groups/goa/secrets/invite'), { token: TOKEN, updatedAt: now() });
    await setDoc(doc(db, 'codes/K7M2QX'), { gid: 'goa', name: 'Goa trip', updatedAt: now() });
    await setDoc(doc(db, 'users/asha'), { name: 'Asha', updatedAt: now() });
    await setDoc(doc(db, 'users/asha/loans/l1'), { personId: 'ravi-contact', amount: 500000, updatedAt: now() });
    await setDoc(doc(db, 'users/asha/people/ravi-contact'), { name: 'Ravi', uid: 'ravi', updatedAt: now() });
  });
});

test('private debts can be used by their owner', async () => {
  const db = as('asha');
  await yes(getDocs(collection(db, 'users/asha/loans')));
  await yes(setDoc(doc(db, 'users/asha/loans/l2'), { amount: 100, updatedAt: now() }));
  await yes(updateDoc(doc(db, 'users/asha/loans/l1'), { amount: 200, updatedAt: now() }));
  await yes(setDoc(doc(db, 'users/asha/photos/p1'), { bytes: Bytes.fromUint8Array(new Uint8Array(300000)), updatedAt: now() }));
  await yes(setDoc(doc(db, 'users/asha/spends/s1'), { amount: 100, updatedAt: now() }));
  await yes(updateDoc(doc(db, 'users/asha'), { 'budgets.food': 100, updatedAt: now() }));
  await yes(setDoc(doc(db, 'users/asha/devices/d1'), { token: 't', updatedAt: now() }));
  await yes(deleteDoc(doc(db, 'users/asha/devices/d1')));
});

test('nobody else can find out about a private debt', async () => {
  // Ravi is in a group with Asha, and is the one who owes her.
  for (const db of [as('ravi'), as('stranger'), nobody()]) {
    await no(getDoc(doc(db, 'users/asha')));
    for (const list of ['loans', 'people', 'spends', 'photos', 'devices']) {
      await no(getDocs(collection(db, `users/asha/${list}`)));
      await no(getDocs(collectionGroup(db, list)));
      await no(setDoc(doc(db, `users/asha/${list}/new`), { amount: 1, updatedAt: now() }));
    }
    await no(getDoc(doc(db, 'users/asha/loans/l1')));
    await no(getDoc(doc(db, 'users/asha/loans/does-not-exist')));
    await no(getDocs(query(collectionGroup(db, 'loans'), where('personId', '==', 'ravi-contact'))));
    await no(updateDoc(doc(db, 'users/asha/loans/l1'), { amount: 0, updatedAt: now() }));
    await no(deleteDoc(doc(db, 'users/asha/loans/l1')));
  }
});

test('showing a private debt moves it in one step, and the rest stays hidden', async () => {
  await setUp((db) => setDoc(doc(db, 'users/asha/loans/l2'), { personId: 'ravi-contact', amount: 90000, updatedAt: now() }));
  const db = as('asha');
  const move = (over = {}) => {
    const b = writeBatch(db);
    b.set(doc(db, 'groups/goa/entries/shown1'), entry({ title: 'Bike repair', date: '2026-11-07', ...over }));
    b.update(doc(db, 'users/asha/loans/l1'), { deleted: true, shownIn: 'goa', updatedAt: now() });
    b.set(doc(db, 'groups/goa/activity/shown'), act('asha', { type: 'shown', title: 'Bike repair' }));
    return b.commit();
  };
  await yes(move());
  await yes(getDoc(doc(as('ravi'), 'groups/goa/entries/shown1')));
  await no(getDoc(doc(as('ravi'), 'users/asha/loans/l1')));
  await no(getDoc(doc(as('ravi'), 'users/asha/loans/l2')));
  await no(getDocs(collection(as('ravi'), 'users/asha/loans')));
});

test('sixteen entries at once are not too much for the rules', async () => {
  await setUp(async (db) => {
    for (let i = 0; i < 16; i++) await setDoc(doc(db, `users/asha/loans/m${i}`), { amount: 100, updatedAt: now() });
  });
  const db = as('asha');
  const b = writeBatch(db);
  for (let i = 0; i < 16; i++) {
    b.set(doc(db, `groups/goa/entries/m${i}`), entry());
    b.update(doc(db, `users/asha/loans/m${i}`), { deleted: true, shownIn: 'goa', updatedAt: now() });
  }
  b.set(doc(db, 'groups/goa/activity/many'), act('asha', { type: 'shown', title: '16 entries' }));
  await yes(b.commit());
});

test('a group and its first history line are saved together', async () => {
  const db = as('meena');
  const make = (g, a = act('meena')) => {
    const b = writeBatch(db);
    b.set(doc(db, 'groups/new'), g);
    b.set(doc(db, 'groups/new/activity/1'), a);
    return b.commit();
  };
  const mine = { members: { m: { name: 'Meena', uid: 'meena' } }, uids: ['meena'], createdBy: 'meena' };
  await no(make(group({ ...mine, uids: ['ravi'] })));
  await no(make(group({ ...mine, createdBy: 'ravi' })));
  await no(make(group({ ...mine, uids: 'meena' })));
  await no(make(group(mine), act('ravi')));
  await yes(make(group(mine)));
  // Adding a friend who already has an account.
  await yes(setDoc(doc(db, 'groups/new2'), group({ ...mine, uids: ['meena', 'ravi'] })));
});

test('only members see a group and what is in it', async () => {
  for (const db of [as('asha'), as('ravi')]) {
    await yes(getDoc(doc(db, 'groups/goa')));
    for (const list of ['entries', 'activity', 'comments', 'recurring', 'photos', 'requests']) {
      await yes(getDocs(collection(db, `groups/goa/${list}`)));
    }
    await yes(getDocs(query(collection(db, 'groups/goa/entries'), where('updatedAt', '>', Timestamp.fromMillis(0)))));
    await yes(getDoc(doc(db, 'groups/goa/secrets/invite')));
  }
  for (const db of [as('stranger'), nobody()]) {
    await no(getDoc(doc(db, 'groups/goa')));
    for (const list of ['entries', 'activity', 'comments', 'recurring', 'photos', 'requests', 'secrets', 'joins']) {
      await no(getDocs(collection(db, `groups/goa/${list}`)));
      await no(setDoc(doc(db, `groups/goa/${list}/zz`), entry({ byUid: 'stranger', at: now() })));
    }
    await no(getDoc(doc(db, 'groups/goa/entries/e1')));
    await no(getDoc(doc(db, 'groups/goa/secrets/invite')));
    await no(updateDoc(doc(db, 'groups/goa/entries/e1'), { amount: 1, updatedAt: now() }));
    await no(updateDoc(doc(db, 'groups/goa'), { name: 'Hacked', updatedAt: now() }));
  }
});

test('you can only list your own groups', async () => {
  const db = as('asha');
  const found = await yes(getDocs(query(collection(db, 'groups'), where('uids', 'array-contains', 'asha'))));
  assert.equal(found.size, 1);
  await no(getDocs(query(collection(db, 'groups'), where('uids', 'array-contains', 'ravi'))));
  await no(getDocs(collection(db, 'groups')));
});

test('any member can change expenses, with the history line', async () => {
  const db = as('ravi');
  const b = writeBatch(db);
  b.set(doc(db, 'groups/goa/entries/e2'), entry());
  b.set(doc(db, 'groups/goa/activity/x2'), act('ravi'));
  await yes(b.commit());
  await yes(updateDoc(doc(db, 'groups/goa/entries/e1'), { deleted: true, updatedAt: now() }));
  await yes(setDoc(doc(db, 'groups/goa/comments/c1'), act('ravi')));
  await yes(updateDoc(doc(db, 'groups/goa'), { name: 'Goa 2026', simplify: false, updatedAt: now() }));
});

test('nothing can be erased or back-dated', async () => {
  const db = as('asha');
  await no(deleteDoc(doc(db, 'groups/goa')));
  await no(deleteDoc(doc(db, 'groups/goa/entries/e1')));
  await no(deleteDoc(doc(db, 'groups/goa/activity/x1')));
  await no(updateDoc(doc(db, 'groups/goa/entries/e1'), { amount: 5 }));
  await no(updateDoc(doc(db, 'groups/goa/entries/e1'), { amount: 5, updatedAt: Timestamp.fromMillis(1000) }));
  await no(updateDoc(doc(db, 'groups/goa'), { createdBy: 'ravi', updatedAt: now() }));
  await no(updateDoc(doc(db, 'groups/goa'), { deleted: 'yes', updatedAt: now() }));
});

test('nobody can write history in another name, or rewrite it', async () => {
  const db = as('asha');
  await no(setDoc(doc(db, 'groups/goa/activity/f1'), act('ravi')));
  await no(setDoc(doc(db, 'groups/goa/comments/f1'), act('ravi')));
  await no(setDoc(doc(db, 'groups/goa/activity/f2'), act('asha', { at: Timestamp.fromMillis(Date.now() + 9e8) })));
  await no(updateDoc(doc(db, 'groups/goa/activity/x1'), { title: 'Nothing', updatedAt: now() }));
  await yes(setDoc(doc(db, 'groups/goa/activity/ok'), act('asha')));
});

const seat = (db, id, member, over = {}, token = TOKEN) => {
  const b = writeBatch(db);
  const uid = member.uid;
  b.set(doc(db, `groups/goa/joins/${uid}`), { token, memberId: id, updatedAt: now() });
  b.update(doc(db, 'groups/goa'), {
    ...Object.fromEntries(Object.entries(member).map(([k, v]) => [`members.${id}.${k}`, v])),
    uids: arrayUnion(uid), updatedAt: now(), ...over,
  });
  b.set(doc(db, `groups/goa/activity/j-${uid}`), act(uid, { type: 'joined' }));
  return b.commit();
};

test('an invite link lets you pick your name and join', async () => {
  const db = as('priya');
  await no(setDoc(doc(db, 'groups/goa/joins/priya'), { token: 'b'.repeat(24), updatedAt: now() }));
  await no(setDoc(doc(db, 'groups/goa/joins/ravi'), { token: TOKEN, updatedAt: now() }));
  await no(getDoc(doc(db, 'groups/goa')));

  await yes(setDoc(doc(db, 'groups/goa/joins/priya'), { token: TOKEN, updatedAt: now() }));
  await yes(getDoc(doc(db, 'groups/goa')));
  // Looking is not joining.
  await no(getDocs(collection(db, 'groups/goa/entries')));
  await no(getDoc(doc(db, 'groups/goa/secrets/invite')));

  await no(seat(db, 'r', { uid: 'priya', name: 'Priya' })); // Ravi's seat is taken
  await no(seat(db, 'p', { uid: 'priya' }, { name: 'My group now' }));
  await no(seat(db, 'p', { uid: 'priya' }, { 'members.a.upiId': 'priya@bank' })); // redirecting Asha's money
  await no(seat(db, 'p', { uid: 'priya' }, { uids: ['priya'] })); // pushing everyone out
  await no(seat(db, 'p', { uid: 'priya' }, { uids: arrayUnion('priya', 'mallory') }));
  await no(seat(db, 'p', { uid: 'priya' }, {}, 'b'.repeat(24)));

  await yes(seat(db, 'p', { uid: 'priya', name: 'Priya Nair', left: false }));
  await yes(getDocs(collection(db, 'groups/goa/entries')));
});

test('an invite link also lets someone new join', async () => {
  const db = as('kabir');
  await yes(seat(db, 'k', { uid: 'kabir', name: 'Kabir', left: false }));
  await yes(getDocs(collection(db, 'groups/goa/entries')));
});

test('a new link stops the old one, even if it was already opened', async () => {
  const db = as('priya');
  await yes(setDoc(doc(db, 'groups/goa/joins/priya'), { token: TOKEN, updatedAt: now() }));
  await no(setDoc(doc(db, 'groups/goa/secrets/invite'), { token: 'c'.repeat(24), updatedAt: now() }));
  await no(setDoc(doc(as('asha'), 'groups/goa/secrets/invite'), { token: 'short', updatedAt: now() }));
  await yes(setDoc(doc(as('asha'), 'groups/goa/secrets/invite'), { token: 'c'.repeat(24), updatedAt: now() }));
  await no(getDoc(doc(db, 'groups/goa')));
  await no(seat(db, 'p', { uid: 'priya' }));
});

test('a one-to-one space only has room for the friend it was made for', async () => {
  await setUp((db) => updateDoc(doc(db, 'groups/goa'), { kind: 'direct' }));
  await no(seat(as('kabir'), 'k', { uid: 'kabir', name: 'Kabir' }));
  await yes(seat(as('priya'), 'p', { uid: 'priya' }));
});

test('nobody can join a deleted group', async () => {
  await setUp((db) => updateDoc(doc(db, 'groups/goa'), { deleted: true }));
  await no(seat(as('priya'), 'p', { uid: 'priya' }));
});

test('joining by group ID needs someone to say yes', async () => {
  const db = as('kabir');
  await no(getDocs(collection(db, 'codes')));
  await no(getDoc(doc(nobody(), 'codes/K7M2QX')));
  const found = await yes(getDoc(doc(db, 'codes/K7M2QX')));
  assert.equal(found.data().gid, 'goa');

  const ask = (uid, data) => setDoc(doc(db, `groups/goa/requests/${uid}`), { name: 'Kabir', photoUrl: null, updatedAt: now(), ...data });
  await no(ask('priya'));
  await no(ask('kabir', { approved: true }));
  await no(ask('kabir', { name: 'x'.repeat(101) }));
  await yes(ask('kabir'));
  await yes(ask('kabir')); // asking twice is harmless
  await no(getDoc(doc(db, 'groups/goa')));
  await no(updateDoc(doc(db, 'groups/goa'), { uids: arrayUnion('kabir'), updatedAt: now() }));
  await no(getDocs(collection(db, 'groups/goa/requests')));
  await no(getDoc(doc(as('stranger'), 'groups/goa/requests/kabir')));

  const ravi = as('ravi');
  await yes(getDocs(collection(ravi, 'groups/goa/requests')));
  const b = writeBatch(ravi);
  b.update(doc(ravi, 'groups/goa'), { 'members.k': { name: 'Kabir', uid: 'kabir' }, uids: arrayUnion('kabir'), updatedAt: now() });
  b.delete(doc(ravi, 'groups/goa/requests/kabir'));
  b.set(doc(ravi, 'groups/goa/activity/k'), act('ravi', { type: 'joined' }));
  await yes(b.commit());
  await yes(getDocs(collection(db, 'groups/goa/entries')));
});

test('a space for two opens to a friend who was only a name', async () => {
  const asha = as('asha'), ravi = as('ravi');
  const two = (db) => doc(db, 'groups/two');
  await yes(setDoc(two(asha), group({
    name: '', kind: 'direct', uids: ['asha'],
    members: { a: { name: 'Asha', uid: 'asha' }, r: { name: 'Ravi', uid: null } },
  })));
  const letIn = { 'members.r.uid': 'ravi', uids: arrayUnion('ravi'), updatedAt: now() };
  await no(getDoc(two(ravi)));
  await no(updateDoc(two(ravi), letIn)); // only someone inside opens the door
  await yes(updateDoc(two(asha), letIn));
  await yes(getDoc(two(ravi)));
  await no(getDoc(two(as('stranger'))));
});

test('a request can be taken back or declined', async () => {
  const db = as('kabir');
  const ref = (d) => doc(d, 'groups/goa/requests/kabir');
  const ask = () => setDoc(ref(db), { name: 'Kabir', photoUrl: null, updatedAt: now() });
  await yes(ask());
  await no(deleteDoc(ref(as('stranger'))));
  await yes(deleteDoc(ref(db)));
  await yes(ask());
  await yes(deleteDoc(ref(as('asha'))));
  // Nothing to ask for when you're already in.
  await no(setDoc(doc(as('ravi'), 'groups/goa/requests/ravi'), { name: 'Ravi', updatedAt: now() }));
});

test('group IDs cannot be taken over', async () => {
  const db = as('mallory');
  await no(setDoc(doc(db, 'codes/ABC234'), { gid: 'goa', name: 'Goa trip', updatedAt: now() }));
  await no(updateDoc(doc(db, 'codes/K7M2QX'), { gid: 'evil', updatedAt: now() }));
  const asha = as('asha');
  await yes(setDoc(doc(asha, 'codes/ABC234'), { gid: 'goa', name: 'Goa trip', updatedAt: now() }));
  await no(updateDoc(doc(asha, 'codes/K7M2QX'), { gid: 'other', updatedAt: now() }));
  await yes(updateDoc(doc(asha, 'codes/K7M2QX'), { name: 'Goa 2026', updatedAt: now() }));
  // How the app picks an unused one.
  const pick = (code) => runTransaction(asha, async (tx) => {
    const ref = doc(asha, `codes/${code}`);
    if ((await tx.get(ref)).exists()) return false;
    tx.set(ref, { gid: 'goa', name: 'Goa trip', updatedAt: now() });
    return true;
  });
  assert.equal(await yes(pick('NEW234')), true);
  assert.equal(await yes(pick('NEW234')), false);
});

test('only you can say where to pay you', async () => {
  await setUp((db) => updateDoc(doc(db, 'groups/goa'), { upi: { asha: 'asha@bank' } }));
  const change = (db, fields) => updateDoc(doc(db, 'groups/goa'), { ...fields, updatedAt: now() });
  const ravi = as('ravi');
  await no(change(ravi, { 'upi.asha': 'ravi@bank' }));
  await no(change(ravi, { 'upi.asha': deleteField() }));
  await no(change(ravi, { upi: { ravi: 'ravi@bank' } })); // would wipe Asha's
  await no(change(ravi, { 'upi.ravi': 'ravi@bank', 'upi.priya': 'ravi@bank' }));
  await yes(change(ravi, { 'upi.ravi': 'ravi@bank' }));
  await yes(change(ravi, { name: 'Goa again' }));
  await yes(change(ravi, { 'upi.ravi': deleteField() }));
  await yes(change(as('asha'), { 'upi.asha': 'asha@newbank' }));

  const start = (id, upi) => setDoc(doc(ravi, `groups/${id}`), group({ createdBy: 'ravi', upi }));
  await no(start('trap', { ravi: 'ravi@bank', asha: 'ravi@bank' }));
  await yes(start('fine', { ravi: 'ravi@bank' }));

  const priya = as('priya');
  await no(seat(priya, 'p', { uid: 'priya' }, { 'upi.asha': 'priya@bank' }));
  await yes(seat(priya, 'p', { uid: 'priya' }));
  await yes(change(priya, { 'upi.priya': 'priya@bank' }));
});

test('leaving works, and ends access', async () => {
  const db = as('ravi');
  const b = writeBatch(db);
  b.update(doc(db, 'groups/goa'), { 'members.r.left': true, 'members.r.uid': null, uids: arrayRemove('ravi'), updatedAt: now() });
  b.set(doc(db, 'groups/goa/activity/bye'), act('ravi', { type: 'left' }));
  await yes(b.commit());
  await no(getDoc(doc(db, 'groups/goa')));
  await no(getDocs(collection(db, 'groups/goa/entries')));
  await no(setDoc(doc(db, 'groups/goa/entries/e9'), entry()));
});

test('someone removed cannot come back with the old link', async () => {
  const ravi = as('ravi');
  await yes(setDoc(doc(ravi, 'groups/goa/joins/ravi'), { token: TOKEN, updatedAt: now() }));
  const asha = as('asha');
  const b = writeBatch(asha);
  b.update(doc(asha, 'groups/goa'), { 'members.r.left': true, 'members.r.uid': null, uids: arrayRemove('ravi'), updatedAt: now() });
  b.set(doc(asha, 'groups/goa/secrets/invite'), { token: 'd'.repeat(24), updatedAt: now() });
  b.set(doc(asha, 'groups/goa/activity/out'), act('asha', { type: 'removed' }));
  await yes(b.commit());
  await no(getDoc(doc(ravi, 'groups/goa')));
  await no(seat(ravi, 'r', { uid: 'ravi' }));
});

test('moving in from guest mode keeps old dates and other names', async () => {
  const db = as('meena');
  const old = Timestamp.fromMillis(1700000000000);
  const g = group({ members: { m: { name: 'Meena', uid: 'meena' }, r: { name: 'Ravi', uid: 'ravi' } }, uids: ['meena'], createdBy: 'meena', createdAt: old });
  // Runs twice, as it would if the connection dropped half way.
  for (let i = 0; i < 2; i++) {
    await yes(setDoc(doc(db, 'groups/moved'), g));
    await yes(setDoc(doc(db, 'groups/moved/entries/e'), entry({ createdAt: old })));
    await yes(setDoc(doc(db, 'groups/moved/activity/a'), act('meena', { at: old })));
    await yes(setDoc(doc(db, 'groups/moved/activity/b'), act('ravi', { at: old })));
    await yes(setDoc(doc(db, 'groups/moved/comments/c'), act('ravi', { at: old })));
  }
  await yes(updateDoc(doc(db, 'groups/moved'), { uids: arrayUnion('ravi'), updatedAt: now() }));
  await yes(getDocs(collection(as('ravi'), 'groups/moved/entries')));
  // Shared now, so the exception is over.
  await no(setDoc(doc(db, 'groups/moved/activity/z'), act('ravi')));
});

test('a long import fits in one batch', async () => {
  const db = as('asha');
  const b = writeBatch(db);
  for (let i = 0; i < 40; i++) b.set(doc(db, `groups/goa/entries/i${i}`), entry());
  await yes(b.commit());
});

test('two phones adding the same repeating bill make one', async () => {
  const add = (db) => runTransaction(db, async (tx) => {
    const ref = doc(db, 'groups/goa/entries/rent_20261201');
    if ((await tx.get(ref)).exists()) return false;
    tx.set(ref, entry({ title: 'Rent' }));
    return true;
  });
  const done = await Promise.all([add(as('asha')), add(as('ravi'))]);
  assert.deepEqual(done.sort(), [false, true]);
});

test('interest on a bill has to make sense', async () => {
  const bill = (interest) => entry({ interest });
  const fine = { freeUntil: '2027-01-05', rate: 2, per: 'month' };
  const at = (n) => doc(as('asha'), `groups/goa/entries/${n}`);
  await yes(setDoc(at('ok1'), bill(fine)));
  await yes(setDoc(at('ok2'), bill({ ...fine, rate: 0.5 })));
  await yes(setDoc(at('ok3'), bill({ ...fine, rate: 60, per: 'year' })));
  await yes(setDoc(at('ok4'), bill(null)));
  await no(setDoc(at('bad1'), bill({ ...fine, rate: 20 })));
  await no(setDoc(at('bad2'), bill({ ...fine, rate: -2 })));
  await no(setDoc(at('bad3'), bill({ ...fine, rate: '2' })));
  await no(setDoc(at('bad4'), bill({ ...fine, freeUntil: 'soon' })));
  await no(setDoc(at('bad5'), bill({ rate: 2, per: 'month' })));
  await no(setDoc(at('bad6'), bill({ ...fine, rate: 60 })));
  await no(setDoc(at('bad7'), bill('2%')));
});

test('interest can always be taken off, and other changes go through', async () => {
  await setUp((db) => setDoc(doc(db, 'groups/goa/entries/odd'), entry({ interest: { freeUntil: 'x', rate: 900 } })));
  const odd = doc(as('ravi'), 'groups/goa/entries/odd');
  await yes(updateDoc(odd, { title: 'Dinner by the sea', updatedAt: now() }));
  await no(updateDoc(odd, { interest: { freeUntil: 'x', rate: 901 }, updatedAt: now() }));
  await yes(updateDoc(odd, { interest: null, updatedAt: now() }));
  await no(updateDoc(doc(as('meera'), 'groups/goa/entries/odd'), { interest: null, updatedAt: now() }));
});

test('so does the interest a group starts new bills with', async () => {
  const goa = doc(as('ravi'), 'groups/goa');
  const set = (interest) => updateDoc(goa, { interest, updatedAt: now() });
  await yes(set({ freeDays: 30, freeUntil: null, rate: 2, per: 'month' }));
  await yes(set({ freeDays: null, freeUntil: '2027-01-15', rate: 2, per: 'month' }));
  await no(set({ freeDays: 30, freeUntil: null, rate: 9, per: 'month' }));
  await no(set({ freeDays: -1, freeUntil: null, rate: 2, per: 'month' }));
  await no(set({ freeDays: 3000, freeUntil: null, rate: 2, per: 'month' }));
  await no(set({ rate: 2, per: 'month' }));
  await yes(set(null));
  await yes(updateDoc(goa, { name: 'Goa', updatedAt: now() }));
});

// ---- finding friends by number ----

const CODE = '1'.repeat(64), OTHER = '2'.repeat(64);
const PHOTO = 'https://lh3.googleusercontent.com/a/abc=s96-c';
/** What the app writes when someone enters their number. */
const claim = (uid, code = CODE, card = {}) => {
  const db = as(uid), b = writeBatch(db);
  b.set(doc(db, `users/${uid}`), { name: uid, phoneKey: code, updatedAt: now() }, { merge: true });
  b.set(doc(db, `numbers/${code}/owners/${uid}`), { name: uid, photoUrl: PHOTO, updatedAt: now(), ...card });
  return b.commit();
};
const wait = (uid, code = CODE) => setDoc(doc(as(uid), `numbers/${code}/waiting/${uid}`), { updatedAt: now() });
const hello = (from, to, over = {}) =>
  setDoc(doc(as(from), `users/${to}/hellos/${from}`), { name: from, photoUrl: PHOTO, phoneKey: CODE, updatedAt: now(), ...over });

test('you can give one number, and only for yourself', async () => {
  await yes(claim('rohan'));
  await yes(claim('rohan', CODE, { photoUrl: null }));
  await no(claim('rohan', CODE, { photoUrl: 'https://example.com/who-looks.png' }));
  await no(claim('rohan', CODE, { photoUrl: 'https://example.com/a.googleusercontent.com/x' }));
  await no(claim('rohan', CODE, { name: 'x'.repeat(101) }));
  await no(claim('rohan', CODE, { phone: '+919876543210' }));
  const db = as('rohan');
  // A second one, while the profile says the first.
  await no(setDoc(doc(db, `numbers/${OTHER}/owners/rohan`), { name: 'Rohan', updatedAt: now() }));
  await no(setDoc(doc(db, `numbers/${CODE}/owners/ravi`), { name: 'Ravi', updatedAt: now() }));
  await no(setDoc(doc(nobody(), `numbers/${CODE}/owners/rohan`), { name: 'Rohan', updatedAt: now() }));
  // Moving to a new number takes the old one along.
  const b = writeBatch(db);
  b.delete(doc(db, `numbers/${CODE}/owners/rohan`));
  b.update(doc(db, 'users/rohan'), { phoneKey: OTHER, updatedAt: now() });
  b.set(doc(db, `numbers/${OTHER}/owners/rohan`), { name: 'Rohan', photoUrl: null, updatedAt: now() });
  await yes(b.commit());
  await no(deleteDoc(doc(as('asha'), `numbers/${OTHER}/owners/rohan`)));
});

test('someone is found by their number, and never without it', async () => {
  await claim('rohan');
  await yes(getDocs(collection(as('asha'), `numbers/${CODE}/owners`)));
  await no(getDocs(collection(nobody(), `numbers/${CODE}/owners`)));
  await no(getDocs(collection(as('asha'), 'numbers')));
  await no(getDocs(collectionGroup(as('asha'), 'owners')));
  await no(getDocs(collectionGroup(as('asha'), 'waiting')));
  await no(getDocs(collectionGroup(as('asha'), 'hellos')));
});

test('who waits for a number is seen only by whoever has it', async () => {
  await yes(wait('asha'));
  await no(setDoc(doc(as('asha'), `numbers/${CODE}/waiting/ravi`), { updatedAt: now() }));
  await no(setDoc(doc(as('asha'), `numbers/${CODE}/waiting/asha`), { updatedAt: now(), name: 'Rohan owes me' }));
  await no(getDocs(collection(as('rohan'), `numbers/${CODE}/waiting`)));
  await claim('rohan');
  assert.deepEqual((await yes(getDocs(collection(as('rohan'), `numbers/${CODE}/waiting`)))).docs.map((d) => d.id), ['asha']);
  await no(getDocs(collection(as('stranger'), `numbers/${CODE}/waiting`)));
  await no(deleteDoc(doc(as('rohan'), `numbers/${CODE}/waiting/asha`)));
  await yes(deleteDoc(doc(as('asha'), `numbers/${CODE}/waiting/asha`)));
});

test('only someone with the number can say hello, only to who waits, and only once', async () => {
  await no(hello('rohan', 'asha'));
  await claim('rohan');
  await no(hello('rohan', 'asha'));
  await wait('asha');
  await no(hello('stranger', 'asha'));
  await no(hello('rohan', 'asha', { phoneKey: OTHER }));
  await no(hello('rohan', 'asha', { phoneKey: 'x/../y' }));
  await no(hello('rohan', 'asha', { photoUrl: 'https://example.com/x.png' }));
  await no(hello('rohan', 'asha', { no: false }));
  await no(hello('rohan', 'ravi'));
  await no(setDoc(doc(as('rohan'), 'users/asha/hellos/ravi'), { name: 'Ravi', phoneKey: CODE, updatedAt: now() }));
  await yes(hello('rohan', 'asha'));
  // The answer is not theirs to read, nor to change.
  await yes(updateDoc(doc(as('asha'), 'users/asha/hellos/rohan'), { no: true, updatedAt: now() }));
  await no(getDoc(doc(as('rohan'), 'users/asha/hellos/rohan')));
  await no(hello('rohan', 'asha'));
  await no(updateDoc(doc(as('rohan'), 'users/asha/hellos/rohan'), { no: false, updatedAt: now() }));
  await no(deleteDoc(doc(as('rohan'), 'users/asha/hellos/rohan')));
});

test('until you say it is them, a number opens nothing', async () => {
  await claim('rohan');
  await wait('asha');
  await hello('rohan', 'asha');
  const db = as('rohan');
  await no(getDoc(doc(db, 'users/asha')));
  await no(getDocs(collection(db, 'users/asha/people')));
  await no(getDoc(doc(db, 'groups/goa')));
  await no(getDocs(collection(db, 'groups/goa/entries')));
  await no(updateDoc(doc(db, 'groups/goa'), { 'members.p.uid': 'rohan', uids: arrayUnion('rohan'), updatedAt: now() }));
});

test('saying it is them opens all shared bills in one step, and it can be taken back', async () => {
  await claim('rohan');
  await wait('asha');
  await hello('rohan', 'asha');
  const many = Array.from({ length: 24 }, (_, i) => `g${i}`);
  await setUp(async (db) => {
    await setDoc(doc(db, 'users/asha/people/v'), { name: 'Rohan', waits: CODE, updatedAt: now() });
    for (const g of many) {
      await setDoc(doc(db, `groups/${g}`), group({
        members: { a: { name: 'Asha', uid: 'asha' }, v: { name: 'Rohan', uid: null, contact: 'asha/v' } }, uids: ['asha'],
      }));
    }
  });
  const db = as('asha');
  const b = writeBatch(db);
  b.update(doc(db, 'users/asha/people/v'), { uid: 'rohan', waits: null, updatedAt: now() });
  b.delete(doc(db, `numbers/${CODE}/waiting/asha`));
  b.delete(doc(db, 'users/asha/hellos/rohan'));
  for (const g of many) {
    b.update(doc(db, `groups/${g}`), { 'members.v.uid': 'rohan', 'members.v.photoUrl': PHOTO, uids: arrayUnion('rohan'), updatedAt: now() });
  }
  await yes(b.commit());
  await yes(getDoc(doc(as('rohan'), 'groups/g7')));
  const back = writeBatch(db);
  back.update(doc(db, 'users/asha/people/v'), { uid: null, updatedAt: now() });
  back.set(doc(db, 'users/asha/hellos/rohan'), { name: 'Rohan', photoUrl: null, phoneKey: CODE, no: true, updatedAt: now() });
  for (const g of many) {
    back.update(doc(db, `groups/${g}`), { 'members.v.uid': null, 'members.v.photoUrl': null, uids: arrayRemove('rohan'), updatedAt: now() });
  }
  await yes(back.commit());
  await no(getDoc(doc(as('rohan'), 'groups/g7')));
});
