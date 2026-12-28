# Splitlr

Split bills with friends, and keep a private record of who owes you. One Flutter app for Android and the web, with no ads and no limits.

![Home on the website](web/docs/pictures/web-home.webp)

It works on its own, without an account or a server. To share groups with friends, connect it to a free Firebase project: [Setup](docs/SETUP.md).

## Docs

Everything is explained in [docs](docs/README.md). The website shows the same at `/docs`.

| Page | What it answers |
|---|---|
| [Features](docs/features.md) | Everything the app can do, and where to find it |
| [Pages](docs/pages.md) | Every page and its address, on a phone and on the website |
| [Design](docs/design.md) | Colours, letters, shapes, movement and words, with the rules behind them |
| [Money](docs/money.md) | How splits, debts and interest are worked out |
| [Data](docs/data.md) | What is saved, where it is, and who can see it |
| [Code](docs/code.md) | How it's built, file by file, and how it's tested |
| [Changes](docs/changes.md) | How to change Splitlr, and how a change gets to people |
| [Setup](docs/SETUP.md) | Running it with a Firebase project of your own |
| [Steps](docs/steps.md) | Every change so far, with what, why and how it was checked |

## Try it

```bash
flutter run
```

Use `flutter run -d chrome` for the web. This keeps everything on the device. With a Firebase project: `flutter run --dart-define-from-file=splitlr.config.json`.

## Test it

```bash
flutter test
```

## Pictures and fonts

The wooden friends, their seat and the opening film were made for Splitlr. Bill pictures are Microsoft's Fluent Emoji, group photos are from Unsplash, the fonts are Eczar, Hanken Grotesk, Archivo and Noto Sans, and the icons are Lucide's. Their licences are beside them in `assets`.

**Keep a copy of `android/splitlr.jks` and `android/key.properties` somewhere safe.** They're left out of version control on purpose, and phones refuse an update that is signed with another key.
