// Connects the app to your own Firebase project and writes splitlr.config.json.
// Safe to run again: it skips whatever is already there.
//
//   npx firebase-tools@16.0.1 login
//   node tool/setup.mjs your-project-id
//
// docs/SETUP.md has the two things to click in the Firebase console first.
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const TOOLS = 'firebase-tools@16.0.1';
const PACKAGE = 'app.splitlr.mobile';
const root = fileURLToPath(new URL('..', import.meta.url));
const configFile = `${root}splitlr.config.json`;

const project = process.argv[2];
if (!project || !/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(project)) {
  stop('Say which project, like this:  node tool/setup.mjs your-project-id\n' +
    "The ID is under the project's name in the Firebase console.");
}

const step = (text) => console.log(`\n${text}`);
const done = (text) => console.log(`  ✓ ${text}`);

function stop(text) {
  console.error(`\n${text}`);
  process.exit(1);
}

/** Runs one Firebase command and returns its answer. */
function firebase(args, { show = false } = {}) {
  const run = spawnSync('npx', ['--yes', TOOLS, ...args, '--non-interactive', ...(show ? [] : ['--json'])], {
    cwd: root,
    encoding: 'utf8',
    shell: process.platform === 'win32',
    stdio: show ? 'inherit' : ['ignore', 'pipe', 'pipe'],
    maxBuffer: 32 * 1024 * 1024,
  });
  if (run.error) stop(`Couldn't run npx: ${run.error.message}\nInstall Node.js 22 or newer from https://nodejs.org first.`);
  if (show) {
    if (run.status !== 0) stop('That step failed. The reason is above. Fix it, then run this again.');
    return null;
  }
  let answer;
  try {
    answer = JSON.parse(run.stdout.slice(run.stdout.indexOf('{')));
  } catch {
    stop(`Firebase gave an answer I couldn't read:\n${(run.stdout + run.stderr).slice(-800)}`);
  }
  if (answer.status !== 'success') stop(`Firebase said: ${answer.error}`);
  return answer.result ?? [];
}

const mine = ['--project', project];

step('Signing in');
const accounts = firebase(['login:list']);
if (!accounts.length) stop(`You're not signed in. Run this first:  npx ${TOOLS} login`);
done(`as ${accounts[0].user?.email ?? 'you'}`);

const known = firebase(['projects:list']).find((p) => p.projectId === project);
if (!known) {
  stop(`This account has no project called ${project}.\n` +
    'Create it at https://console.firebase.google.com, or sign in with the account that has it.');
}
done(`project ${known.displayName ?? project}`);

step('Website address');
// A project can have more addresses than its own. "site" in firebase.json says which one to use.
const chosen = JSON.parse(readFileSync(`${root}firebase.json`, 'utf8')).hosting.site;
let sites = firebase(['hosting:sites:list', ...mine]);
sites = sites.sites ?? sites;
let site = chosen
  ? sites.find((s) => s.name?.split('/').pop() === chosen)
  : (sites.find((s) => s.type === 'DEFAULT_SITE') ?? sites[0]);
if (!site) {
  firebase(['hosting:sites:create', chosen ?? project, ...mine]);
  site = { defaultUrl: `https://${chosen ?? project}.web.app` };
}
const origin = (site.defaultUrl ?? `https://${project}.web.app`).replace(/\/$/, '');
done(origin);

step('Apps');
const apps = firebase(['apps:list', ...mine]);
let web = apps.find((a) => a.platform === 'WEB');
if (web) done('web app is there');
else {
  web = firebase(['apps:create', 'WEB', 'Splitlr', ...mine]);
  done('added the web app');
}
let android = apps.find((a) => a.platform === 'ANDROID' && (a.packageName ?? a.namespace) === PACKAGE);
if (android) done('Android app is there');
else {
  android = firebase(['apps:create', 'ANDROID', 'Splitlr', '--package-name', PACKAGE, ...mine]);
  done('added the Android app');
}

// Google only signs people in to an app signed with a key it knows.
const { sha1 } = JSON.parse(readFileSync(`${root}android/fingerprints.json`, 'utf8'));
const plain = (s) => s.replaceAll(':', '').toLowerCase();
const keys = firebase(['apps:android:sha:list', android.appId, ...mine]);
if (keys.some((k) => plain(k.shaHash) === plain(sha1))) done('signing key is registered');
else {
  firebase(['apps:android:sha:create', android.appId, plain(sha1), ...mine]);
  done('registered the signing key');
}

step('Database and security rules');
firebase(['deploy', '--only', 'firestore', ...mine], { show: true });

step('Settings for the app');
const w = firebase(['apps:sdkconfig', 'WEB', web.appId, ...mine]).sdkConfig;
const g = JSON.parse(firebase(['apps:sdkconfig', 'ANDROID', android.appId, ...mine]).fileContents);
const client = g.client.find((c) => c.client_info.android_client_info?.package_name === PACKAGE);
const google = [...(client.oauth_client ?? []), ...(client.services?.appinvite_service?.other_platform_oauth_client ?? [])]
  .find((o) => o.client_type === 3)?.client_id;
if (!google) {
  stop('Google sign-in is still off. Turn it on here, then run this again:\n' +
    `https://console.firebase.google.com/project/${project}/authentication/providers`);
}
const before = existsSync(configFile) ? JSON.parse(readFileSync(configFile, 'utf8')) : {};
writeFileSync(configFile, `${JSON.stringify({
  FIREBASE_PROJECT_ID: project,
  FIREBASE_SENDER_ID: w.messagingSenderId,
  FIREBASE_WEB_API_KEY: w.apiKey,
  FIREBASE_WEB_APP_ID: w.appId,
  FIREBASE_ANDROID_API_KEY: client.api_key[0].current_key,
  FIREBASE_ANDROID_APP_ID: client.client_info.mobilesdk_app_id,
  GOOGLE_WEB_CLIENT_ID: google,
  WEB_ORIGIN: origin,
  PUSH_URL: before.PUSH_URL ?? '',
}, null, 2)}\n`);
done('wrote splitlr.config.json (nothing in it is secret)');

// Google only signs people in on addresses it was told about.
const { host } = new URL(origin);
const allowed = await fetch(`https://identitytoolkit.googleapis.com/v1/projects?key=${w.apiKey}`, {
  headers: { referer: `${origin}/` },
}).then((r) => r.json()).then((r) => r.authorizedDomains).catch(() => null);
if (allowed && !allowed.includes(host)) {
  console.log(`\nOne thing to click: add ${host} here, or nobody can sign in on the website:\n` +
    `https://console.firebase.google.com/project/${project}/authentication/settings`);
}
console.log('\nAll set. Next: build the app with these settings. See step 4 in docs/SETUP.md.');
