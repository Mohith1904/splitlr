#!/usr/bin/env python3
"""Packs the word lists into lib/core/words.g.dart. Run it from anywhere after changing a list."""
import collections, glob, json, os, re, unicodedata
HERE = os.path.dirname(os.path.abspath(__file__))
C = json.load(open(HERE + '/pictures.json'))
home = {p['id']: c for c, v in C['categories'].items() for p in v['pictures']}
mixes = C['mixes']

# Whoever knows an area best has the last word on it, so the more exact lists come later.
ORDER = ['indian-languages', 'home-bills-money', 'shopping-health', 'fun-gifts-study-family', 'transport-stay', 'groceries', 'world-food-drink', 'indian-food', 'tricky-phrases', 'fixes']


def clean(key):
    # Accents go from Latin letters, as they do in the app. Joiners say nothing.
    key = re.sub('[\u0300-\u036f\u200c\u200d\ufe0e\ufe0f]', '', unicodedata.normalize('NFKD', key.lower()))
    key = unicodedata.normalize('NFC', key).replace('’', "'")
    return ' '.join(re.sub(r"[^\w\s\u0900-\u0DFF\u0600-\u06FF]", ' ', key.replace("'", '')).split())


def category(v):
    return v[2] if len(v) > 2 else (mixes[v[0][1:]]['category'] if v[0].startswith('~') else home[v[0]])


words, clashes = {}, []
for name in ORDER:
    path = f'{HERE}/lists/{name}.json'
    if not os.path.exists(path):
        continue
    for key, v in json.load(open(path)).items():
        k = clean(key)
        if not k or k.isdigit():
            continue
        if v is None:  # a fix that takes a word out
            words.pop(k, None)
            continue
        old = words.get(k)
        # That list is about phrases. Its single words only fill gaps.
        if old and name == 'tricky-phrases' and ' ' not in k:
            continue
        if old and (old[0] != v[0] or category(old) != category(v)):
            clashes.append((k, old, v, name))
        words[k] = v

groups = collections.defaultdict(list)
for k, v in words.items():
    c = category(v)
    own = mixes[v[0][1:]]['category'] if v[0].startswith('~') else home[v[0]]
    groups[f"{v[0]} {v[1]}" + ('' if c == own else f' {c}')].append(k)

text = '\n'.join(f"{h}:{','.join(sorted(ks))}" for h, ks in sorted(groups.items()))
catalog = '\n'.join(' '.join([c] + [p['id'] for p in v['pictures']]) for c, v in C['categories'].items())
mixtext = '\n'.join(' '.join([m, v['category']] + v['pictures']) for m, v in mixes.items())
emoji = {}
for v in C['categories'].values():
    for p in v['pictures']:
        if p['emoji']:
            emoji.setdefault(p['emoji'].replace('\ufe0f', ''), p['id'])
for e, target in json.load(open(HERE + '/emoji.json')).items():  # others that say the same
    emoji.setdefault(e, target)
q = lambda s: s.replace('\\', '\\\\').replace('$', '\\$').replace("'''", "\\'\\'\\'")
out = f"""// Made by tool/words/build.py from the lists next to it. Don't edit.
// ignore_for_file: lines_longer_than_80_chars

/// Each category with its pictures.
const catalogText = '''
{catalog}''';

/// Sets of pictures: name, category, pictures.
const mixesText = '''
{mixtext}''';

/// Emoji people type, and the picture or mix that shows the same.
const emojiPictures = {{
  {', '.join(f"'{e}': '{i}'" for e, i in emoji.items())},
}};

/// Pictures in words, where the ID doesn't say it already.
const pictureNames = {{
  {', '.join(f"'{p['id']}': '{p['name'].lower().replace(chr(39), '')}'" for v in C['categories'].values() for p in v['pictures'] if p['id'] != p['name'].lower())},
}};

/// `picture weight category?:word,word`. {len(words)} words and phrases.
const wordsText = '''
{q(text)}''';
"""
open(HERE + '/../../lib/core/words.g.dart', 'w').write(out)
print(len(words), 'words,', len(groups), 'groups,', len(text.encode()) // 1024, 'KB of text;', len(clashes), 'words two lists disagree on')
json.dump(clashes, open('/tmp/clashes.json', 'w'), ensure_ascii=False, indent=0)
