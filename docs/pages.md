# Pages

How the app and the website are laid out, page by page. The pictures show how it has to look: after a change, compare with them. They're of made-up people, and [taken by a script](changes.md#pictures-in-these-docs).

## Phone and website

It's one app with two layouts. What decides is the width of the window, not the device: from 960 pixels on it's the website's layout, below that the phone's, in a small browser window as well.

| | Phone | Website |
|---|---|---|
| Getting around | A bar at the bottom: **Home, Friends, Groups, Activity**, and a round black **+** beside it. It floats over these four pages and isn't on the others | A bar at the top left of every page: the logo, the same four words, and your picture |
| Settings | Your picture, top right | Your picture in the bar |
| Adding a bill | The **+**, and one in every group | A line to type in on Home and in groups, and a button at the top right on most other pages |
| Fonts | Eczar and Hanken Grotesk | Archivo, wide for headings |
| Two columns | Never | Home, Friends, a group, Your spending |
| Widest | 640 for a page's content, 560 on Home | 1,560 for the whole site, about 1,150 for groups and Your spending, 640 for forms and lists |

- Every page has an address of its own, so the browser's back button works.
- On a phone, the back button goes back one page. From Friends, Groups and Activity it leads to Home, and from there it closes the app.
- A bill, a payment, a personal debt, a new group and the usual split are forms: they have a cross at the top left and the main button at the bottom, always in reach. Other inner pages have an arrow.
- What only asks one thing opens over the page: as a sheet from the bottom of a phone, and out of what was pressed for a date or a yes or no.

## Home

The one page that may show off. It answers one question: where do I stand?

![Home on the website](../web/docs/pictures/web-home.webp "The website")
![Home on a phone](../web/docs/pictures/phone-home.webp "A phone")
![Home on a phone in dark mode](../web/docs/pictures/phone-home-dark.webp "Dark mode")

From top to bottom on a phone, and spread over the window on the website:

1. **The picture.** You and the four friends with the biggest balances sit on a round seat, cut like a cake. They fidget now and then. On the website they hop when you point at them and show what is between you, and a tap opens their row.
2. **Questions**, when there are any: somebody wants to join a group, or "Is this your Rohan?" On the website they're below the sentence.
3. **One sentence** in large letters: *You get ₹14,488.09*, or *You owe*. If nothing is open it says *All settled*, small. If you owe one friend what another owes you, it's *Even overall*.
4. **The switch:** All, Groups, No group, Personal, each with its amount. It changes the sentence, the lists and the latest bills together.
5. **You owe** and **You get.** Everybody by name, biggest first. A long list starts with the first few, and the rest is one tap away. A tap on a name opens what it's made of and what to do about it: pay, settle, remind.
6. **A way to sign in**, for people who use it without an account.
7. **The latest bills**, up to four on a phone and up to three on the website.

Only the website has these as well:

- **The groups used last as photos.** The one you point at follows the pointer, gets wider and shows its last bills, while the others step aside.
- **Settle up** in the corner of the big picture, while you owe somebody. It opens the row of the one you owe most.
- **The line for a new bill**, which types an example by itself.
- **Your share of the newest bill**, for five seconds when Home opens or when a bill is new.

### For someone new

![Home for someone new on the website](../web/docs/pictures/web-new.webp "The website")
![Home for someone new on a phone](../web/docs/pictures/phone-new.webp "A phone")

Pictures to start with, not empty boxes. On a phone: **Start with a group** first (new, join, bring from Splitwise), then **Add your first bill** with six everyday bills, then a personal debt. The website also has *Add a friend*.

## Friends

![Friends on the website: the list on the left, one friend on the right](../web/docs/pictures/web-friends.webp "The website")
![The list of friends on a phone](../web/docs/pictures/phone-friends.webp "A phone")
![One friend on a phone](../web/docs/pictures/phone-friend.webp "One friend")

- **The list** has everybody, biggest balance first, and can show only the people you owe or only those who owe you. **Personal** is below it, with a lock.
- **One friend on a phone** is a green wall if they owe you and a rust one if you owe them, with both figures, the amount and an arrow in the direction the money has to go. Below are round buttons for what to do, how it adds up, and the latest bills.
- **On the website** the list stays on the left while a friend is open on the right. The wall there has one figure, the amount and the buttons.
- With nothing open there is no wall, only *All settled*.

## Groups

![A group on the website, with bills on the left and balances on the right](../web/docs/pictures/web-group.webp "The website")
![All groups on a phone](../web/docs/pictures/phone-groups.webp "All groups")
![A group on a phone](../web/docs/pictures/phone-group.webp "One group")

- **All groups** are photos with the name and where you stand. Below them are friends you share bills with outside groups (*No group*), and groups you've asked to join.
- **One group** has its photo on top with who is in it, then what you owe or get with **Settle**, then **Bills**, **Balances** and **Charts**. Those are tabs under the amount on a phone. On the website the bills are on the left and the other two on the right.
- A bill in the list has its day, its picture, who paid how much, and what it means for you: green comes to you, rust is yours to pay.
- On a phone, a round black **+** adds a bill to this group. On the website it's the line above the bills.

## Activity

What happened in your groups, by day, with the face of whoever did it. The first row leads to **Your spending** and says what you spent this month.

## All addresses

What stands in `{ }` is different for each record.

| Address | Page |
|---|---|
| `/` | Home |
| `/friends` | All friends |
| `/people/{key}` | One friend |
| `/groups` | All groups |
| `/groups/new` | New group |
| `/groups/{gid}` | One group, or the bills between you and one friend |
| `/groups/{gid}/invite` | Adding and inviting people |
| `/groups/{gid}/settings` | Name, photo, people, splitting, repeating bills, leaving |
| `/groups/{gid}/split` | The usual split |
| `/groups/{gid}/pool` | Trip pool |
| `/groups/{gid}/settle` | Settle up, and one payment |
| `/groups/{gid}/deleted` | Deleted bills |
| `/groups/{gid}/e/{eid}` | One bill or payment, with comments and history |
| `/groups/{gid}/e/{eid}/edit` | Changing it |
| `/add` | New bill |
| `/activity` | What happened |
| `/spending` | Your spending |
| `/spending/{sid}` | Something you bought alone |
| `/private` | All personal debts |
| `/private/{pid}` | Personal debts with one person |
| `/private/{pid}/show` | Make it public |
| `/private/add` | New personal debt |
| `/private/loan/{lid}` | One entry |
| `/private/deleted` | Deleted entries |
| `/search` | Search |
| `/settings` | Settings |
| `/settings/deleted` | Deleted groups |
| `/import` | Bring from Splitwise |
| `/join` | Joining with a group ID or a link |
| `/join/{gid}/{token}` | An invite link. The Android app opens these too |
| `/welcome` | Signing in, or starting without an account |
| `/number` | Mobile number and UPI ID, once after signing in |

Whoever has neither signed in nor started without an account is sent to `/welcome`, and to where they wanted to go right after. `/docs` isn't a part of the app: it's these pages.

## In front of the app

While the app gets ready, a page in the brown of Home's picture stands in front of it, and is cut open along the logo. [Which film plays when](design.md#the-opening)
