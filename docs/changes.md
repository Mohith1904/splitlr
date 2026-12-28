# Changes

How to change Splitlr so that it stays Splitlr, for people and for assistants, and how a change gets to everybody.

## One step at a time

Every change is a step with a branch and a pull request of its own, so anybody can see later what was done, why, and how it was checked.

1. **Say what the step is** before starting: what will be different, in a sentence or two. A change of the look comes with a picture of how it will be, and waits for a yes.
2. **Start a branch** from the newest `main`: `feat/` for something new, `fix/` for a repair, `docs/` for text.
3. **Change the code, its tests and these docs together**, and write the step at the top of [Steps](steps.md).
4. **Open a pull request** with a description: what changes and why, how it looks, how it was checked, and which docs changed. The form for it is in `.github/pull_request_template.md`.
5. **The owner of the app merges it** once all checks are green.
6. **Say that it's live**, after looking at `/version.json`, and try it on the website.

One step is one thing. Two things are two steps, even when both are small. Steps that build on each other are merged in their order.

## Before you start

1. Read [what stays the same](README.md#what-stays-the-same), and the page about what you want to change.
2. Look for a part that is there already. [The building blocks](code.md#building-blocks-libui) cover almost everything a page needs.
3. If the change can be seen, compare it with [the pictures](pages.md) in light and dark, on a phone and on the website. A new look is shown to the owner of the app before it goes out.

## Trying it out

```bash
flutter run
```

`flutter run -d chrome` for the website. Everything stays on the device then, and that's enough for most changes. Two more ways:

```bash
flutter run --dart-define=PREVIEW=true
```

offers an example with made-up people, and

```bash
flutter run --dart-define-from-file=splitlr.config.json
```

connects it to a Firebase project.

## Checks

A change is done when all of these are happy. GitHub runs them as well, and what fails there isn't published.

```bash
dart format -l 120 lib test tool/docs
```

```bash
dart analyze --fatal-infos lib test tool/docs
```

```bash
flutter test
```

If `firestore.rules` or the `push` folder changed:

```bash
tool/test-rules.sh
```

**A mistake that was found gets a test that fails without the fix.** So does every new rule about money or about who can see what.

## Recipes

- **A new page.** Its address goes into `lib/app/router.dart` and into the list in `test/screens_test.dart`, which then opens it in seven sizes. It's made of the parts in `kit.dart` and has one black button at most.
- **A new field in a record.** `lib/data/models.dart` reads it (`from`) and, for bills, debts, spending and members, writes it (`toMap`). `lib/data/ledger.dart` writes the rest. A field of a bill also has to be in `describeChanges` there, or an edit that changes only that isn't saved. Old records don't have it, so it always needs a meaning when it's missing. If it says who may see something, `firestore.rules` and `tool/rules.test.js` come first.
- **A new change people can make.** One method in `lib/data/ledger.dart` that saves everything in one step. If the others in a group should know, it gets a line in the history, and that line needs words in `lib/ui/activity.dart` and in `describe` in `push/worker.js`.
- **A new list in the database.** It goes into the lists at the top of `lib/data/transfer.dart`, or backups and signing in leave it out.
- **Another word for a picture.** `tool/words/README.md` says how. Never edit `words.g.dart`.
- **Another icon.** Its number goes into `lib/ui/icons.dart`, which says where to find it. One that isn't there is missing in the finished app.
- **A new version of a package.** On purpose, one at a time, with its exact number, and all tests after it.
- **Looking at every page.** `SHOTS=/some/folder LOOK=dark flutter test test/screens_test.dart` saves a picture of each one.

## Easy to get wrong

- The parts come from `package:material_ui/material_ui.dart`, not from `package:flutter/material.dart`.
- A save sends only what changed, and says so with the server's time (`updatedAt`). Otherwise a phone that was offline takes back what others did meanwhile, or nobody notices the change.
- The database rules may look things up only a few times for each batch, so long imports go in parts of 40.
- Hanken Grotesk has no ₹. The sign comes from the font `Signs`.
- No two file names may differ only in capital letters: a Mac keeps just one of them.

## Keeping these pages true

The docs are part of the code. What changes there changes here, in the same step:

| What you change | What to update |
|---|---|
| Something people can do | [Features](features.md) |
| A page or an address | [Pages](pages.md), and the pictures |
| A colour, a size, a movement, how words are used | [Design](design.md) |
| How something is worked out | [Money](money.md) |
| A record, a rule, or what leaves the device | [Data](data.md) |
| A file | [Code](code.md) |
| Anything | [Steps](steps.md) |

`test/docs_test.dart` compares the two: colours, sizes of letters, the main times and shapes, every address, every Dart file, every place in the database, and the links between these pages. It fails when something is missing here. It can't tell whether a sentence is true, so read what you changed once more.

The text is in `docs/*.md`, and GitHub shows it as it is. The website has its own pages made from it, so after every change:

```bash
dart run tool/docs/build.dart
```

### Pictures in these docs

After a change that can be seen, this takes all of them again, except for the one of the film. They show made-up people from `lib/dev/demo.dart`.

```bash
flutter test tool/docs/pictures_test.dart
```

## How a change gets out

When the app changes, the step raises its version: both numbers in `pubspec.yaml`, and the one in `lib/app/config.dart`. A test fails if the two files differ.

Once a pull request is merged into `main`, everything goes by itself: all checks once more, then the database rules and the website, and the signed Android app on the repository's **Releases** page. It takes about 15 minutes.

Two things still go out by hand: the notification service, and the indexes of the database if `firestore.indexes.json` changes. [Setup](SETUP.md) has the commands.

- `main` is what people use. Nothing is pushed there directly, and nothing is merged that isn't green.
- The number in brackets, such as 1.6.1 (101), is counted up by GitHub, so a phone always takes the newer app.
- `/version.json` on the website says which version is live.
- To take something back, revert the commit and merge that. The version still goes up.
- Setting this up once is described in [Setup](SETUP.md#7-let-github-publish-every-update-optional).

## Never in the code

The repository and these pages can be read by anybody.

- No keys, passwords or tokens: not `android/splitlr.jks`, not `android/key.properties`, not the key of the notification service. Whoever has the signing key can make an app that phones take for an update.
- No `splitlr.config.json`. It isn't secret, but it belongs to one Firebase project.
- No names, numbers or addresses of real people, in examples and tests either. The made-up ones are Asha, Ravi, Priya, Meena, Arjun, Dev, Kabir and Rohan.
- Never log what people saved.

## Decided, but not built yet

- **A confirmed mobile number.** After signing in with Google, the number will be confirmed once with a code by SMS, and then belongs to that account. Until then ["Is this your Rohan?"](data.md#finding-friends-by-number) stands in for it.
- **A page for people who don't know Splitlr yet**, in front of signing in on the website. It's in the `landing` folder.
