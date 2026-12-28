# Data

What Splitlr saves, where it is, and who can see it.

## Where it is

| You use it | Your data is |
|---|---|
| Without an account | Only on this device: in a file on a phone, in the browser's storage on the website. If Google's phone backup is on, Android puts a copy of that file into it |
| Signed in | In the database of the app's Firebase project (Cloud Firestore, in Mumbai), with a copy on each of your devices, so it works without a signal |

Signing in for the first time moves everything from the device into the account. Doing it twice does no harm, because every record keeps its ID. Signing out takes the account's records and the PIN off the device, and the app warns if something hasn't been sent yet.

The app reads and writes through one small set of functions (`lib/data/doc_store.dart`) with two versions behind it, one for the device and one for Firestore. A different database later means writing one new class.

## Who can see what

| | You | Friends in the same group | Anybody else |
|---|---|---|---|
| Personal debts, your contacts, your own spending and their photos | Yes | No | No |
| A group's bills, payments, comments and photos | Yes | Yes | No |
| Your name and picture | Yes | Yes | Whoever has an invite link to one of your groups or knows your number, and the people of a group you ask to join |
| Your UPI ID | Yes | Yes, so they can pay you | Whoever has an invite link to one of your groups |
| Your mobile number | Yes | No | No |

When you add a contact to a group, their name and the UPI ID you saved for them go into it. Their number stays with you.

This isn't only what the app shows: `firestore.rules` checks every read and write in the database itself. Some of what it makes sure of:

- Nobody but you can read anything under your account. Not even that a personal debt exists.
- Only you can change the UPI ID saved for your account. For a name without an account, everybody in the group can enter one, so look at it before you pay somebody who hasn't joined.
- Everybody in a group can change its bills, payments, people and settings. History and comments can only be added to, and carry the account that wrote them. The exception is a group in which nobody else has an account yet, so that moving in and restoring work.
- Nobody can erase a group or a bill. They're marked as deleted, so they can come back.
- An invite link only works with its secret, and only for somebody who has signed in. Before joining they can read the group's own record: its name and settings, and everybody's name, picture and UPI ID. Not the bills, payments, comments or photos. Nobody has to allow it when they join, and then they see everything. So the link is a key: it's only for people who belong to the group, and *New link* ends the old one.
- Whoever knows a group's ID sees its name and can ask to join. Nothing else opens until somebody inside says yes.

`tool/rules.test.js` tries to get around these rules one by one. Whoever runs the Firebase project can look into its database, as with any service of this kind.

## What is in the database

```text
users/{account}                       your profile and settings that go with you
users/{account}/people/{id}           your contacts
users/{account}/loans/{id}            personal debts
users/{account}/spends/{id}           what you bought alone
users/{account}/photos/{id}           photos for those
users/{account}/devices/{id}          phones that get notifications
users/{account}/hellos/{account}      somebody with a friend's number says hello

groups/{gid}                          name, people, settings of a group
groups/{gid}/entries/{id}             bills and payments
groups/{gid}/recurring/{id}           repeating bills
groups/{gid}/activity/{id}            what happened
groups/{gid}/comments/{id}            comments on bills
groups/{gid}/photos/{id}              photos of bills, and the group's own photo
groups/{gid}/secrets/invite           the secret in the invite link
groups/{gid}/joins/{account}          who has shown the right secret
groups/{gid}/requests/{account}       who asks to be let in
codes/{code}                          which group has this ID, and its name

numbers/{code}/owners/{account}       who says this number is theirs
numbers/{code}/waiting/{account}      who shares bills with somebody of this number
```

- Every record has an `updatedAt` with the server's time. Phones use it to ask only for what is new.
- Days are saved as text like `2026-12-24`, so a bill stays on its day in every time zone.
- Amounts are whole numbers in the smallest unit.

### The main records

| Record | What is in it |
|---|---|
| A group | `name`, `kind`, `currency`, `members`, `uids` (the accounts in it), `upi` (where to pay each account), `simplify` (fewest payments), `defaultSplit`, `interest`, `poolOn`, `poolHolder`, `code`, `cover`, `createdBy`, `deleted` |
| A member | `name`, `uid` once an account has taken the name, `photoUrl`, `upiId` (only counts while nobody has taken the name), `contact` (which of somebody's contacts this is), `left` |
| A bill or a payment | `kind` (expense, payment, poolIn, poolOut), `title`, `amount`, `currency`, `rate`, `date`, `paid` and `owed` (an amount for each member), `split` (to open it again as it was), `category`, `pic`, `interest` (`freeUntil`, `rate`, `per`, `later`), `note`, `photoId`, `method`, `paidInterest`, `letGo`, `recurringId`, `createdBy`, `deleted` |
| A personal debt | `personId`, `kind` (lent, borrowed, gotBack, paidBack, forgiven, moved), `amount`, `currency`, `date`, `due`, `interest`, `side` (whose debt a write-off was taken off), `note`, `photoId`, `deleted`, `shownIn` once it was made public. Old ones have `yearlyRate` |
| A contact | `name`, `phone`, `upiId`, `uid` once their account is known, `waits` (the code they're waited for at), `open` (whether new entries are shown to them), `deleted` |
| Something you bought alone | `title`, `amount`, `currency`, `date`, `category`, `pic`, `note`, `photoId`, `deleted` |
| Your profile | `name`, `upiId`, `phone`, `phoneKey` (the code friends find you by), `phoneLater` (*Not now*), `greeted`, `currency`, `budgets`, `figures` (which wooden figure is whose), `pictures` (what you picked by hand), `seenActivity` |

Bills point at a member of the group and not at an account. That's what lets a friend start as a plain name and take it over later without touching a single bill.

These names are a promise: old records and old phones use them. A field can be added. Renaming one or changing what it means breaks people's data. A group can have 200 people at most.

## Finding friends by number

In the database, a number can only be read in your own records. What the shared part gets is a code made from it (SHA-256, `lib/core/numbers.dart`), the same for everybody who has the number.

- `owners` says who has it, by their own word, with a name and a Google picture. You need to know the number to look, and nobody can list them all.
- `waiting` says who shares bills with somebody of that number. The owner of the number gets the account IDs of those who wait, without a name or a reason, and the app only says how many there are. Somebody who already shares a group with one of them could recognise the ID.
- `hellos` is the question you get: "Is this your Rohan?" Until you say yes, that's all they learn.
- **People you only noted down a personal debt about are left out of all this**, so they can't even find out that somebody waits.

The question stands in for a code by SMS, which costs money. Anyone can type a number, but only you know whether it's them. A code made from a number hides it from a glance, not from somebody who can read the database and tries out every number there is.

## Photos

Firebase's file storage needs a billing account, so photos are records of their own in the database. They're shrunk to 400 KB at most, covers to half of that. The photo of a bill is only loaded when somebody opens it, a cover whenever it's shown. Moving to real storage later changes `lib/data/photos.dart`, and `lib/data/transfer.dart` for backups.

## What leaves the device

| Where to | What | When |
|---|---|---|
| Google (Firebase) | Signing in, and everything you save | Only with an account. But Firebase starts together with the app, and the website itself comes from there |
| Google | Asks for the profile pictures of friends, and for a font if a name is in letters the app doesn't have, such as Hindi | When they're shown. The font only on the website |
| Google's phone backup, if it's on | What is saved without an account, and the app's settings | When Android makes it |
| frankfurter.dev | Two currency codes and a date | When a rate is needed |
| The notification service, if there is one | The ID of a change, or of a group you ask to join, with your sign-in | After that. It reads the change with your own sign-in, so nobody can announce what they may not see. To find your friends' phones it has a key of its own, which could read the whole database. The message travels through Google |
| WhatsApp or another app | The message, and your friend's number if you saved one | When you press *Open WhatsApp*, before you send it |
| Google (ML Kit, only on Android) | [What kind of phone it is and how well it worked](https://developers.google.com/ml-kit/android-data-disclosure), never the photo or its words | When a paper bill is read |

Quick add, choosing pictures and reading bills all happen on the device. Splitlr itself has no analytics and no ads.

## Only on this device

The PIN (as a salted hash), what it locks, whether personal debts are hidden, how the app looks, whether the film plays and was seen, reminders, exchange rates, and the payment app used last. So a lock on the phone doesn't lock the website. None of that goes to the account or into a Splitlr backup, but Android's own backup takes it along.

The lock keeps people out of the app. It doesn't encrypt what is saved.

## Backups

One file with everything you can see: your own records and your groups. Restoring brings back what is missing and never overwrites anything newer. A group you're still in stays as it is, and one you've lost comes back as a copy with only you in it. The file isn't encrypted, so it belongs somewhere safe.

## Staying in the free plan

Firebase's free plan allows [50,000 reads and 20,000 writes a day](https://firebase.google.com/docs/firestore/quotas). A plain listener would read a whole group again each time the app opens. This one shows what is on the device and asks only for records that changed since, so opening a group with 500 bills costs a read or two (`lib/data/firestore_store.dart`).
