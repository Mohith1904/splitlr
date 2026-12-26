/// Picks a little picture and a category for a bill from what it's called, and a
/// cover photo for a group from its name.
///
/// There is no AI model behind this and nothing is sent anywhere. A list of a few
/// thousand words says what each one stands for (see tool/words), and the rest
/// is about finding those words in what people really type: phrases, words run
/// together, slips of the finger, dropped vowels and emoji.
library;

import 'dart:math' as math;

import 'words.g.dart';

// ---- the pictures ----------------------------------------------------------

/// Every picture with the category it belongs to, the plainest first.
final Map<String, List<String>> picturesByCategory = {
  for (final line in catalogText.trim().split('\n'))
    if (line.split(' ') case [final category, ...final ids]) category: ids,
};

final Map<String, String> _home = {
  for (final e in picturesByCategory.entries)
    for (final id in e.value) id: e.key,
};

/// Sets of pictures for when only the kind of thing is known: any meal, any ride.
final Map<String, (String category, List<String> pictures)> _mixes = {
  for (final line in mixesText.trim().split('\n'))
    if (line.split(' ') case [final name, final category, ...final ids]) name: (category, ids),
};

/// The pictures a target of the word list stands for, one unless it's a mix.
List<String> _open(String target) => target.startsWith('~') ? _mixes[target.substring(1)]!.$2 : [target];

/// What stands for a category in charts and lists of categories.
String categoryPicture(String category) => picturesByCategory[category]?.first ?? 'other';

bool isPicture(String? id) => _home.containsKey(id);

/// A picture in words, for screen readers.
String pictureName(String id) => pictureNames[id] ?? id;

/// The category a picture belongs to.
String? categoryOfPicture(String id) => _home[id];

// ---- the words -------------------------------------------------------------

class _Word {
  const _Word(this.target, this.weight, this.category);

  /// A picture, or a set of them written as `~meal`.
  final String target;

  /// 3 settles it alone, 2 usually, 1 is only a hint.
  final int weight;
  final String category;
}

class _Words {
  _Words() {
    for (final line in wordsText.split('\n')) {
      final head = line.indexOf(':');
      if (head < 0) continue;
      final [target, weight, ...rest] = line.substring(0, head).split(' ');
      final word = _Word(
        target,
        int.parse(weight),
        rest.firstOrNull ?? (target.startsWith('~') ? _mixes[target.substring(1)]!.$1 : _home[target]!),
      );
      for (final key in line.substring(head + 1).split(',')) {
        all[key] = word;
        final parts = key.split(' ');
        if (parts.any(
          (p) =>
              _digit.hasMatch(p) ||
              parts.length > 1 && (_turns.containsKey(p) || _turnsBack.contains(p) || _joins.contains(p)),
        )) {
          whole.add((parts.reduce((a, b) => a.length >= b.length ? a : b), _asWritten(parts), word));
          continue;
        }
        final n = ' '.allMatches(key).length + 1;
        if (n > longest) longest = n;
        for (final p in parts) {
          if (vocabulary.add(p) && p.length >= 5 && _latin.hasMatch(p)) (this.parts[p.length] ??= []).add(p);
        }
        if (n > 1) {
          joined.putIfAbsent(key.replaceAll(' ', ''), () => word);
        } else {
          if (key.length >= 5 && word.weight > 1 && _latin.hasMatch(key)) (byLength[key.length] ??= []).add(key);
          final bones = _bones(key);
          if (bones.length >= 4 && word.weight > 1) skeletons.putIfAbsent(bones, () => key);
        }
      }
    }
  }

  final all = <String, _Word>{};

  /// `7 eleven`, `ps5`, `fish and chips`, `hop on hop off`: looked for in the title
  /// as it is, before it's taken apart. Each with its longest word, to skip most.
  final whole = <(String, RegExp, _Word)>[];

  /// Phrases written as one word: `icecream` for `ice cream`.
  final joined = <String, _Word>{};
  final byLength = <int, List<String>>{};

  /// Every word that is in a phrase, by its length.
  final vocabulary = <String>{};
  final parts = <int, List<String>>{};
  final skeletons = <String, String>{};
  int longest = 1;

  /// Single words by how they sound without vowels, for other scripts.
  late final bySound = () {
    final out = <String, List<(String, _Word)>>{};
    for (final MapEntry(:key, value: word) in all.entries) {
      if (word.weight < 2 || key.length < 3 || !_latin.hasMatch(key)) continue;
      // A soft g sounds like a j: charger, gym.
      final soft = key.replaceAllMapped(RegExp('d?g([eiy])'), (m) => 'j${m[1]}');
      for (final k in {key, soft}) {
        final sound = _sound(k);
        (out[_consonants(sound)] ??= []).add((sound, word));
      }
    }
    return out;
  }();
}

final _words = _Words();
final _latin = RegExp(r'^[a-z]+$');
final _digit = RegExp(r'\d');

RegExp _asWritten(List<String> parts) => RegExp(
  '(?<![\\p{L}\\p{M}\\d])${parts.map((p) => p == 'and' || p == 'n' ? '(?:and|n|&|\\+)' : p).join('[^\\p{L}\\p{M}\\d]*')}(?![\\p{L}\\p{M}\\d])',
  unicode: true,
);

/// A word without its vowels, the way people shorten it: `brkfst`.
String _bones(String w) => w.isEmpty ? w : w[0] + w.substring(1).replaceAll(RegExp('[aeiou]'), '');

_Word? _known(String w) {
  final hit = _words.all[w];
  if (hit != null || w.length < 4 || !w.endsWith('s')) return hit;
  return _words.all[w.substring(0, w.length - 1)] ??
      (w.endsWith('ies') ? _words.all['${w.substring(0, w.length - 3)}y'] : null) ??
      (w.endsWith('es') ? _words.all[w.substring(0, w.length - 2)] : null);
}

/// Whether [word] says something about a bill, and so isn't somebody's name.
bool isBillWord(String word) => (_known(word.toLowerCase())?.weight ?? 0) > 1;

/// A known word with an ending: `dosalu`, `photographer`, `వాడకి`. Many Indian
/// languages put what others say with `for` and `of` at the end of a word.
_Word? _stem(String w) {
  final latin = _latin.hasMatch(w);
  final least = latin ? 5 : 3, most = latin ? 3 : 5;
  for (var n = w.length - 1; n >= least - 1 && w.length - n <= most; n--) {
    // One letter more is fine after a shorter word: `momoz`, `milkk`.
    if (n < least && (w.length - n > 1 || !w.endsWith('z') && w[n] != w[n - 1])) break;
    final k = _words.all[w.substring(0, n)];
    if (k != null && k.weight > 1) return k;
  }
  return null;
}

/// The nearest known word, [far] slips away.
_Word? _nearly(String w, int far) {
  if (w.length < 5 || !_latin.hasMatch(w)) return null;
  for (var n = w.length - far; n <= w.length + far; n++) {
    for (final k in _words.byLength[n] ?? const <String>[]) {
      // People rarely get the first letter wrong. In a short word one changed
      // letter makes another word too easily.
      if (k.codeUnitAt(0) != w.codeUnitAt(0) || w.length == 5 && k.length == 5 && !_swapped(w, k)) continue;
      if (_slips(w, k, far) <= far) return _words.all[k];
    }
  }
  return null;
}

/// [w] as it was meant, if that is one slip away from a word in some phrase.
String? _put(String w) {
  if (w.length < 5 || !_latin.hasMatch(w) || _known(w) != null || _words.joined.containsKey(w)) return null;
  for (var n = w.length - 1; n <= w.length + 1; n++) {
    for (final k in _words.parts[n] ?? const <String>[]) {
      if (k.codeUnitAt(0) != w.codeUnitAt(0) || w.length == 5 && k.length == 5 && !_swapped(w, k)) continue;
      if (_slips(w, k, 1) <= 1) return k;
    }
  }
  return null;
}

/// The same letters with two next to each other the wrong way round.
bool _swapped(String a, String b) {
  for (var i = 0; i < a.length - 1; i++) {
    if (a.codeUnitAt(i) == b.codeUnitAt(i)) continue;
    return a.codeUnitAt(i) == b.codeUnitAt(i + 1) &&
        a.codeUnitAt(i + 1) == b.codeUnitAt(i) &&
        a.substring(i + 2) == b.substring(i + 2);
  }
  return false;
}

/// Keys next to each other, then letters people write for one another.
const _near = [
  'qw', 'we', 'er', 'rt', 'ty', 'yu', 'ui', 'io', 'op', 'as', 'sd', 'df', 'fg', 'gh', 'hj', 'jk', 'kl', 'zx', 'xc', //
  'cv', 'vb', 'bn', 'nm', 'qa', 'wa', 'ws', 'es', 'ed', 'rd', 'rf', 'tf', 'tg', 'yg', 'yh', 'uh', 'uj', 'ij', 'ik',
  'ok', 'ol', 'pl', 'az', 'sz', 'sx', 'dx', 'dc', 'fc', 'fv', 'gv', 'gb', 'hb', 'hn', 'jn', 'jm', 'km',
  'ae', 'ai', 'ao', 'au', 'ei', 'eo', 'eu', 'iu', 'ou', 'iy', 'ey', 'ck', 'kq', 'cs', 'gj', 'dt', 'bp', 'vw', 'jz',
];
final _alikePairs = {
  for (final p in _near) ...[(p.codeUnitAt(0), p.codeUnitAt(1)), (p.codeUnitAt(1), p.codeUnitAt(0))],
};
bool _alike(int a, int b) => _alikePairs.contains((a, b));

/// Letters to change, add, drop or swap to get from [a] to [b], up to [limit].
int _slips(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  var before = <int>[], last = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final row = List<int>.filled(b.length + 1, i);
    var least = i;
    for (var j = 1; j <= b.length; j++) {
      final same = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1);
      // A wrong letter is a slip when its key is next door or it sounds alike.
      // Otherwise it's more likely another word, such as a name.
      final cost = same ? 0 : (_alike(a.codeUnitAt(i - 1), b.codeUnitAt(j - 1)) ? 1 : 2);
      var v = math.min(math.min(row[j - 1], last[j]) + 1, last[j - 1] + cost);
      if (i > 1 && j > 1 && a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) && a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
        v = math.min(v, before[j - 2] + 1);
      }
      row[j] = v;
      if (v < least) least = v;
    }
    if (least > limit) return limit + 1;
    before = last;
    last = row;
  }
  return last[b.length];
}

/// `movietickets`, `autofare` and `cabtoairport`: two known words with the space
/// missing, and how much the second one counts.
(_Word, _Word, double)? _halves(String w) {
  if (w.length < 7) return null;
  (_Word, _Word, double)? best;
  var most = 0;
  for (var i = 3; i <= w.length - 3; i++) {
    final a = _known(w.substring(0, i));
    if (a == null) continue;
    var rest = w.substring(i), counts = 1.0;
    if (_known(rest) == null) {
      for (final t in const ['to', 'for', 'at', 'in', 'from', 'with', 'and', 'n']) {
        if (rest.startsWith(t) && rest.length >= t.length + 4 && _known(rest.substring(t.length)) != null) {
          rest = rest.substring(t.length);
          counts = _turns[t] ?? 0.85;
          break;
        }
      }
    }
    final b = _known(rest);
    if (b == null || a.weight + b.weight <= most) continue;
    most = a.weight + b.weight;
    best = (a, b, counts);
  }
  return most > 2 ? best : null;
}

// ---- reading a title -------------------------------------------------------

/// What a title seems to be about.
class BillLook {
  const BillLook(this.target, this.category, {this.also = const [], this.sure = true});

  /// A picture, or a set of them such as `~meal`.
  final String target;
  final String category;

  /// Other pictures that would fit, best first.
  final List<String> also;

  /// False when only a hint was found.
  final bool sure;

  /// The pictures this could be, one unless it's a set.
  List<String> get pictures => _open(target);
}

const _marks = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ā': 'a', 'ī': 'i', 'ū': 'u', 'ō': 'o', 'ş': 's', 'ś': 's', 'ṣ': 's',
};

final _pieces = RegExp(r"[\p{L}\p{M}]+(?:['’][\p{L}]+)?|\d+|[^\s]", unicode: true);

/// What comes after these says where, when, who for or with whom, not what. The
/// number is how much it still counts.
const _turns = {
  'at': 0.45,
  'in': 0.45,
  'from': 0.45,
  'for': 0.45,
  'to': 0.45,
  'with': 0.45,
  'w': 0.45,
  'near': 0.45,
  'by': 0.45,
  'on': 0.45, //
  '@': 0.45, '(': 0.45, 'of': 0.45, 'via': 0.45, 'after': 0.35, 'before': 0.35, 'during': 0.35, 'while': 0.35,
};

/// In Hindi it's the other way round: `train mein khana` is food, in a train.
const _turnsBack = {
  'mein', 'me', 'pe', 'par', 'se', 'ko', 'ke', 'ka', 'ki', 'में', 'पर', 'से', 'को', 'के', 'का', 'की', //
};

/// What comes after these is a second thing.
const _joins = {'and', 'n', '&', '+', ',', '/', 'plus', 'aur', 'और', 'आणि', '-', '|', ';', '.'};

/// A title in small letters without accents, the form corrections are kept in.
String billKey(String title) => _pieces
    .allMatches(_plain(title))
    .map((m) => m[0]!)
    .where((w) => RegExp(r'\p{L}', unicode: true).hasMatch(w))
    .join(' ');

String _plain(String text) => text
    .toLowerCase()
    // Signs that only say how the one before looks: skin tones, joiners.
    .replaceAll(RegExp('[\u200c\u200d\ufe0e\ufe0f]|[\u{1f3fb}-\u{1f3ff}]', unicode: true), '')
    .replaceAllMapped(RegExp('[à-ỹ]'), (m) => _marks[m[0]] ?? m[0]!)
    // Some keyboards write a letter and the dot below it as one.
    .replaceAllMapped(RegExp('[\u0958-\u0a5e\u0b5c\u0b5d]'), (m) => _dotted[m[0]] ?? m[0]!);

const _dotted = {
  '\u0958': '\u0915\u093c', '\u0959': '\u0916\u093c', '\u095a': '\u0917\u093c', '\u095b': '\u091c\u093c', //
  '\u095c': '\u0921\u093c', '\u095d': '\u0922\u093c', '\u095e': '\u092b\u093c', '\u095f': '\u092f\u093c',
  '\u09dc': '\u09a1\u09bc', '\u09dd': '\u09a2\u09bc', '\u09df': '\u09af\u09bc', '\u0a33': '\u0a32\u0a3c',
  '\u0a36': '\u0a38\u0a3c', '\u0a59': '\u0a16\u0a3c', '\u0a5a': '\u0a17\u0a3c', '\u0a5b': '\u0a1c\u0a3c',
  '\u0a5e': '\u0a2b\u0a3c', '\u0b5c': '\u0b21\u0b3c', '\u0b5d': '\u0b22\u0b3c',
};

/// Works out what a bill was for. Null when nothing in [title] is familiar.
///
/// [taught] holds what was chosen by hand before, by [billKey].
BillLook? lookAt(String title, {Map<String, String> taught = const {}}) {
  final key = billKey(title);
  if (taught[key] case final id? when isPicture(id)) return BillLook(id, _home[id]!);

  // Runs of words between things that turn or join, with where each run stands.
  final runs = <(List<String>, double)>[];
  var run = <String>[];
  var place = 1.0;
  final hits = <(_Word, double)>[];
  void close() {
    if (run.isNotEmpty) runs.add((run, place));
    run = [];
  }

  var text = _plain(title);
  for (final (part, written, word) in _words.whole) {
    if (!text.contains(part)) continue;
    text = text.replaceAllMapped(written, (_) {
      hits.add((word, 1.2));
      return ' ; ';
    });
  }
  for (final m in _pieces.allMatches(text)) {
    final w = m[0]!;
    if (emojiPictures[w] case final to?) {
      hits.add((_Word(to, 3, to.startsWith('~') ? _mixes[to.substring(1)]!.$1 : _home[to]!), 1.3));
    } else if (_turns[w] case final less?) {
      // "to" at the start turns nothing.
      if (run.isNotEmpty || runs.isNotEmpty || hits.isNotEmpty) {
        close();
        place = less;
      }
    } else if (_turnsBack.contains(w)) {
      if (run.isNotEmpty) runs.add((run, place * 0.45));
      run = [];
    } else if (_joins.contains(w)) {
      close();
      if (runs.isNotEmpty) place = math.min(place, 0.85);
    } else if (RegExp(r'^\d').hasMatch(w)) {
      // Amounts, dates and counts say nothing, but they don't break a phrase.
    } else if (w.length > 1 || RegExp(r'\p{L}', unicode: true).hasMatch(w)) {
      run.add(w.replaceAll(RegExp("['’]s?\$"), '').replaceAll(RegExp("['’]"), ''));
    } else {
      close();
    }
  }
  close();

  for (final (words, where) in runs) {
    final found = _read(words, taught);
    for (final (i, (word, trust)) in found.indexed) {
      // The last of several is what it is: a "birthday cake" is a cake.
      hits.add((word, trust * where * (i == found.length - 1 ? 1.12 : 1.0)));
    }
  }
  if (hits.isEmpty) return null;

  double worth(_Word w) => const [0.0, 1.0, 5.0, 10.0, 20.0][w.weight];
  final byCategory = <String, double>{};
  for (final (w, t) in hits) {
    byCategory[w.category] = (byCategory[w.category] ?? 0) + worth(w) * t;
  }
  // Whatever stands strongest on its own, helped a little by others of its kind.
  double score((_Word, double) h) => worth(h.$1) * h.$2 + 0.12 * byCategory[h.$1.category]!;
  final ranked = [...hits]..sort((a, b) => score(b).compareTo(score(a)));
  final top = ranked.first.$1;
  final main = _open(top.target);
  return BillLook(
    top.target,
    top.category,
    sure: ranked.any((h) => h.$1.weight > 1),
    also: [
      ...{for (final (w, _) in ranked.skip(1)) ..._open(w.target).where((id) => !main.contains(id))},
    ],
  );
}

/// The known words and phrases in a run, longest first, each with how sure it is.
List<(_Word, double)> _read(List<String> typed, Map<String, String> taught) {
  final out = <(_Word, double)>[];
  // `currnt bill` is only known as a phrase, so its words are put right first.
  final words = typed.length < 2 ? typed : [for (final w in typed) _words.vocabulary.contains(w) ? w : _put(w) ?? w];
  bool changed(int i, int n) {
    for (var k = i; k < i + n; k++) {
      if (words[k] != typed[k]) return true;
    }
    return false;
  }

  for (var i = 0; i < words.length;) {
    var step = 1;
    (_Word, double)? hit;
    for (var n = math.min(_words.longest, words.length - i); n >= 1; n--) {
      final part = words.sublist(i, i + n);
      final spaced = part.join(' ');
      if (taught[spaced] case final id? when isPicture(id)) {
        hit = (_Word(id, 4, _home[id]!), 1);
      } else if (n == 1) {
        final w = part.single;
        final more = w.endsWith('s') ? _words.joined[w.substring(0, w.length - 1)] : null;
        if ((_known(w) ?? _words.joined[w] ?? more) case final k?) hit = (k, changed(i, 1) ? 0.7 : 1);
      } else if ((_known(spaced) ?? _words.all[part.join()]) case final k?) {
        // Two short words that happen to spell another one don't count.
        if (_words.all.containsKey(spaced) || spaced.endsWith('s') || part.join().length >= 5) {
          hit = (k, changed(i, n) ? 0.9 : 1.15);
        }
      }
      if (hit != null) {
        step = n;
        break;
      }
    }
    if (hit == null) {
      final w = words[i];
      if (_halves(w) case (final a, final b, final counts)?) {
        out.add((a, 0.9));
        hit = (b, 0.9 * counts);
      } else {
        // Likely ways to write it first. `earphns` may also stand for more of them.
        for (final v in [w, if (w.length > 4 && w.endsWith('s')) w.substring(0, w.length - 1)]) {
          final few = _latin.hasMatch(v) && RegExp('[aeiou]').allMatches(v.substring(1)).length <= v.length ~/ 6;
          final short = few && v.length >= 4 ? _words.skeletons[_bones(v)] : null;
          if (_stem(v) case final k?) {
            hit = (k, 0.85);
          } else if (_indian.hasMatch(v)) {
            if (_heard(v) case final k?) hit = (k, 0.8);
          } else if (_nearly(v, 1) case final k?) {
            hit = (k, 0.7);
          } else if (short != null) {
            hit = (_words.all[short]!, 0.85);
          } else if (v.length >= 9 && _nearly(v, 2) != null) {
            hit = (_nearly(v, 2)!, 0.6);
          }
          if (hit != null) break;
        }
      }
    }
    if (hit != null) out.add(hit);
    i += step;
  }
  return out;
}

// ---- other scripts ---------------------------------------------------------

final _indian = RegExp('[\u0900-\u0d7f]');

/// Indian scripts have their letters in the same order in Unicode, 128 to a
/// script, so one table reads nine of them. Consonants end in the `a` they carry.
const _letters = {
  0x05: 'a', 0x06: 'aa', 0x07: 'i', 0x08: 'i', 0x09: 'u', 0x0a: 'u', 0x0b: 'ri', 0x0e: 'e', 0x0f: 'e', 0x10: 'ai', //
  0x0d: 'e', 0x11: 'o', 0x12: 'o', 0x13: 'o', 0x14: 'au', 0x15: 'ka', 0x16: 'kha', 0x17: 'ga', 0x18: 'gha', 0x19: 'na',
  0x1a: 'cha', 0x1b: 'cha', 0x1c: 'ja', 0x1d: 'jha', 0x1e: 'na', 0x1f: 'ta', 0x20: 'tha', 0x21: 'da', 0x22: 'dha',
  0x23: 'na', 0x24: 'ta', 0x25: 'tha', 0x26: 'da', 0x27: 'dha', 0x28: 'na', 0x29: 'na', 0x2a: 'pa', 0x2b: 'pha',
  0x2c: 'ba', 0x2d: 'bha', 0x2e: 'ma', 0x2f: 'ya', 0x30: 'ra', 0x31: 'ra', 0x32: 'la', 0x33: 'la', 0x34: 'la',
  0x35: 'va', 0x36: 'sha', 0x37: 'sha', 0x38: 'sa', 0x39: 'ha',
  // Signs that take the place of that `a`, then the ones that come after it.
  0x3e: '-aa', 0x3f: '-i', 0x40: '-i', 0x41: '-u', 0x42: '-u', 0x43: '-ri', 0x45: '-e', 0x46: '-e', 0x47: '-e',
  0x4e: 't', 0x48: '-ai', 0x49: '-o', 0x4a: '-o', 0x4b: '-o', 0x4c: '-au', 0x4d: '-', 0x01: 'n', 0x02: 'n', 0x70: 'n',
};

/// `पिज़्ज़ा` as `pizzaa`.
String _spelled(String w) {
  var out = '';
  for (final r in w.runes) {
    if (r & 0x7f == 0x3c) {
      // A dot below: the only one that matters makes a `z`.
      if (out.endsWith('ja')) out = '${out.substring(0, out.length - 2)}za';
      continue;
    }
    final l = _letters[r & 0x7f] ?? '';
    // The dot above sounds like the letter after it: plumber, lamp.
    if (out.endsWith('n') && RegExp('^[pbm]').hasMatch(l)) out = '${out.substring(0, out.length - 1)}m';
    out = l.startsWith('-') ? (out.endsWith('a') ? out.substring(0, out.length - 1) : out) + l.substring(1) : out + l;
  }
  // The last one is hardly ever said.
  return out.endsWith('a') && !out.endsWith('aa') ? out.substring(0, out.length - 1) : out;
}

/// Letters that sound alike, and one way to write them. `C` is the sound in chai.
final _sounds = [
  for (final p
      in 'aai:i ght:t tion:san ch:C ck:k ph:f sh:s kh:k gh:g th:t dh:d bh:b jh:j c:k x:ks q:k w:v '
              'ee:i oo:u aa:a ui:u ea:i ie:i ai:e ay:e au:o ou:o y:i'
          .split(' '))
    (p.split(':').first, p.split(':').last),
];

/// A word by its sound, however it is spelled: `cake` and `kek` are nearly the same.
String _sound(String w) {
  var s = w.replaceAllMapped(RegExp('c([eiy])'), (m) => 's${m[1]}');
  // An e at the end is silent: cake, bottle.
  if (s.length > 3 && RegExp('[aeiouy].*[^aeiouy]e\$').hasMatch(s)) s = s.substring(0, s.length - 1);
  for (final (from, to) in _sounds) {
    s = s.replaceAll(from, to);
  }
  return s.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
}

final _vowels = RegExp('[aeiou]+');
String _consonants(String sound) => sound.replaceAll(_vowels, '');

/// Vowels people hear for one another.
const _close = {'ae', 'ea', 'au', 'ua', 'ao', 'oa', 'ei', 'ie', 'ou', 'uo'};

/// How far two words with the same consonants are apart, vowel by vowel. One in
/// the middle that is nearly right, or that nobody says, counts half. A different
/// end counts more, or Kavita would be a cavity.
double _offKey(String a, String b) {
  final x = a.split(RegExp('[^aeiou]')), y = b.split(RegExp('[^aeiou]'));
  var off = 0.0;
  for (final (i, v) in x.indexed) {
    if (v == y[i]) continue;
    final both = '$v${y[i]}', longer = v.isNotEmpty && y[i].isNotEmpty && (v.startsWith(y[i]) || y[i].startsWith(v));
    // In a short word only an e for an a is near enough: cake, but not room for Ram.
    final near = x.length < 4 ? both == 'ae' || both == 'ea' || longer : longer || _close.contains(both);
    if (i == x.length - 1) {
      off += 1.5;
    } else {
      off += near || i > 0 && (both == 'a' || both == 'e') ? 0.5 : 1;
    }
  }
  return off;
}

/// The word that sounds like [w], which is written in another script. English
/// words are written the way they sound there: `केक`, `ஆட்டோ`, `బర్గర్`.
_Word? _heard(String w) {
  final spelled = _spelled(w);
  _Word? best;
  var least = double.infinity;
  // Most scripts have no z of their own, and many words end in an s for more.
  for (final (i, t) in {
    spelled,
    spelled.replaceAll('j', 'z'),
    spelled.replaceAll('z', 's'),
    if (RegExp(r'[sjz]$').hasMatch(spelled)) spelled.substring(0, spelled.length - 1),
  }.indexed) {
    final sound = _sound(t), bones = _consonants(sound);
    if (sound.length < 3 || bones.isEmpty) continue;
    // Few consonants fit many words, so then the vowels have to be right.
    final most = (bones.length - 1) * 0.5;
    for (final (other, word) in _words.bySound[bones] ?? const <(String, _Word)>[]) {
      final off = _offKey(sound, other) + (i == 0 ? 0 : 0.1);
      if (off <= most + 0.1 && off < least) (best, least) = (word, off);
    }
  }
  return best;
}

int _spread(String seed) => seed.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7fffffff);

/// One of [options], a different one for each [seed], and none of [avoid] if
/// there's another.
String oneOf(List<String> options, String seed, {Iterable<String> avoid = const []}) {
  final fresh = options.where((o) => !avoid.contains(o)).toList();
  final from = fresh.isEmpty ? options : fresh;
  return from[_spread(seed) % from.length];
}

/// The picture for a bill that has none saved with it. The category someone
/// chose decides; the words only make it more exact. [seed] is the bill's ID, so
/// two dinners don't look the same.
String billPicture(String title, String category, {String seed = ''}) {
  if (_worked.length > 600) _worked.clear();
  return _worked['$category|$seed|$title'] ??= _workOut(title, category, seed);
}

/// Lists ask for the same bills again and again while they scroll.
final _worked = <String, String>{};

String _workOut(String title, String category, String seed) {
  final look = lookAt(title);
  final known = picturesByCategory.containsKey(category) && category != 'other';
  if (look != null && (!known || look.category == category)) return oneOf(look.pictures, seed);
  return known ? oneOf(usualPictures(category), seed) : 'other';
}

/// What a category looks like when nothing more is known.
List<String> usualPictures(String category) =>
    _mixes.values.where((m) => m.$1 == category).firstOrNull?.$2 ?? [categoryPicture(category)];

/// Pictures for a search box: whatever [query] seems to mean, then those whose
/// words start with it.
List<String> findPictures(String query) {
  final q = billKey(query);
  if (q.isEmpty) return const [];
  final look = lookAt(query);
  final out = <String>{if (look != null) ...look.pictures, ...?look?.also};
  for (final MapEntry(:key, value: w) in _words.all.entries) {
    if (w.weight > 1 && key.startsWith(q)) {
      out.addAll(_open(w.target));
    }
    if (out.length > 60) break;
  }
  out.addAll(_home.keys.where((id) => id.startsWith(q)));
  return out.toList();
}

// ---- covers ----------------------------------------------------------------

Set<String> _namesIn(String text) => text.toLowerCase().split(RegExp('[^a-z]+')).toSet();

/// Photos that come with the app, in the order they're offered.
const covers = [
  'beach', 'hills', 'lake', 'city', 'canyon', 'snow', 'flat', 'sofa', 'coffee', 'dinner', 'balloons', //
  'confetti', 'turf',
];

const _places = <(String, Set<String>)>[
  ('beach', {'goa', 'beach', 'island', 'maldives', 'bali', 'gokarna', 'pondicherry', 'phuket', 'andaman', 'varkala'}),
  ('snow', {'ladakh', 'leh', 'himachal', 'manali', 'spiti', 'gulmarg', 'auli', 'nepal', 'everest', 'snow'}),
  ('hills', {'hills', 'ooty', 'munnar', 'coorg', 'shimla', 'mussoorie', 'darjeeling', 'trek', 'trekking', 'hike'}),
  ('lake', {'lake', 'kerala', 'alleppey', 'kashmir', 'srinagar', 'nainital', 'boat', 'river', 'rishikesh'}),
  ('canyon', {'road', 'roadtrip', 'drive', 'rajasthan', 'jaisalmer', 'desert', 'hampi', 'ride'}),
  (
    'city',
    {
      'dubai', 'mumbai', 'delhi', 'bangalore', 'bengaluru', 'hyderabad', 'chennai', 'pune', 'kolkata', 'singapore', //
      'bangkok', 'london', 'paris', 'tokyo', 'york', 'city', 'office',
    },
  ),
  ('turf', {'football', 'cricket', 'turf', 'badminton', 'sports', 'match', 'team'}),
  ('dinner', {'dinner', 'lunch', 'food', 'foodies', 'restaurant'}),
  ('coffee', {'coffee', 'cafe', 'chai'}),
  ('balloons', {'birthday', 'bday', 'anniversary', 'baby', 'shower'}),
  ('confetti', {'party', 'wedding', 'concert', 'festival', 'farewell'}),
];

/// The cover a group starts with, until someone picks another. [kind] is a
/// `GroupKind` name, and [id] makes two groups of the same kind look different.
String usualCover(String name, String kind, String id) {
  final words = _namesIn(name);
  for (final (cover, places) in _places) {
    if (words.any(places.contains)) return cover;
  }
  final set = switch (kind) {
    'trip' => const ['beach', 'hills', 'lake', 'canyon', 'city', 'snow'],
    'home' => const ['flat', 'sofa'],
    'couple' => const ['coffee', 'lake'],
    'event' => const ['balloons', 'confetti'],
    _ => const ['dinner', 'coffee', 'hills', 'turf'],
  };
  return set[id.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7fffffff) % set.length];
}
