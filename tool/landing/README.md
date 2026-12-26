# The page before sign-in

The page itself is in `landing/` (plain HTML, CSS and scripts, no build step). Open `landing/index.html` through any small web server.

- `js/world.js`: the coin world. One lap takes 55 seconds; every stop, bill and payment is a line in a list at the top.
- `js/table.js`: the coin lying down: cutting it into shares, seats, threads.
- `js/pages.js`: what can be used on each page: the typed bill, the cuts, the receipt, the knot of debts, the phone, the night, the coins, the logo.
- `js/stage.js`: who stands where on which page, what is painted, and how pages turn (wheel, keys, finger).
- `js/sums.js`: the maths. No amount on the page is typed in twice.
- `js/pictures.js`: made by `pack.py`. Don't edit it by hand.

## What is here

- `toys.py`, `cast.py`: the 3D models (Blender as a Python module, `pip install bpy`). `cast.py 72 out low,high,small,lying,moon` renders the friends, their faces, and the coins. The paths at the top of the files point to the machine they were made on.
- `sample.cjs`, `symbols.json`: the signs on the small coins, taken from the Lucide icons (ISC licence).
- `toys_post.py`, `pack.py`: cut the pictures small and write `js/pictures.js`.
- `sums.test.cjs`: 20,000 random groups: payments always make everybody even, and nobody pays more than they owe.
- `use.cjs`, `look.cjs`, `jumps.cjs`: use the page like a person, take pictures at any moment, and look for sudden jumps.

Bill pictures and dishes are from Microsoft's Fluent Emoji (MIT licence), the typeface is Archivo (Open Font Licence).
