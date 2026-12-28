# Splitlr

Splits bills with friends and keeps a private record of who owes you. One Flutter app for Android and the web, on a free Firebase project. The repository is public.

## Read this first

The docs in `docs/` are part of the code, and are the pages at `/docs` on the website. Before changing anything, read `docs/README.md` (what stays the same) and the page about what you touch:

| About | File |
| --- | --- |
| What the app can do | `docs/features.md` |
| Pages, addresses, layout on phone and website | `docs/pages.md` |
| Colours, letters, shapes, movement, words | `docs/design.md` |
| Splits, balances, interest | `docs/money.md` |
| Records, who can see what | `docs/data.md` |
| Every file and test | `docs/code.md` |
| How to change something | `docs/changes.md` |
| What was done so far | `docs/steps.md` |

## How work goes here

One step at a time, and the owner is told about each:

1. Say what the step is before starting. A change of the look is shown as a picture and waits for a yes.
2. A branch of its own from the newest `main`: `feat/`, `fix/` or `docs/`.
3. Code, tests and docs change together, with the step at the top of `docs/steps.md`.
4. A pull request with a description, in the form of `.github/pull_request_template.md`. The owner merges it, and `main` goes live by itself.
5. Say when it's live: `/version.json` on the website.

Never push to `main`. Never mix two steps.

## Checks

```bash
dart format -l 120 lib test tool/docs
dart analyze --fatal-infos lib test tool/docs
flutter test
tool/test-rules.sh          # only if firestore.rules or push changed
dart run tool/docs/build.dart   # after every change in docs/
flutter test tool/docs/pictures_test.dart   # after a change that can be seen
```

When the app changes, raise the version in `pubspec.yaml` (both numbers) and in `lib/app/config.dart`.

## Easy to get wrong

- Import `package:material_ui/material_ui.dart`, not `flutter/material.dart`, and icons from `lib/ui/icons.dart`.
- Colours and letters only through `context.c` and `Type`. Look in `kit.dart` and `parts.dart` before making a new part.
- One black button on a page, with the logo's cut. A button beside another one gets `style: beside`.
- Say little on the page, and whole sentences to a screen reader (`Semantics`, `Said`).
- Amounts are whole paise (`int`). Never work out money with decimals.
- Changes to records go through `lib/data/ledger.dart`. Old records lack new fields, and a new field of a bill has to be in `describeChanges` or an edit of only that isn't saved.
- A personal debt never reaches anybody else, not even as a hint, a notification or a number that waits.
- No service that costs money without the owner's decision.
- No keys, tokens, `splitlr.config.json`, or real people's names and numbers in the repository.
- No two file names may differ only in capital letters: a Mac keeps just one of them.
