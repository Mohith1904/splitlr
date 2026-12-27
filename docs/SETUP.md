# Connect Splitlr to your own Firebase

The app works without any of this: everything stays on your phone. Do this when
you want to share groups with friends, keep two devices in step, or put the web
app online.

Everything here fits in the free plans. Firebase's free Spark plan doesn't ask
for a card.

**You need** a Google account and a computer with
[Node.js](https://nodejs.org) 22.19 or newer. Run every command from the folder
that has `firebase.json` in it, and swap `your-project-id` for your own.

> If `tool/setup.mjs` stops, it says why, and it is safe to run again.
> [Doing it by hand](#doing-it-by-hand) gives the same result.

## 1. Create the project

1. Open <https://console.firebase.google.com> and create a project.
2. Pick the project ID with care. It becomes the web address,
   `https://your-project-id.web.app`, and can't be changed later. You can
   [add another address](#another-address), though.
3. Say no to Google Analytics. The app doesn't use it.

## 2. Turn on Google sign-in

In the same project, open **Security > Authentication > Get started > Sign-in
method > Google**. Turn it on, choose your email as the support email, and save.

## 3. Let the script do the rest

Sign in with the same Google account:

```bash
npx firebase-tools@16.0.1 login
```

```bash
node tool/setup.mjs your-project-id
```

It adds the web and Android apps, registers the signing key, creates the
database in Mumbai, publishes the security rules, and writes
`splitlr.config.json`. Nothing in that file is secret. It only says which project
to talk to, and `firestore.rules` decides who can read what.

## 4. Build the app

You need Flutter 3.50.4 with the Android SDK. First put `splitlr.jks` and
`key.properties` back in the `android` folder. They came separately from the
source because they are the app's signature: a phone only accepts an update
signed with the same key.

```bash
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define-from-file=splitlr.config.json
```

```bash
flutter build web --release --wasm --web-content-hash --dart-define-from-file=splitlr.config.json
```

The phone app is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`.
Install it over the one you have. What you've already added stays, and signing in
copies it to your account.

## 5. Put the web app online

```bash
npx firebase-tools@16.0.1 deploy --only hosting,firestore:rules --project your-project-id
```

It opens at `https://your-project-id.web.app`. Friends don't need to install
anything: an invite link opens the group there, or in the Android app if they
have it.

### Another address

The project ID can't be changed, but the project can have more addresses, for
free. Best do this before you send any invites, because the links contain the
address.

1. In `firebase.json`, add the name you want as the first line under `hosting`:
   `"site": "your-name",`
2. Run `node tool/setup.mjs your-project-id` again. It reserves
   `https://your-name.web.app` and tells you where to allow it for signing in.
3. Build both apps again (step 4) and put the web app online (step 5).

## 6. Notify friends (optional)

A small service on Cloudflare's free plan tells the others in a group when
something changes. Without it, they see changes when they open the app.

**Make a key for it.** Open <https://shell.cloud.google.com> with the same Google
account and run these. The service uses it to read the database and to send
notifications. **Whoever has the key file can read everything in the database and
[sign in as anybody](https://firebase.google.com/docs/auth/admin/create-custom-tokens)**,
so treat it like the key to the whole app.

```bash
gcloud config set project your-project-id
```

```bash
gcloud iam service-accounts create splitlr-push --display-name="Splitlr notifications"
```

```bash
for role in datastore.viewer firebasecloudmessaging.admin; do
  gcloud projects add-iam-policy-binding your-project-id --condition=None \
    --member="serviceAccount:splitlr-push@your-project-id.iam.gserviceaccount.com" \
    --role="roles/$role"
done
```

```bash
gcloud iam service-accounts keys create the-key-file.json --iam-account=splitlr-push@your-project-id.iam.gserviceaccount.com
```

```bash
cloudshell download the-key-file.json
```

**Put it on Cloudflare.** Move the downloaded file into the `push` folder on your
computer. From that folder, run these. On Windows, use Command Prompt, because
PowerShell doesn't understand `<`.

```bash
npx wrangler@4.176.2 login
```

```bash
npx wrangler@4.176.2 secret put SERVICE_ACCOUNT < the-key-file.json
```

```bash
npx wrangler@4.176.2 deploy
```

**This key file is a secret.** Never share or paste it anywhere, and delete it
from your computer and Cloud Shell once this works.

The last command prints an address ending in `.workers.dev`. Put it in
`splitlr.config.json` as `PUSH_URL`, then repeat steps 4 and 5.

## 7. Let GitHub publish every update (optional)

With the code on GitHub, nobody has to build or deploy by hand any more. `.github/workflows/splitlr.yml` tests every change. What reaches the branch `main`
then goes live by itself:

- the security rules and the website, on Firebase
- the phone app, signed with your key, on the repository's **Releases** page. Open that
  page on your phone and tap `Splitlr-….apk`.

On your Mac, in the folder of the app, one command leads through all of it:

```bash
bash tool/to-github.sh your-name/your-repository
```

The first time it opens two pages and puts what to paste on your clipboard:

1. **GitHub** gets your settings and the signing key as the secret `SPLITLR_KEYS`. GitHub
   never shows it again, not even to you.
2. **Google** learns that this repository may publish to your Firebase project. No password
   is made for that: Google recognises the repository itself, and only its branch `main`.
   It can publish, but not read your database. What you paste is in
   `tool/let-github-publish.sh`.

Then it sends the code. Git asks for a password: that's an access token from
[GitHub's settings](https://github.com/settings/personal-access-tokens), for this one
repository, with **Contents** and **Workflows** set to **Read and write**. Your Mac
remembers it.

For a new version that came as a zip, run the same command again. It makes a pull request
then, which is tested first and goes live when you merge it. It sends the whole folder, so
use it only where the newest code is.

If you'd like a message on the phone for each new version, open **Settings > Secrets and
variables > Actions > Variables** in the repository and add one called `TESTERS`, with your
Google address in it. Several are separated by commas. Everyone in it gets an invitation
from Firebase App Distribution, which is free.

GitHub includes about 2,000 minutes a month for a private repository, and one update takes
around 30.

## Keep it installable in 2027

Splitlr doesn't come from the Play Store. From January 2027, Google is starting to
ask the makers of apps like this to register,
[one country after another](https://developer.android.com/blog/posts/android-developer-verification-2027).
Nothing changes until it reaches yours. After that, there are three ways to install
or update the app:

- **Register it, for free.** A
  [limited distribution account](https://support.google.com/android-developer-console/answer/17131204)
  covers up to 50 phones and doesn't ask for a government ID. It wants the package
  name, `app.splitlr.mobile`, and the certificate in `android/certificate.pem`. Then
  add each phone.
- **Allow it on one phone.** Android has a setting for apps that aren't registered.
  It takes a [one-time wait of a day](https://developer.android.com/developer-verification/guides/faq).
- **Install it from a computer** with `adb install`.

Google only registers names that haven't been seen on Android before, and doesn't
say how it decides. So register before you pass the app around. If the name is
turned down, the app needs a new one, and a backup file carries your data over.

## If it goes on the Play Store one day

Take the line with `READ_CONTACTS` out of `android/app/src/main/AndroidManifest.xml`
first. For apps made for Android 17 or later, Google
[only allows it](https://support.google.com/googleplay/android-developer/answer/16935362)
where the phone's own contact list isn't enough. Splitlr notices that the line is gone
and opens that list instead.

## What is free

| | Free each day |
|---|---|
| Database reads | 50,000 |
| Database writes | 20,000 |
| Notifications sent through Cloudflare | 100,000 changes |

The database holds 1 GiB in total. Bill photos are kept in it too, in a place of
their own and shrunk to at most 400 KB each, because Firebase's separate file
storage [needs a billing account](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024).
If you move to that later, only `lib/data/photos.dart` changes.

Limits can change: [Firestore](https://firebase.google.com/docs/firestore/quotas),
[Cloudflare Workers](https://developers.cloudflare.com/workers/platform/limits).

## If something doesn't work

| What you see | What to do |
|---|---|
| "Google sign-in isn't set up for this app yet" | Run step 3 again, then build again. If you signed the app with a different key, put that key's SHA-1 in `android/fingerprints.json` first. |
| "This web address isn't allowed to sign in yet" | In Firebase, open **Authentication > Settings > Authorized domains** and add the address. |
| An invite link opens the browser instead of the app | Put the web app online first (step 5), then reinstall the Android app. It checks the website when it's installed. |
| No notifications | In the app, open **Settings > Notifications**. On the phone, allow notifications for Splitlr. |
| Android says the developer isn't verified | See [Keep it installable in 2027](#keep-it-installable-in-2027). |
| Android won't install an update | It was signed with a different key. Back up in **Settings > Back up** before you remove the old one. |

## Doing it by hand

Use this only if the script in step 3 doesn't work.

1. In the project's **Settings > General > Your apps**, add an Android app with
   the package name `app.splitlr.mobile`. Under it, add the SHA-1 from
   `android/fingerprints.json`. Then add a web app with Hosting turned on.
2. In **Databases & Storage > Firestore**, create a database called `(default)`
   in `asia-south1`, in production mode.
3. Publish the rules:

   ```bash
   npx firebase-tools@16.0.1 deploy --only firestore --project your-project-id
   ```

4. Copy `splitlr.config.example.json` to `splitlr.config.json` and fill it in:

   | Setting | Where it is |
   |---|---|
   | `FIREBASE_PROJECT_ID` | Settings > General |
   | `FIREBASE_SENDER_ID` | `messagingSenderId` in the web app's settings |
   | `FIREBASE_WEB_API_KEY` | `apiKey` in the web app's settings |
   | `FIREBASE_WEB_APP_ID` | `appId` in the web app's settings |
   | `FIREBASE_ANDROID_API_KEY` | `current_key` in the Android app's `google-services.json` |
   | `FIREBASE_ANDROID_APP_ID` | `mobilesdk_app_id` in the same file |
   | `GOOGLE_WEB_CLIENT_ID` | Authentication > Sign-in method > Google > Web SDK configuration |
   | `WEB_ORIGIN` | `https://your-project-id.web.app` |
   | `PUSH_URL` | The address from step 6, or leave it empty |
