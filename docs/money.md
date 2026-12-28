# Money

How Splitlr works out who owes what. These rules are what people trust it with, so a change here needs a test that fails without it. The code is in `lib/core`, and none of it knows anything about pages. `lib/data/books.dart` puts it together for a group or a friend.

## Whole paise

- Every amount that is saved or shown is a whole number of the smallest unit: paise, cents, fils, or yen. Splits, rates and interest can give parts of a paisa on the way, and those are rounded before anything is saved.
- **The parts always add up to the bill.** ₹100 between three is ₹33.34, ₹33.33 and ₹33.33. Who gets the odd paisa depends on what the bill is called, so it isn't always the same person. They keep it for as long as nobody changes the amount or the split.
- Amounts can be typed as a sum, such as `120+80` or `1200/3`.

## Splits

| Way | What is saved | How it's worked out |
|---|---|---|
| Equally | Who takes part | The same for each, and the odd paise shared out |
| Exact amounts | An amount for each | Has to add up to the bill before it can be saved |
| Percentages | A percentage for each | Has to add up to 100 |
| Shares | A number for each | In proportion, 2 is twice as much as 1 |
| Adjustments | What someone had more or less | That first, then the rest equally. Nobody can end up below zero |
| By item | Items with their price, quantity and who had them | Each item goes to whoever had it. Tax, charges and tip less the discount are shared in proportion to what everybody had |

With *By item*, an item nobody had is pointed out, and items that don't add up to the bill are too.

The amount of each person is saved as well. So a change in how a split is worked out never touches old bills.

## Balances

- What somebody paid less what they had is their balance in a group. All balances of a group together are always zero.
- **Payments** are saved like bills: one person paid, the other one "had" it. There is no second way to count.
- **Fewest payments** looks for the smallest number of payments that settles everybody. Up to 14 people with an open balance it finds the true minimum, beyond that it pairs the largest amounts and is at most a few off. When it's turned off, people pay whoever really paid for them.
- **Trip pool.** The pot counts like a member of the group. What is left in it is owed by whoever holds it.
- A group is **settled** when nobody owes anybody, and no interest is open that you have to pay or get.

## Currencies

- A group has one currency. A bill in another one is converted at that day's rate from frankfurter.dev, or at a rate somebody typed. Without a connection it takes the last rate this device has seen. The rate is saved with the bill, so it doesn't change by itself afterwards.
- What you owe a friend in several currencies is shown in each on their page. Lists and totals add it up in your own, at the newest rate.
- A currency without a known rate is left out of a total, and Home says so.

## Interest

Off unless somebody sets it. A bill is free until a day, and costs something after that.

- **It stands next to what someone owes and never goes into the balance by itself.** A balance only moves when a person writes something down. A payment covers the bills first, and what is on top of those is the interest.
- **The last free day is still free.** A month later it is exactly the rate, on what is still open, however long that month was.
- **Never interest on interest.** In a group it's also never more than what that person had to pay for the bill. It's counted in whole rupees, and in cents where a unit is worth more, such as dollars.
- **Each person is on their own.** Only their shares and what they paid count. Money goes to the bill whose free time ends first.
- **Nobody pays for a day before they could know.** The free time of a bill that is written down late counts from the day it was written down. Whoever is added to an old bill gets a week at least.
- **What the trip pool paid for is free**, because nobody is out of pocket for it.
- **Interest nobody asks for goes away.** A month after somebody has paid all their bills in a group, what is left of it is let go.
- **In groups it is 5% a month at most**, or 60% a year. The database refuses more. In personal debts it's 10% a month or 100% a year, because only you see those.
- Whoever paid the bill can give more time or remove it on the bill's page, and everybody in the group can in *Edit*. Once it has started, the rate can only go down, unless the bill gets new free time.
- When one of the two writes down a payment, they say whether the interest was in it. If not, it stays open, or whoever gets the money lets it go.

For **personal debts** interest is part of the sum, and money covers it first, as with somebody who pays the interest every month and the loan at the end. There it isn't limited by what was lent.

## Personal debts

- Money that comes back covers what costs interest first, then the oldest debt.
- Paying back too much counts for the next time.
- What is written off doesn't count as paid back, so it doesn't change how long a friend usually takes.
- Once the two of you are even, everything before that is done with.
- **Made public**, an entry becomes a shared bill with its own date and leaves the private list in the same step. Interest starts anew there: a week free at least, and the lower limit of shared bills.

## Repeating bills

Every week, every two weeks, every month or every year, always counted from the first one: a bill of the 31st comes on the last day of a shorter month and goes back to the 31st after it. No server does this. Whoever opens the app first adds what has come due, and each one has a fixed ID made from its date, so two phones can't add it twice. Changing one of them doesn't change those that follow. For that, stop it and add a new one.

## How it's tested

- Thousands of random splits have to add up to the last paisa.
- Random groups are settled the way the app suggests, and everybody has to be at zero.
- Interest is worked out a second time in another way, and both have to agree.
