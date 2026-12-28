# Splitlr docs

Splitlr splits bills with friends, and keeps a private record of who owes you. It's one app for Android and the web, free, with no ads and no limits. These pages say what it does, how it looks and how it's built.

![Home on a phone: friends on a round seat, what you get, and who owes what](../web/docs/pictures/phone-home.webp "Home on a phone")
![Home on the website: the groups as photos, the same friends, and who owes what](../web/docs/pictures/web-home.webp "Home on the website")

## What is where

| Page | What it answers |
|---|---|
| [Features](features.md) | Everything the app can do, and where to find it |
| [Pages](pages.md) | Every page and its address, on a phone and on the website |
| [Design](design.md) | Colours, letters, shapes, movement and words, with the rules behind them |
| [Money](money.md) | How splits, debts and interest are worked out |
| [Data](data.md) | What is saved, where it is, and who can see it |
| [Code](code.md) | How it's built, file by file, and how it's tested |
| [Changes](changes.md) | How to change Splitlr, and how a change gets to people |
| [Setup](SETUP.md) | Running it with a Firebase project of your own |
| [Steps](steps.md) | Every change so far, with what, why and how it was checked |

## What stays the same

Everything else follows from these. Whoever changes Splitlr, a person or an assistant, keeps to them. A different rule is a decision for the owner of the app, not something that happens along the way.

1. **Home may show off. Every other page is light and quick.**
2. **A colour or a picture says it first, then few words.** A screen reader still hears whole sentences.
3. **Black is for the thing to press**, and for messages and what is switched on. In the dark it's cream. Most of a page is quiet grey and white, and warm brown is the second colour.
4. **Everything is round.** Only the thing to press has [the cut that goes through the logo](design.md#the-cut).
5. **Large letters are for amounts.** An empty stretch of the page is fine.
6. **Green comes to you, rust is yours to pay, brown is for your eyes only.**
7. **Things move for about a quarter of a second**, and say where they come from and where they go.
8. **Paper rains for one thing only:** a whole group is settled, or you're settled with everyone.
9. **People are wooden figures, or their own photo.** Never drawn people or animals.
10. **Nobody learns about a personal debt** until you make it public. Not even that there is one.
11. **Money is counted in whole paise**, so the parts always add up to the bill.
12. **A phone and the website can do the same**, as far as a browser lets them.
13. **It runs for free.** Nothing that costs money comes in without a decision first.
14. **These pages are true.** They change together with the code, and tests compare the two.

## Words used here

| Word | What it means |
|---|---|
| **Bill** | Something that was paid for and is shared |
| **Payment** | Money one person gave another to settle, written down in the app. Splitlr itself never moves money |
| **Group** | People who share bills, such as a trip or a flat |
| **No group** | The bills between just you and one friend. Inside it's a group of two, but the app shows it under the friend's name |
| **Personal debt** | Something you noted down for yourself. The other person doesn't know |
| **Your spending** | Your share of every bill, and what you bought alone |
| **Account** | Someone who signed in with Google. A friend can also be just a name |
