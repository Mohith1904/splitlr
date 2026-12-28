# Steps

Every change to Splitlr, the newest first: what it is, why, and how it was checked. Each step has a branch and a pull request of its own, and its part here is written in that same pull request. [How a step goes](changes.md#one-step-at-a-time)

## Step 5: two mistakes with amounts

28 December 2026, version 1.6.4, branch `fix/bill-form-amounts`

- **What:** When a bill is opened again to change it, somebody who had less still has their minus: −200 was shown as 200. And saving a bill without a change leaves everything as it is. Before, one paisa could go to somebody else, and the history said *Split changed*.
- **Why:** Found while these docs were compared with the code. No sum was off by more than that paisa, unless somebody typed over the wrong 200.
- **Checked:** Tests that fail without the repair. Amounts are written into a box and read back, above and below zero, in three currencies.
- **In the docs:** [Whole paise](money.md#whole-paise)

## Step 3: these docs

28 December 2026, branch `docs/pages`

- **What:** The docs at `/docs` on the website: features, pages, design, money, data, code, changes, setup and steps. Also a page for assistants, `CLAUDE.md`, and a form for the description of every pull request.
- **Why:** So that everybody who changes Splitlr later keeps to the same design and the same rules.
- **Checked:** Two readers who hadn't written them went through every sentence and compared it with the code. `test/docs_test.dart` does the same for everything a test can compare. The pages were looked at on a phone and a laptop, in light and dark.
- **For people who use Splitlr:** Nothing changes in the app.

## Step 2: the logo's cut

28 December 2026, version 1.6.3, branch `feat/the-cut`

- **What:** The cut that goes through the logo is now also in the main button of a page, in a message with something to press, and beside the name on a phone's Home. Everything else stays as round as it was.
- **Why:** Everything had the same shape, so nothing stood out. Out of three samples, today's round shapes with only the cut added were chosen.
- **Checked:** Almost every page in seven sizes, so that no word gets near the cut. It leans exactly like the one in the logo. A screen reader hears a message and its button as two things.
- **In the docs:** [The cut](design.md#the-cut)

## Step 1: groups first on a phone

27 December 2026, version 1.6.2, branch `feat/groups-first`

- **What:** On a phone, someone new sees **Start with a group** first and **Add your first bill** below it. The website stays as it was.
- **Also:** Six pictures got new names, because a Mac couldn't tell them from others. The notification service, which isn't online yet, checks who is saying hello before it tells anybody.
- **Why:** Most people come to Splitlr because of a group.
- **Checked:** A new test for the order, and one that a made-up sign-in gets no answer.
- **In the docs:** [For someone new](pages.md#for-someone-new)

## Before the steps

Until 1.6.1 the app was built in one go, without a pull request for each change.

| Version | Day | What came |
|---|---|---|
| 1.6.1 | 26 December 2026 | Even space around the name on a phone's Home. From here on GitHub tests every change and puts it online by itself |
| 1.6.0 | 25 December 2026 | Mobile number and UPI ID after signing in, friends find each other by number, messages for friends to send yourself |
| 1.5.0 | 25 December 2026 | Starts without waiting, pictures for someone new, *All settled* in small words |
| 1.4.0 | 25 December 2026 | The film plays only now and then, otherwise just the logo |
| 1.3.2 | 24 December 2026 | Connected to Firebase, the website goes online |
| 1.3.1 | 24 December 2026 | Nothing gets a shape behind it any more when it's pointed at. Interest is easier to change |
| 1.3.0 | 24 December 2026 | Contacts inside the app, and paying in a payment app |
| 1.2.0 | 24 December 2026 | Less text and lighter letters everywhere, the coin on personal debts, interest after a free time, 384 pictures |
| 1.1.0 | 23 December 2026 | The look of today with the wooden friends, and *Make it public* |
| 1.0.0 | 22 December 2026 | The first app: groups, six ways to split, personal debts, reading bills, offline, invites |
