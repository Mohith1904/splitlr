// Tells the other people in a group when someone changes something.
// Runs on Cloudflare Workers, whose free plan is far more than friends need.
//
// After saving a change, the app sends its ID here along with the person's own
// sign-in. The change is then read from Firestore *as that person*, so the
// security rules decide: nobody can announce something in a group they aren't
// in, or something that didn't happen.
//
// Private debts never come through here. The app doesn't send them, and this
// only ever reads groups and the list of phones to notify.

const DAY = 24 * 60 * 60 * 1000;
const isId = (x) => typeof x === 'string' && /^[A-Za-z0-9_-]{1,64}$/.test(x);
const CORS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'POST',
  'access-control-allow-headers': 'authorization, content-type',
  'access-control-max-age': '86400',
};

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') return new Response(null, { headers: CORS });
    if (request.method !== 'POST') return reply(405, 'Use POST');
    try {
      return await handle(request, env);
    } catch (e) {
      if (e instanceof Refused) return reply(e.status, e.message);
      console.error(e.message);
      return reply(502, "Couldn't send the notification");
    }
  },
};

class Refused extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const reply = (status, message, more = {}) => Response.json({ message, ...more }, { status, headers: CORS });

async function handle(request, env) {
  const signIn = request.headers.get('authorization') ?? '';
  const me = uidIn(signIn);
  const { group: gid, activity: id, asking, hello } = await request.json().catch(() => ({}));
  if (!me) throw new Refused(401, 'Sign in first');
  if (!isId(hello) && (!isId(gid) || (!asking && !isId(id)))) throw new Refused(400, 'Say which group and change');

  const account = JSON.parse(env.SERVICE_ACCOUNT);
  const db = new Firestore(account.project_id);
  const asApp = async () => `Bearer ${await accessToken(account)}`;

  let group, messageFor, tag;
  if (hello) {
    // The rest of this is read as the service itself, so first Firestore has to say that
    // this sign-in is genuine.
    await db.get(`users/${me}`, signIn);
    // Someone who signed in with the number of a friend who waits for them. The rules only
    // let that be written if both are true, and only once.
    const card = await db.get(`users/${hello}/hellos/${me}`, await asApp());
    if (card.no || Date.now() - card.updatedAt > DAY) throw new Refused(400, 'Too old');
    group = { uids: [hello] };
    tag = `hello-${me}`;
    messageFor = () => ({
      title: `${clip(card.name)} joined Splitlr`,
      body: 'They have the number of someone in your list. Is it them?',
      path: '/activity',
    });
  } else if (asking) {
    // Someone who isn't in the group yet, so they can't read it themselves.
    const ask = await db.get(`groups/${gid}/requests/${me}`, signIn);
    if (Date.now() - ask.updatedAt > DAY) throw new Refused(400, 'Too old');
    group = await db.get(`groups/${gid}`, await asApp());
    tag = `ask-${me}`;
    messageFor = () => ({
      title: group.name,
      body: `${ask.name} wants to join. Open the app to let them in.`,
      path: '/activity',
    });
  } else {
    const [g, activity] = await Promise.all([
      db.get(`groups/${gid}`, signIn),
      db.get(`groups/${gid}/activity/${id}`, signIn),
    ]);
    if (activity.byUid !== me) throw new Refused(403, 'Not your change');
    if (Date.now() - activity.at > DAY) throw new Refused(400, 'Too old');
    group = g;
    tag = id;
    const entry = isId(activity.entryId)
      ? await db.get(`groups/${gid}/entries/${activity.entryId}`, signIn).catch(() => null)
      : null;
    messageFor = (uid) => describe(activity, group, entry, uid);
  }
  if (group.deleted && !asking) return reply(200, 'Nobody to tell', { sent: 0 });

  const others = group.uids.filter((uid) => uid !== me);
  if (!others.length) return reply(200, 'Nobody to tell', { sent: 0 });

  // Free Workers may make 50 requests each time, and a few are already used.
  const phones = (await db.phones(others, await asApp())).slice(0, 40);
  const results = await Promise.all(phones.map(async ({ uid, fid }) => {
    const { title, body, path } = messageFor(uid);
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
      method: 'POST',
      headers: { authorization: await asApp(), 'content-type': 'application/json' },
      body: JSON.stringify({
        message: {
          fid,
          notification: { title, body },
          data: { path },
          // The tag makes a repeat replace the first one instead of piling up.
          android: { priority: 'HIGH', notification: { channel_id: 'friends', tag, visibility: 'PRIVATE' } },
        },
      }),
    });
    // 404 means the app was removed from that phone.
    if (!res.ok && res.status !== 404) console.error('FCM', res.status, (await res.text()).slice(0, 300));
    return res.ok;
  }));
  return reply(200, 'Done', { sent: results.filter(Boolean).length });
}

// ---- What it says ----------------------------------------------------------

// `, free until 5 Jan, then 2% a month`. Who joined a bill later has more time.
function terms(t, who) {
  const own = t?.later?.[who];
  const day = /^(\d{4})-(\d{2})-(\d{2})$/.exec(own > t?.freeUntil ? own : t?.freeUntil ?? '');
  if (!day || !(t.rate > 0)) return '';
  const month = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][day[2] - 1];
  return `, free until ${+day[3]} ${month}, then ${t.rate}% a ${t.per === 'year' ? 'year' : 'month'}`;
}

/** The notification for one person. */
export function describe(a, group, entry, uid) {
  const direct = group.kind === 'direct';
  const mine = Object.entries(group.members).find(([, m]) => m.uid === uid)?.[0];
  const money = a.amount ? show(a.amount, a.currency) : '';
  const path = a.entryId ? `/groups/${group.id}/e/${a.entryId}` : `/groups/${group.id}`;
  const say = (body) => ({ title: direct ? a.by : group.name, body: clip(body), path });

  // What this expense means for the person reading.
  let share = '';
  if (entry && entry.kind === 'expense' && mine) {
    const net = (entry.paid?.[mine] ?? 0) - (entry.owed?.[mine] ?? 0);
    share = net > 0
      ? `. You get back ${show(net, entry.currency)}`
      : net < 0
        ? `. You owe ${show(-net, entry.currency)}${terms(entry.interest, mine)}`
        : `. You're not part of it`;
  }

  // Only for whoever it was let go for.
  const gone = entry?.letGo > 0 && entry.paid?.[mine] ? `, who let the ${show(entry.letGo, entry.currency)} interest go` : '';

  switch (a.type) {
    case 'added': return say(`${a.by} added ${a.title}, ${money}${share}`);
    case 'edited': return say(`${a.by} changed ${a.title}, ${money}${share}`);
    case 'deleted': return say(`${a.by} deleted ${a.title}, ${money}`);
    case 'restored': return say(`${a.by} restored ${a.title}, ${money}${share}`);
    case 'paid':
    case 'poolIn':
    case 'poolOut': return say(`${a.title}, ${money}. Recorded by ${a.by}${gone}`);
    case 'commented': return say(`${a.by} on ${a.title}: ${a.changes?.[0] ?? ''}`);
    case 'renamed': return say(`${a.by} renamed the group`);
    case 'membersAdded': return say(`${a.by} added ${a.title}`);
    case 'joined':
      if (a.title === a.by) return say(`${a.by} joined`);
      return say(group.members[mine]?.name === a.title ? `${a.by} let you in` : `${a.by} let ${a.title} in`);
    case 'linked': return say(`${a.by} added you. Open the app to see what you share.`);
    case 'left': return say(`${a.by} left the group`);
    case 'removed': return say(`${a.by} removed ${a.title}`);
    case 'groupRestored': return say(`${a.by} restored the group`);
    case 'imported': return say(`${a.by} brought in ${a.title}`);
    case 'interest': return say(`${a.by} changed the interest. ${(a.changes ?? []).join('. ')}`);
    case 'shown': return say(`${a.by} shared ${a.title} with you${money && `, ${money}`}`);
    case 'created': return say(`${a.by} added you to the group`);
    default: return say(`${a.by} made a change`);
  }
}

const clip = (s) => (s.length > 240 ? `${s.slice(0, 239)}…` : s);

// The same symbols and decimals as the app. worker.test.js compares them.
const SYMBOL = {
  INR: '₹', USD: '$', EUR: '€', GBP: '£', SGD: 'S$', THB: '฿', MYR: 'RM', IDR: 'Rp', VND: '₫', JPY: '¥', CNY: 'CN¥',
  HKD: 'HK$', KRW: '₩', TWD: 'NT$', PHP: '₱', AUD: 'A$', NZD: 'NZ$', CAD: 'C$', TRY: '₺', ILS: '₪', ZAR: 'R',
  GEL: '₾', KZT: '₸', AZN: '₼', BRL: 'R$', MXN: 'MX$',
};
const NO_DECIMALS = new Set(['IDR', 'VND', 'JPY', 'KRW', 'HUF']);
const THREE_DECIMALS = new Set(['OMR', 'KWD', 'BHD']);

/** 123450 in INR becomes ₹1,234.50. */
export function show(minor, code) {
  const decimals = NO_DECIMALS.has(code) ? 0 : THREE_DECIMALS.has(code) ? 3 : 2;
  const value = minor / 10 ** decimals;
  const symbol = SYMBOL[code] ?? code;
  const digits = value.toLocaleString(code === 'INR' ? 'en-IN' : 'en-US', {
    minimumFractionDigits: Number.isInteger(value) ? 0 : decimals,
    maximumFractionDigits: decimals,
  });
  return `${symbol}${/[A-Za-z]$/.test(symbol) ? '\u00A0' : ''}${digits}`;
}

// ---- Google ----------------------------------------------------------------

/** Who a sign-in belongs to. It isn't checked here: Firestore does that when it's used for reading. */
function uidIn(header) {
  try {
    const part = header.split('.')[1].replaceAll('-', '+').replaceAll('_', '/');
    const { sub } = JSON.parse(atob(part));
    return isId(sub) ? sub : null;
  } catch {
    return null;
  }
}

class Firestore {
  constructor(project) {
    this.url = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;
  }

  async get(path, authorization) {
    const res = await fetch(`${this.url}/${path}`, { headers: { authorization } });
    if (res.status === 401) throw new Refused(401, 'Sign in again');
    if (res.status === 403 || res.status === 404) throw new Refused(403, 'Not in your groups');
    if (!res.ok) throw new Error(`Firestore ${res.status} for ${path.split('/')[0]}`);
    return { ...plain((await res.json()).fields), id: path.split('/').pop() };
  }

  /** Every phone that belongs to one of these people. */
  async phones(uids, authorization) {
    const lists = [];
    for (let i = 0; i < uids.length; i += 30) lists.push(uids.slice(i, i + 30));
    const found = await Promise.all(lists.map(async (some) => {
      const res = await fetch(`${this.url}:runQuery`, {
        method: 'POST',
        headers: { authorization, 'content-type': 'application/json' },
        body: JSON.stringify({
          structuredQuery: {
            from: [{ collectionId: 'devices', allDescendants: true }],
            where: {
              fieldFilter: {
                field: { fieldPath: 'uid' },
                op: 'IN',
                value: { arrayValue: { values: some.map((stringValue) => ({ stringValue })) } },
              },
            },
            limit: 100,
          },
        }),
      });
      if (!res.ok) throw new Error(`Firestore ${res.status} for devices: ${(await res.text()).slice(0, 300)}`);
      return res.json();
    }));
    return found.flat().flatMap(({ document: d }) => {
      if (!d) return [];
      // Trust where the record is kept, not what it says. Otherwise anyone
      // could list their own phone under a friend's name.
      const [, owner] = d.name.match(/\/documents\/users\/([^/]+)\/devices\/[^/]+$/) ?? [];
      const { uid, fid } = plain(d.fields);
      return owner && owner === uid && fid ? [{ uid, fid }] : [];
    });
  }
}

/** Turns Firestore's `{stringValue: 'x'}` wrappers into ordinary values. */
function plain(fields = {}) {
  const read = (v) => {
    const [kind, x] = Object.entries(v)[0];
    switch (kind) {
      case 'integerValue': return Number(x);
      case 'timestampValue': return Date.parse(x);
      case 'mapValue': return plain(x.fields);
      case 'arrayValue': return (x.values ?? []).map(read);
      case 'nullValue': return null;
      default: return x;
    }
  };
  return Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, read(v)]));
}

let pass = { token: null, until: 0 };

/** This service's own sign-in, good for an hour. */
async function accessToken(account) {
  if (pass.until > Date.now() + 60_000) return pass.token;
  const now = Math.floor(Date.now() / 1000);
  const claims = {
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  };
  const text = (s) => new TextEncoder().encode(s);
  const encode = (bytes) =>
    btoa(String.fromCharCode(...new Uint8Array(bytes))).replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '');
  const unsigned = `${encode(text('{"alg":"RS256","typ":"JWT"}'))}.${encode(text(JSON.stringify(claims)))}`;
  const pem = atob(account.private_key.replace(/-----[A-Z ]+-----|\s/g, ''));
  const rsa = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
  const key = await crypto.subtle.importKey('pkcs8', Uint8Array.from(pem, (c) => c.charCodeAt(0)), rsa, false, ['sign']);
  const signature = await crypto.subtle.sign(rsa, key, text(unsigned));
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${unsigned}.${encode(signature)}`,
    }),
  });
  if (!res.ok) throw new Error(`Google sign-in ${res.status}. Check the SERVICE_ACCOUNT secret.`);
  const { access_token: token, expires_in: seconds } = await res.json();
  pass = { token, until: Date.now() + seconds * 1000 };
  return token;
}
