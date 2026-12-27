# Which picture a bill gets

The app picks a picture and a category from what a bill is called, on the phone,
without sending anything anywhere. It knows a few thousand words and what each one
stands for.

| File | What it is |
| --- | --- |
| `pictures.json` | Every picture, its category and what it shows. Also the mixes: sets to choose from when only the kind of thing is known, such as any meal. |
| `lists/*.json` | The words. Each points to a picture or a mix, with a weight: 3 settles it alone, 2 usually, 1 is only a hint. A third value puts it in another category than the picture's own. |
| `lists/tricky-phrases.json` | Words that mean something else together, such as pet hospital. Its single words only fill gaps. |
| `lists/fixes.json` | Corrections. It is read last, so it wins. `null` takes a word out. |
| `exam/*.json` | Bill titles with the answers people would accept, written by others who never saw the lists. Those in `real.json` are from public lists of shared expenses, with people's names changed. |
| `build.py` | Packs the lists into `lib/core/words.g.dart`. |
| `measure.dart` | Takes the exam. |

To teach it a word, add it to `lists/fixes.json` and run

    python3 tool/words/build.py
    dart run tool/words/measure.dart

`lib/core/pictures.dart` does the reading: phrases before words, the last word of a
phrase before the others, words run together, slips of the finger, dropped vowels,
emoji. Words in nine Indian scripts that aren't in the lists are read by their
sound, so an English word written in Hindi or Tamil works too. What somebody picked by hand for the same words always comes first.

The pictures are from Microsoft's Fluent emoji (MIT licence, see
`assets/art/bills/LICENSE.txt`), 112 pixels wide.
