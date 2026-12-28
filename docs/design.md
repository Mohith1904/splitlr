# Design

How Splitlr looks and moves, and the rules that keep it looking like one thing. The look was chosen step by step from many samples, so what is written here is decided, not only how it happens to be.

![Home on the website](../web/docs/pictures/web-home.webp "Light")
![Home on the website in dark mode](../web/docs/pictures/web-home-dark.webp "Dark")

## The idea

A photo studio. Quiet grey walls, white tiles, warm light, and friends made of wood around a stone that is cut like a cake: everyone gets their slice. The page itself stays calm, so that the amounts and the people speak.

Home is where people decide whether they like the app, so it gets the big picture and the movement. Every other page is there to get something done: light, quick, and with little on it.

## Colours

About 60% of a page is grey and white, 30% is warm brown, and 10% is black. Colours are used by their name in `lib/ui/theme.dart`, never as a number in a page, so light and dark both work. Only what lies on a picture has colours of its own, because it looks the same in both.

| Name | Light | Dark | What it's for |
|---|---|---|---|
| `canvas` | `#EDEDED` | `#141211` | The page itself |
| `surface` | `#FFFFFF` | `#211E1C` | Tiles, sheets and bars |
| `sunken` | `#F3EFEB` | `#2D2926` | Boxes and choices on a tile |
| `line` | `#ECE7E2` | `#37322E` | Fine lines around boxes, and between two parts of a tile |
| `ink` | `#141213` | `#F5F1ED` | Words, and the one thing to press |
| `onInk` | `#FFFFFF` | `#141211` | Words on that button |
| `muted` | `#6A6058` | `#BBB1A8` | Words that matter less |
| `faint` | `#6F655D` | `#A1978E` | Examples in empty boxes |
| `jade` | `#2A6B45` | `#83CB9F` | Money that comes to you |
| `jadeSoft` | `#DFEDE4` | `#203629` | Behind it |
| `orange` | `#B4431C` | `#F39C77` | Money you owe. Also what is wrong, late, or deletes something |
| `orangeSoft` | `#F8E3D9` | `#44281C` | Behind it |
| `own` | `#6E4A30` | `#DDBE9F` | What only you see, together with a lock |
| `ownSoft` | `#F3EFEB` | `#2D2926` | Behind it |
| `chart` | `#3D3530` | `#D8CEC5` | Bars in charts, because green and rust mean something else |
| `chartSoft` | `#DAD3CC` | `#4A433D` | Bars that are in the background |
| `stage` | `#E6DBCE` | `#574A3F` | Behind the figures in round pictures |
| `pick` | `#F1ECE7` | `#3B3531` | The tab you're on |
| `lift` | `#FFFFFF` | `#4A433D` | The choice that is on, in a groove |

- **Black is for the thing to press**, and for messages, ticks and switches that are on. In the dark it's cream. There is one black button on most pages. The tab you're on is light brown and a choice that is on gets an outline, both on purpose.
- **Green comes to you or is done, rust is yours to pay or needs a look.** Nothing is ever green or rust just to look nice.
- The wall in the big picture and behind the logo is `#54453A`, the logo on it `#F5F1ED`. Both are the same in light and dark.
- Words reach a contrast of at least 4.5 to 1 on the page, on tiles and in boxes.

## Letters

Phones and the website have different fonts, because each looks best with its own. Headings and large amounts have a heading font, everything else a plain one.

<!-- show: letters -->

| Name | Phone | Website | What it's for |
|---|---|---|---|
| `huge` | 46 | 40 | The amount a page is about |
| `headline` | 26 | 40 | The sentence on Home |
| `title` | 28 | 26 | The name of a main page |
| `amountBig` | 22 | 20 | The sum above a list |
| `heading` | 21 | 19 | The title of a page or a sheet |
| `amount` | 17 | 17 | Amounts in lists |
| `button` | 16 | 16 | Buttons |
| `strong` | 16 | 16 | Names, and what someone looks for |
| `body` | 16 | 16 | Everything that is read |
| `smallStrong` | 14 | 14 | Choices and messages |
| `small` | 13.5 | 14 | The second line |
| `tiny` | 12.5 | 12.5 | Marks in charts |

- The first five are in the heading font, medium weight. Headings aren't bold.
- Amounts, buttons, tabs, choices and messages are semi-bold (600), names medium (500), the rest regular (400). Nothing is heavier than that.
- **Large letters are for amounts.** *All settled* is small, because there is no amount.
- In the plain font all digits have the same width, so amounts in lists line up.

## Shapes

- **Everything is round.** Tiles have corners of 28, smaller things inside them 18, boxes to type in 24, and sheets 34. Buttons, choices and tabs are pills. Pictures of people are circles.
- **A page is made of tiles.** What belongs together is on one tile, not on one tile each. Its rows need no lines. A fine line only parts two different things on it.
- A tile is as tall as what is in it, and one with nothing to say isn't there.
- **Nothing gets a shape behind it that wasn't there before**, neither words nor icons, whether it's pointed at, chosen or new.
- Only what floats or can be moved has a shadow, such as the bar on a phone, menus, and round buttons on a photo.

### The cut

The logo is a coin with a cut through it. That cut is the one thing that isn't round, so it's kept for the one thing to press.

<!-- show: cut -->

| It's there | It isn't |
|---|---|
| In the main button of a page | In a button beside another one, such as *Not yet* and *Yes, paid* |
| In a message with something to press: *Dinner added / Tell Ravi* | In a message that only says something |
| Beside the name on a phone's Home, where the picture begins | On other pictures and tiles |
| In front of the arrow of *Settle up* on the website | In outlined buttons, choices, tabs and round buttons |

It leans 24 degrees like the one in the logo, is 5 pixels wide, and shows whatever is behind it. No word ever touches it, however large the letters are. It's drawn in `lib/ui/cut.dart`. `test/cut_test.dart` checks its shape, and `test/screens_test.dart` that no word gets near it.

## Movement

<!-- show: movement -->

- **0.27 seconds to come, 0.16 to go**, and never at the same speed all the way: quick to start and soft to stop (`cubic-bezier(0.16, 1, 0.3, 1)`).
- **It says where it comes from.** Dates, questions and menus grow out of what was pressed and go back into it. On a phone, sheets come up from the bottom and pages from the side.
- **It says something.** Digits turn over one by one, a wrong PIN shakes, a payment gets a tick, the coin flies to whoever has the money, a photo travels from its tile to the top of its page. Movement that only decorates stays away, except on Home.
- **Nobody waits for it.** The page can be used while things move, and any tap ends the opening.
- Whoever asked their device for less movement gets the result without the show.

### Home on the website

The only page with an opening: in 3.4 seconds the slices of the seat come together, the friends arrive, the amounts count up and the latest bills print like a receipt. All of it happens at the same time, not one after the other, and once in each visit. If a computer is too slow for it, the page is simply there.

## Pointing, pressing and keys

- Tiles, pills and rows light up inside the shape they have, a row from edge to edge.
- Bare words get a line under them. Icons make a small move that says what they do. Pictures come a little closer.
- With the keyboard, a line shows where you are, and only while the keys are used.
- What there is to press is large enough for a thumb: 44 pixels and more, apart from a few small things inside a row.

## Words

Few, plain and friendly, in English that is easy for people who learned it as a second language.

| Not this | This |
|---|---|
| You paid ₹213 | You ₹213 |
| You lent ₹1,706.25 | ₹1,706.25 in green |
| Settle up, in a group | Settle |
| Your expense was added successfully! | Dinner added |
| Something went wrong. Please try again later. | You're offline. Connect and try again. |
| Are you sure you want to delete this? | Delete Goa trip? You can bring it back in Settings. |

- **A colour, a coin or a picture first.** Words only for what those can't say.
- **Screen readers hear the whole sentence**, such as "Ravi owes you ₹500", where the eye only gets an amount in green.
- **Buttons say what happens:** Save, Pay, Show Ravi. Not OK or Submit.
- **What went wrong comes with what to do.**
- They're called *personal* debts, not private or secret ones. And it's *bills*, not expenses or transactions.
- Nobody is a he or a she. Everyone is *they*, because a name doesn't tell.
- Amounts look the way people write them: ₹1,20,000 with Indian commas, no decimals when they're zero, and a real minus sign.
- Days are *Today*, *Yesterday* or *21 Dec*. The year is only there when it's another one.
- Only the first word of a title starts with a capital.

## Pictures

- **Friends made of wood.** 20 figures, made for Splitlr. Everyone without a photo gets one, and friends get different ones. Their own photo always comes first. The letter Google draws for people without a photo doesn't count as one.
- **Bills** have a small 3D picture that fits what they're called. The same kind of bill doesn't always get the same one, so a list doesn't look like a form. They are Microsoft's Fluent Emoji.
- **Groups** have a photo. 13 come with the app, from Unsplash.
- **Icons** are the thin ones of Lucide.
- No drawn people, no animals for people, no made-up mascots.

## The logo

One coin, cut in two, the halves slid along the cut until they make an S. The name stands beside it. Both are drawn, not typed, so they're the same everywhere.

- Black on a light page, cream on a dark one, and cream on the brown wall as the app's icon.
- No other colours, no shades, no outline, nothing around it.
- The same outline is in `lib/ui/art.dart`, `web/index.html`, `web/film.js`, `web/icons/mark.svg`, `web/docs/logo.svg` and Android's `drawable` folder. `test/logo_test.dart` compares them.

## The opening

<!-- show: film -->

The film tells what the app does: six friends owe each other eleven times, it comes down to one payment, and the last two hop on a coin that is cut into the logo. Then the page is cut open along it, and the app is there.

| When | What plays |
|---|---|
| The first time, also after the browser's or the app's data was cleared | All of it |
| Nobody has signed in here or started without an account, and it wasn't seen for three days | All of it |
| The app takes long to get ready, once a day at most | The film, until the app is there |
| Every other time | Only the logo and the name. On the website the coin falls first |
| A link to one place, such as an invite | Nothing |
| The device asks for less movement, a browser for less data, or the film is turned off in Settings | Nothing |

- The app gets ready behind it. The first time the film plays to its end unless somebody taps, because it says what Splitlr is.
- A tap, a click or a key skips it. On the website, a click on the logo on Home plays the short one again.
- Once the app is there, nothing in front keeps anybody out for longer than 12 seconds.

## When to celebrate

Paper rains when the last payment settles a whole group, or when nothing is open between you and anybody any more. Not for adding a bill, paying one friend, signing in or pressing a button. That's what keeps it worth something.

## For everyone

- Letters can be twice as large, and windows as narrow as 320 pixels. A test opens almost every page in seven sizes.
- Everything works with the keyboard alone, and with a screen reader.
- Nothing is said by a colour alone: the place, a sign or the spoken words say it too.

## Tried and turned down

So that nobody has to try them again:

- Trains and tickets, sky blue with red, and other themes that are about something else than sharing
- Drawn people, animals, snacks and monsters as friends
- A tile of its own for each number, dark headers that change from page to page, and bars that show progress, except for the budget
- Black tabs, a brown page, and round blobs behind words
- A film or paper rain for everything that is done
- Thin lines like on paper in place of round tiles. The round ones won, with the cut added
