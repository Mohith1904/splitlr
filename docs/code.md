# Code

How Splitlr is built, what every file is for, and how it's tested. For how to change it, see [Changes](changes.md).

## Built with

| What | Which |
|---|---|
| App and website | Flutter 3.50.4 with Dart, one code for both |
| Pages and addresses | `go_router` |
| State | Riverpod |
| On the device | `sembast`: a file on Android, IndexedDB in a browser |
| Shared | Firebase: Google sign-in, Cloud Firestore, Hosting |
| Notifications | A small Cloudflare Worker and Firebase Cloud Messaging |
| Tests | `flutter test`, and Node.js for the database rules |

Every package has an exact version in `pubspec.yaml`. A newer one comes in on purpose and with all tests, never by itself.

## The folders

| Folder | What is in it |
|---|---|
| `lib/core` | The thinking: money, splits, interest, sentences, bills. No pages in here, and no Flutter |
| `lib/data` | Saving and loading |
| `lib/app` | State, addresses and build settings |
| `lib/services` | What the phone or the browser does: signing in, camera, contacts, notifications, lock |
| `lib/ui` | Everything you can see |
| `lib/dev` | Made-up people and bills, for tests and pictures |
| `test` | The tests of all that |
| `assets` | Pictures and fonts, with their licences beside them |
| `web` | The page around the website, the opening film, and these docs |
| `android` | The Android app around it: permissions, payment apps, contacts, signing |
| `firestore.rules` | Who can read and write what in the database |
| `push` | The service that notifies friends |
| `landing` | A page for people who don't know Splitlr yet. Plain HTML, not online yet |
| `tool` | Setting up Firebase, testing the rules, making the word list, the film and these docs |
| `docs` | The text of these pages |

## How a change travels

1. A page asks for something, such as saving a bill, by calling one method of the **ledger** (`lib/data/ledger.dart`). Nearly every change is a method there. Photos, phones for notifications, moving in and restoring write by themselves.
2. The ledger turns it into one write that lands as a whole or not at all, with a line for the history if the others in a group should know. Very long ones, such as an import, go in several.
3. The **store** saves it on the device at once, and Firestore sends it on when there is a signal.
4. The store tells whoever is listening. The **books** (`lib/data/books.dart`) work out balances and lists from the plain records.
5. **Providers** (`lib/app/state.dart`) hand the result to the pages, and these draw themselves again.

So a balance is never saved anywhere. It's always worked out from the bills, which is why it can't be wrong in one place and right in another.

## Every file

### Start and state

| File | What it's for |
|---|---|
| `lib/main.dart` | Starts everything: fonts, storage, sign-in, reminders, the opening, then the app |
| `lib/app/config.dart` | The version, and the settings of the Firebase project it was built for |
| `lib/app/router.dart` | Every address and its page |
| `lib/app/state.dart` | Who is signed in, settings, and everything the pages listen to. Also what goes on by itself: repeating bills, saying hello to friends who wait |

### The thinking: `lib/core`

| File | What it's for |
|---|---|
| `money.dart` | Currencies, writing and reading amounts, and sharing an amount out to the last paisa |
| `split.dart` | The six ways to split |
| `balances.dart` | Who owes whom, and the fewest payments |
| `interest.dart` | Free until a day, then interest |
| `loans.dart` | Personal debts: what is open, and when to remind |
| `dates.dart` | Days, how they're said, and what repeats when |
| `quick_add.dart` | Turns "dinner 1200 with Ravi" into a filled-in form |
| `bill_reader.dart` | Finds items, tax and total in the text of a photographed bill |
| `pictures.dart` | Which picture and category fit the name of a bill, and which photo fits a group |
| `words.g.dart` | The words for that. Made by `tool/words/build.py`, never edited by hand |
| `categories.dart` | The categories |
| `figures.dart` | Which wooden figure stands for whom |
| `numbers.dart` | Mobile numbers written the same way whoever typed them, and the code made from them |
| `upi.dart` | UPI IDs and what is in a UPI QR code |
| `remind.dart` | The words of reminders and invites |
| `splitwise_csv.dart` | Reads the spreadsheet that Splitwise exports |
| `ids.dart` | IDs for records, group IDs and the secret of invite links |
| `problem.dart` | Something that went wrong, in words a person can act on |

### Saving: `lib/data`

| File | What it's for |
|---|---|
| `models.dart` | Every kind of record, and how it's read from the database |
| `ledger.dart` | Every change the app can make |
| `books.dart` | Balances, lists, reminders and totals, worked out from the records |
| `doc_store.dart` | The one way to read and write, whatever is behind it |
| `local_store.dart` | The version that keeps everything on the device |
| `firestore_store.dart` | The version that syncs, and asks only for what is new |
| `open_db_io.dart`, `open_db_web.dart` | Opens the storage of a phone or of a browser |
| `transfer.dart` | From the device into an account, and to and from a backup |
| `photos.dart` | Where photos are kept |
| `shrink.dart`, `shrink_io.dart`, `shrink_web.dart` | Makes photos small, on a phone and in a browser |
| `rates.dart` | Exchange rates |

### Phone and browser: `lib/services`

Files that end in `_io` or `_mobile` are for phones, those in `_web` for browsers.

| File | What it's for |
|---|---|
| `cloud.dart` | Signing in with Google, and the connection to Firebase |
| `push.dart` | Notifications between friends |
| `reminders.dart`, `reminders_mobile.dart`, `reminders_web.dart` | Reminders on the phone |
| `contacts.dart`, `contacts_mobile.dart`, `contacts_web.dart` | People from the phone's contacts |
| `pay.dart` | The payment apps on the phone, and saving a QR code among the photos |
| `scanner.dart`, `scanner_mobile.dart`, `scanner_web.dart` | Reads the text off a photographed bill |
| `pictures.dart` | A photo from the camera or the gallery |
| `files.dart` | Saving and opening files, such as a backup |
| `pin.dart` | The PIN, and the wait after wrong ones |
| `biometrics.dart` | The fingerprint |
| `letter_picture.dart` | Finds out whether a Google picture is only a letter |
| `front.dart` | What the page in front of the app can be told |
| `film_clip.dart` | The film on a phone |
| `start_times.dart` | When each part of the start was done, for Settings, Version |
| `page.dart`, `page_io.dart`, `page_web.dart` | What only a browser page can do or lacks |

### Building blocks: `lib/ui`

What the pages are made of. Look here before making something new.

| File | What it's for |
|---|---|
| `theme.dart` | Colours, letters, corners, and how every standard part looks |
| `kit.dart` | The shared parts: pages, tiles, rows, sheets, messages, forms, buttons that wait |
| `parts.dart` | Round buttons with a word, tabs with a line, the coin that flies between two people |
| `cut.dart` | The logo's cut on what is there to press |
| `motion.dart` | How things come and go |
| `touches.dart` | Small movements: turning digits, shaking, the tick, paper rain |
| `highlight.dart` | What answers the mouse and the finger |
| `focus_ring.dart` | The line around what the keyboard is on |
| `art.dart` | The logo, the name, figures and bill pictures |
| `icons.dart` | The icons in use |
| `lettering.dart` | Loads the fonts, for each layout only its own |
| `wall_hero.dart` | The green or rust wall with a figure and an amount |
| `seat.dart` | The friends on their round seat |
| `figures.dart` | Picking a wooden figure |
| `bill_pictures.dart` | Picking a picture for a bill |
| `covers.dart` | A group's photo, and picking one |
| `charts.dart` | Charts |
| `balance_line.dart` | The line of a personal debt over time |
| `entry_row.dart` | A bill or payment in a list |
| `face_row.dart` | Everybody you know in a row of faces |
| `photo_view.dart` | The photo of a bill |
| `qr.dart` | QR codes |
| `prefill.dart` | What a form starts with |

### Pages: `lib/ui`

| File | What it's for |
|---|---|
| `shell.dart` | The bar at the bottom of a phone and at the top of the website |
| `home.dart` | Home, on a phone and on the website |
| `balances_tile.dart` | The switch, and who owes what |
| `trip_row.dart` | The groups as photos on the website's Home |
| `first_look.dart` | What someone new sees |
| `own_pictures.dart` | Keeps Home's pictures ready for the next start |
| `opening.dart`, `home_opening.dart` | How Home comes in on the website |
| `phone_start.dart` | The page in front of the phone app |
| `friends.dart` | All friends, and one friend |
| `groups.dart` | All groups, and a new one |
| `group_page.dart`, `group_bits.dart`, `group_charts.dart` | One group |
| `group_settings.dart` | A group's settings, usual split and deleted bills |
| `invite.dart` | Adding people, invite links, joining |
| `pool_page.dart` | Trip pool |
| `quick_add_sheet.dart` | Typing a bill like a message |
| `expense_editor.dart`, `split_editor.dart` | The form for a bill, and how it's split |
| `expense_page.dart` | One bill, with comments and history |
| `people_picker.dart`, `contact_list.dart` | Choosing people |
| `interest_sheet.dart` | Setting interest |
| `settle.dart` | Settling up and writing down a payment |
| `pay_sheet.dart` | Paying in a payment app |
| `mark_paid.dart` | Marking somebody as paid, and noticing when everything is settled |
| `private.dart`, `private_actions.dart` | Personal debts |
| `loan_editor.dart` | The form for a personal debt |
| `make_public.dart` | Showing personal debts to a friend |
| `tell.dart` | The message for a friend who isn't here yet |
| `activity.dart` | What happened |
| `spending.dart` | Your spending and budgets |
| `search.dart` | Search |
| `settings.dart` | Settings |
| `import_page.dart` | Bring from Splitwise |
| `lock.dart` | The PIN in front of the app or of personal debts |
| `welcome.dart` | Signing in |
| `number_page.dart` | Mobile number and UPI ID, and "Is this your Rohan?" |

### Made-up people: `lib/dev`

| File | What it's for |
|---|---|
| `demo.dart` | A trip, a flat and personal debts of people who don't exist |
| `examples.dart` | Made-up contacts and payment apps, for a phone shown inside a page |

## The website's start

1. `web/index.html` shows the logo at once, before anything else is loaded.
2. `web/film.js` plays [the film or only the logo](design.md#the-opening). It's a video and whole pieces that the browser moves by itself, so it stays smooth while the app starts.
3. `web/flutter_bootstrap.js` picks the build: WebAssembly for Chrome and Edge, which is smaller and draws faster, JavaScript for all others and wherever the first doesn't load.
4. The app starts behind the film. Home is put together and rehearsed there, because a browser stops for a moment the first time something is drawn.
5. The page in front is cut open, and the pieces of Home come in.

The film is in `web/film`, wide and tall, as WebM and as MP4 for older browsers. `tool/film` has the 3D scene it was drawn from. If it doesn't come, the logo stands in for it.

**Settings, Version** says when each part of the last start was done. That's the first thing to look at when a start is slow.

### Keeping it light

- Built with `--wasm --web-content-hash`. The hash in a file's name lets a browser keep it until it changes, see the headers in `firebase.json`.
- Each layout only loads its own fonts, and only the icons named in `lib/ui/icons.dart` are in the build.
- Pictures are WebP, and no larger than they're shown. Photos are shrunk by the browser itself before they're saved.

## Tests

All of them run for every change on GitHub, and with one command on a computer:

```bash
flutter test
```

Each starts at the same made-up moment, so it sees the same on any day.

| File in `test` | What it watches over |
|---|---|
| `money_test.dart` | Amounts, splits, balances, fewest payments, personal debts, what repeats |
| `interest_test.dart`, `interest_check.dart` | The sums of interest, checked by a second calculation |
| `interest_ui_test.dart`, `interest_paid_test.dart` | Setting interest, and paying with it |
| `readers_test.dart` | Typed sentences, photographed bills, the Splitwise file |
| `pictures_test.dart` | Pictures and categories, also against more than 900 titles written by people who never saw the word list |
| `numbers_test.dart`, `friends_by_number_test.dart` | Mobile numbers, and friends finding each other |
| `store_test.dart` | Saving, history, moving into an account, backups, photos |
| `screens_test.dart` | Almost every page in seven sizes, with large letters and the keyboard open: nothing is cut off, covered or in the way |
| `home_test.dart`, `opening_test.dart`, `phone_start_test.dart` | Home, its opening, and what comes before |
| `first_look_test.dart` | What someone new sees |
| `groups_test.dart`, `found_test.dart` | Groups and bills, and mistakes that were found once |
| `private_test.dart`, `debt_test.dart`, `public_test.dart` | Personal debts, their page, and making them public |
| `pay_test.dart`, `settled_test.dart` | Paying, and what is said when nothing is open |
| `signin_test.dart`, `contacts_test.dart`, `photos_test.dart`, `letter_test.dart` | Signing in, contacts, photos, Google's letters |
| `amounts_test.dart` | Typing amounts key by key |
| `keys_test.dart`, `spoken_test.dart` | Using it without a mouse, and without seeing it |
| `motion_test.dart`, `touches_test.dart`, `highlight_test.dart` | How things move and light up |
| `cut_test.dart`, `logo_test.dart` | The cut and the logo |
| `demo_test.dart`, `version_test.dart` | The made-up people, and that the version is the same everywhere |
| `docs_test.dart` | That these pages match the code |

`app.dart` starts the whole app for a test, and `flutter_test_config.dart` sets the clock.

The database rules and the notification service are tested against Google's own Firestore emulator. That needs Node.js 22 and Java 25 or newer, and `npm install` in the `tool` folder once:

```bash
tool/test-rules.sh
```
