# Splitlr

Split expenses with friends, and keep a private record of who owes you. One
Flutter app for Android and the web, with no ads and no limits.

It works on its own, with everything kept on the device. To share groups with
friends, connect it to a free Firebase project: [docs/SETUP.md](docs/SETUP.md).

## What it does

- **Personal debts.** Write down what someone borrowed. They are never told, and it
  stays hidden if they join later. Due dates, reminders, part repayments. When the
  time is right, **make it public**: tick all or some of the entries, and your friend
  sees each one with its own date, note and photo, and hears about it once. New
  entries can be shown as you write them.
- **Interest, if you want it.** A bill or a loan is free until a day, and costs
  something after that. It works for one bill, for every new bill in a group, and for
  personal debts.
- **Groups and one-to-one.** Split equally, by exact amount, percent, shares,
  adjustment or item. Several people can pay. Debts are simplified.
- **People from your contacts.** The first time you press Contacts, Android asks
  whether Splitlr may read them. From then on the app has a list of its own, and finds
  people while you type a name. If you say no, the phone shows its own list and only
  hands over whoever you tap. Chrome on Android works that way too. A number is kept
  for you alone, never in a group.
- **Paying by UPI.** On Android you choose one of the payment apps on your phone. It
  opens with your friend's UPI ID copied, or their number, and you paste it there.
  Payment apps have to refuse a payment to a person that another app has filled in
  ([NPCI's UPI circular of 18 September 2026](https://www.npci.org.in/uploads/UPI_Consolidated_Circular_f9c023a0ef.pdf), 7.9).
  When you're back, Splitlr asks whether it went through and records it.
- **Found by number.** After signing in, everyone is asked for their mobile number and UPI
  ID once. If you added a friend with their number, you're asked "Is this your Rohan?" when
  they join. One tap, and every bill you share is on their side too, whether you added it
  before or after. The question stands in for a code by SMS, which costs money: anyone can
  type a number, but only you know whether it's them. See "Finding friends by number".
- **Telling a friend.** Splitlr sends no SMS and no WhatsApp message of its own, because
  both cost money. It writes one for you, with a link that lets them straight in, and opens
  the chat. You press send.
- **Joining.** An invite link joins at once. A group ID asks first, and anyone in
  the group can approve.
- **The rest.** Bill scanning (Android), currencies at each day's rate, repeating
  expenses, trip pool, your own spending and budgets, charts, search, UPI QR
  codes, import from Splitwise, backup, PIN and fingerprint lock, dark mode.

## Where things are

| Folder | What is in it |
|---|---|
| `lib/core` | Money: splitting, balances, simplifying, interest, reading bills and typed sentences. No Flutter in here. |
| `lib/data` | Saving things. `ledger.dart` is every change the app can make. The same code runs on the device's own storage and on Firestore. |
| `lib/app` | State, routes and build settings. |
| `lib/services` | Google sign-in, notifications, reminders, camera, lock. |
| `lib/ui` | Screens and the theme. How things move is in `motion.dart`; how Home comes in on the website is in `opening.dart` and `home_opening.dart`. What opens before it is in `web/film.js`, and on phones in `phone_start.dart`. |
| `assets/art` | Pictures. The wooden friends and their seat were made for Splitlr. Bill icons are Microsoft's Fluent Emoji and group photos are from Unsplash, with their licences beside them. |
| `assets/fonts` | Fonts, and the icons of Lucide, with their licences. |
| `firestore.rules` | Who can read and write what. This is what keeps private debts private. |
| `push` | The optional Cloudflare service that notifies friends. |
| `landing` | The page people see before they sign in: plain HTML and scripts, not in the app yet. |
| `tool` | Firebase setup, tests for the rules, `tool/words`: the words that decide which picture a bill gets, and `tool/landing`: the models and tests of the page before sign-in. |

## Try it

```bash
flutter run
```

Use `flutter run -d chrome` for the web. Without `splitlr.config.json` it keeps
everything on the device.

## How it looks

The logo is one coin, cut in two, its halves slid along the cut until they make an S.
It's drawn in `lib/ui/art.dart`, with the name beside it, so no font is needed. The
same outline is in `web/index.html` and `web/film.js` (while the site loads),
`web/icons/mark.svg` and `android/app/src/main/res/drawable`. On its own it stands on the brown of Home's
picture, `#54453A`.

Phones and the website share everything but their layout and fonts: Eczar with
Hanken Grotesk on phones, Archivo on wide windows. A few rules keep it calm:

- Most of a page is quiet grey and white. Warm brown is the second colour. Black is
  only for the thing to press, so there's one black button on most pages.
- Everything is round. The cut that goes through the logo is the exception, and it's kept for
  the one thing to press: the main button of a page, the message you can do something about,
  and the picture beside the name on a phone. A button beside another one stays whole
  (`lib/ui/cut.dart`). `test/cut_test.dart` and the walk through every page make sure that no
  word gets near it.
- Things move for 0.16 to 0.27 seconds, quick to start and soft to stop. They come
  out of what was pressed and go back into it, faster than they came.
- Small touches say what happened: digits turn over one by one, a wrong PIN shakes, a
  payment gets a tick. Paper rains for one thing only: nobody in a whole group owes
  anything any more, or you're settled with everyone.
  They're all in `lib/ui/touches.dart`.
- Words are few: a picture, a colour or a coin says it where it can. Green comes to
  you, rust is yours to pay. A screen reader still hears whole sentences (`said` in the
  shared parts). The coin, the round buttons and the tiles are in `lib/ui/parts.dart`.
- Large letters are for amounts. Where nothing is open it only says "All settled", once
  and in small words. Tiles are as tall as what is in them, and one with nothing to say
  isn't there. An empty stretch of the page is fine.
- Someone new sees what to do in pictures: photos for the ways to a group until they
  have one, six everyday bills to tap, and wooden friends who ask for theirs
  (`lib/ui/first_look.dart`).
- People have their own photo or a wooden figure. The letter Google draws for those who
  never chose a photo counts as none (`lib/services/letter_picture.dart`).
- Everything works with the keyboard as well. A line shows where you are, and only while
  you use the keys (`lib/ui/focus_ring.dart`).
- The start is the exception, on the website (`web/film.js`) and on phones
  (`lib/ui/phone_start.dart`). The logo gets its name, and the page is cut open along
  the logo's slash. On wide windows the pieces of Home come in behind it.
  - Now and then a film plays first: six friends owe each other eleven times, it comes
    down to one payment, and the last two hop on a coin that is cut into the logo.
  - All of it is for the first time, which clearing the browser's or the app's data
    brings back. After that it's for people who aren't in yet, when they haven't seen it
    for three days. It also fills the wait when the app takes long, once a day at most.
  - Otherwise the website shows only its last seconds, where the coin becomes the logo.
    A click on the logo on Home plays those again. Phones start with the logo itself,
    because Android shows that already.
  - Nobody waits for the show itself. The app gets ready behind it: on the website the
    rehearsal of what comes next ends when the film does, and a phone puts the app
    together before the name comes, not after. Home counts as ready once everything that
    decides about its amounts and faces is there, but never waits for a photo from the
    internet. Then the pieces of Home come in at the same time, not one after the other.
  - **Settings > Version** says when each part of the last start was done. That's the first
    thing to look at when somebody's start is slow.
  - Any tap, click or key skips it. **Settings > Opening film** turns it off, and
    **Watch the film** plays all of it.
  - Nothing moves for people who asked their device for less movement, nor on links to
    one place in the app, such as invites. The website's film also stays away from those
    who asked to save data.

## What lights up

One rule for the mouse and the finger, in `lib/ui/highlight.dart`: nothing gets a shape it
didn't have before. Tiles, pills and rows light up inside their own shape, a row from edge to
edge. Bare words get a line under them, icons make a small move and pictures come closer.
`test/highlight_test.dart` compares pictures of a few pages to keep it that way.

## Finding friends by number

A number never leaves your own records in a form anyone could read. What the database gets
is a code made from it (`lib/core/numbers.dart`), the same for everyone who has the number:

- `numbers/<code>/owners/<account>` says who has it, by their own word, with a name and a
  Google picture. You need the number to look, and nobody can list them.
- `numbers/<code>/waiting/<account>` says who has bills with someone of that number. The
  owner of the number learns how many wait, but not who or why.
- `users/<you>/hellos/<account>` is the question you get. Until you say yes, they see
  nothing.

People you only noted down a personal debt about are left out of all this, so they can't
even find out that someone waits. "Disconnect" in their contact details takes a yes back.
`tool/rules.test.js` tries to get around each of these rules.

If you ever want codes by SMS instead of the question: Firebase needs the Blaze plan for
that, and charged $0.07 for each one to India in December 2026, after ten free ones a day.

## How interest works

- It stands next to what someone owes and never goes into the balance by itself. A
  balance only moves when a person writes something down. When they pay, the payment
  covers the bills first, and what is on top of those is the interest.
- The last free day is still free. A month later it is exactly the rate, on what is
  still open. Never interest on interest, and never more than the bill itself.
- Each person is on their own: only their shares and what they paid count, so nobody
  else's bills change it. Money goes to the bill whose free time ends first.
- Whoever paid the bill can tap the interest on its page to move the day it starts, or
  to remove it. Making it dearer once it has started isn't possible, and in groups it is
  5% a month at most.
- A bill that is written down late is free from the day it was written down.
- With personal debts, which only you see, interest is part of the sum, and money
  covers the interest first.

The sums are in `lib/core/interest.dart` and `lib/core/loans.dart`.

## Keeping the website light

- Build it with `flutter build web --release --wasm --web-content-hash`. Chrome and
  Edge get WebAssembly, which is smaller and draws faster; other browsers get
  JavaScript, and so does one where the first doesn't load. That choice is made in
  `web/flutter_bootstrap.js`. The hashes in the file names let a browser keep every
  file until it changes, see the headers in `firebase.json`.
- Each layout downloads only its own fonts (`lib/ui/lettering.dart`), and only the
  icons named in `lib/ui/icons.dart` are in the build. Photos are shrunk by the
  browser itself (`lib/data/shrink_web.dart`).
- A browser compiles shaders the first time something is drawn, and that stops
  everything. So Home is put together and rehearsed behind the film, before its pieces
  move (`_rehearse` in `lib/ui/home_opening.dart`).
- The page in front (`web/film.js`) is a video, and whole elements moved with
  transforms and fades. The browser runs those by itself, and anything else would
  freeze while Flutter starts. If the film doesn't come, the logo stands in for it,
  and nothing keeps people out for longer than 12 seconds.
- The film is in `web/film`, wide and tall, as WebM and as MP4 for older browsers.
  `tool/film` has the 3D scene it was drawn from.

## Test it

```bash
flutter test
```

The security rules and the notification service have their own tests. They need
Node.js 22 and Java 25 or newer. Once, run `npm install` in the `tool` folder, then:

```bash
tool/test-rules.sh
```

## Release an update

With the code on GitHub, merging into `main` is all there is to it: see part 7 of
[docs/SETUP.md](docs/SETUP.md). By hand:

Raise both numbers of `version` in `pubspec.yaml`, for example `1.0.1+2`, then
follow steps 4 and 5 in [docs/SETUP.md](docs/SETUP.md). Always sign with the same
key, or phones will refuse the update. **Keep a copy of `android/splitlr.jks` and
`android/key.properties` somewhere safe.** They are left out of version control on
purpose.
