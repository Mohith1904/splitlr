/// Turns "dinner 1200 with Ravi and Priya" into a filled-in form.
///
/// There is no AI model behind this. It works by elimination: find the amount,
/// the date, the group and the names it already knows, look for a few fixed
/// phrases ("paid by", "lent", "paid me back"), and whatever words are left
/// over become the description. The result is always shown for checking before
/// anything is saved.
library;

import 'categories.dart';
import 'dates.dart';
import 'money.dart';
import 'pictures.dart';
import 'split.dart';

enum QuickKind { personal, expense, lent, borrowed, gotBack, paidBack }

class QuickPerson {
  const QuickPerson(this.id, this.name);
  final String id;
  final String name;
}

class QuickGroup {
  const QuickGroup(this.id, this.name, [this.memberIds = const {}]);
  final String id;
  final String name;
  final Set<String> memberIds;
}

/// Someone in the sentence: either a person the app knows or a new name.
class QuickName {
  const QuickName(this.name, [this.id]);
  final String name;
  final String? id;

  bool get isNew => id == null;

  @override
  bool operator ==(Object other) =>
      other is QuickName && (id ?? name.toLowerCase()) == (other.id ?? other.name.toLowerCase());

  @override
  int get hashCode => (id ?? name.toLowerCase()).hashCode;

  @override
  String toString() => isNew ? '$name?' : name;
}

class QuickAdd {
  const QuickAdd({
    required this.kind,
    required this.amount,
    required this.currency,
    required this.title,
    required this.people,
    required this.payer,
    required this.includeMe,
    required this.mode,
    required this.shares,
    required this.myShare,
    required this.date,
    required this.category,
    required this.group,
  });

  final QuickKind kind;
  final int? amount;
  final String currency;
  final String title;

  /// Everyone named besides you.
  final List<QuickName> people;

  /// Who paid. Null means you did.
  final QuickName? payer;

  /// False for "paid 500 for Ravi", where you had none of it yourself.
  final bool includeMe;

  final SplitMode mode;

  /// For exact splits (minor units) and percentages, by person.
  final Map<QuickName, num> shares;
  final num? myShare;

  final DateTime? date;
  final Category? category;
  final QuickGroup? group;

  bool get isPrivate => kind.index >= QuickKind.lent.index;
}

class _Token {
  _Token(this.text, this.start) : lower = text.toLowerCase();
  final String text;
  final String lower;
  final int start;

  /// What this token turned out to be: `name`, `amount`, `date`, `group`,
  /// `phrase`, or null while it is still unexplained.
  String? role;
  QuickName? who;
  int? minor;
}

final _tokenPattern = RegExp(
  r'''\d{1,2}[/-]\d{1,2}[/-]\d{2,4}|\d{1,3}\s?[/:-]\s?\d{1,3}(?![\d.,])|(?:(?:₹|rs\.?|inr|usd|eur|gbp|aed|sgd|thb|[$€£])\s?)?\d[\d,]*(?:\.\d+)?\s?(?:k|lakhs?|lacs?|crores?|cr|l|rs|inr|usd|eur|gbp|aed|sgd|thb)?(?![\p{L}\d])(?:\s?/-)?|[\p{L}][\p{L}\p{M}]*(?:['’][\p{L}]+)?|[&,+#@%]''',
  unicode: true,
  caseSensitive: false,
);

const _currencyWords = {
  '₹': 'INR', 'rs': 'INR', 'inr': 'INR', 'rupees': 'INR', 'rupee': 'INR', 'bucks': 'INR', //
  r'$': 'USD', 'usd': 'USD', 'dollars': 'USD', 'dollar': 'USD',
  '€': 'EUR', 'eur': 'EUR', 'euros': 'EUR', 'euro': 'EUR',
  '£': 'GBP', 'gbp': 'GBP', 'pounds': 'GBP', 'pound': 'GBP',
  'aed': 'AED', 'dirhams': 'AED', 'dirham': 'AED', 'sgd': 'SGD', 'thb': 'THB', 'baht': 'THB',
};

/// Words that hold a sentence together but don't describe the expense.
const _filler = {
  'with', 'and', 'for', 'on', 'at', 'in', 'to', 'of', 'the', 'a', 'an', 'by', 'from', 'between', //
  'among', 'split', 'splitting', 'equally', 'evenly', 'equal', 'spent', 'spend', 'paid', 'pay',
  'add', 'i', 'me', 'my', 'we', 'us', 'our', 'was', 'is', 'it', 'that', 'cost', 'costs', 'total',
  'each', 'everyone', 'all', 'back', 'gave', 'got', 'lent', 'borrowed', 'returned', 'owes', 'owe',
  'myself', 'just', 'also', '&', ',', '+', '#', '@', '%', 'loan', 'loaned', 'udhar', 'udhaar', 'only',
};

/// A new name can't be one of these even when it follows "with".
final _notNames = {
  ..._filler,
  ..._currencyWords.keys,
  'today', 'yesterday', 'last', 'this', 'friends', 'family', 'office', 'team', 'flatmates', 'k', //
  for (final d in weekdays) d.toLowerCase(),
};

QuickAdd? parseQuickAdd(
  String input, {
  List<QuickPerson> people = const [],
  List<QuickGroup> groups = const [],
  String currency = 'INR',
  DateTime? now,

  /// Current private balance by person ID (positive: they owe you). Settles
  /// what "paid Ravi 500" means: repaying him, or lending to him.
  Map<String, int> balances = const {},
}) {
  final text = input.trim();
  if (text.isEmpty) return null;
  final t0 = dayOf(now ?? timeNow());
  final tokens = [for (final m in _tokenPattern.allMatches(text)) _Token(m[0]!.trim(), m.start)];
  if (tokens.isEmpty) return null;

  final group = _takeGroup(tokens, groups);
  final date = _takeDate(tokens, t0);
  final ratio = _takeRatio(tokens);
  _takeKnownNames(tokens, people, group);
  _takeNewNames(tokens);
  final money = _takeAmounts(tokens, currency);

  // Reduce the sentence to a skeleton such as "NAME paid me back NUM".
  final skeleton = tokens
      .where((t) => t.role != 'date' && t.role != 'group')
      .map((t) => t.role == 'name' ? 'NAME' : (t.role == 'amount' ? 'NUM' : t.lower))
      .join(' ');
  final names = <QuickName>[];
  for (final t in tokens) {
    if (t.who != null && !names.contains(t.who)) names.add(t.who!);
  }

  var kind = _kindOf(skeleton, names, balances);
  if (kind == null) {
    kind = names.isEmpty && group == null ? QuickKind.personal : QuickKind.expense;
  } else if (group != null) {
    kind = QuickKind.expense; // a named group always means a shared expense
  }

  final payer = kind == QuickKind.expense ? _payerOf(tokens) : null;
  final forOnly = kind == QuickKind.expense && _isForOthersOnly(tokens);

  // "dinner 1200 ravi 300 priya 500": amounts right after names are shares.
  final shares = <QuickName, num>{};
  num? myShare;
  var mode = SplitMode.equal;
  if (kind == QuickKind.expense && money.total != null) {
    if (ratio != null && names.length == 1) {
      mode = SplitMode.percent;
      myShare = ratio.$1;
      shares[names.first] = ratio.$2;
    } else if (money.byName.isNotEmpty) {
      mode = SplitMode.exact;
      shares.addAll(money.byName);
      final rest = money.total! - money.byName.values.fold<int>(0, (a, b) => a + b);
      final missing = names.where((n) => !shares.containsKey(n)).toList();
      if (missing.isEmpty) {
        if (!forOnly) myShare = rest < 0 ? 0 : rest;
      } else {
        final part = allocate(rest < 0 ? 0 : rest, {
          for (var i = 0; i < missing.length; i++) '$i': 1,
          if (!forOnly) 'me': 1,
        });
        for (var i = 0; i < missing.length; i++) {
          shares[missing[i]] = part['$i'] ?? 0;
        }
        if (!forOnly) myShare = part['me'];
      }
    }
  }

  final title = _titleFrom(text, tokens);
  return QuickAdd(
    kind: kind,
    amount: money.total,
    currency: money.currency,
    title: title,
    people: names,
    payer: payer,
    includeMe: !forOnly,
    mode: mode,
    shares: shares,
    myShare: myShare,
    date: date,
    category: switch (lookAt(title)) {
      final look? => Category.of(look.category),
      null => null,
    },
    group: group,
  );
}

// ---- pieces ---------------------------------------------------------------

/// Marks a run of tokens that spells one of [options], longest first.
T? _takePhrase<T>(List<_Token> tokens, Map<String, T> options, String role) {
  final keys = options.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final key in keys) {
    final words = key.toLowerCase().split(RegExp(r'\s+'));
    for (var i = 0; i + words.length <= tokens.length; i++) {
      var hit = true;
      for (var j = 0; j < words.length; j++) {
        if (tokens[i + j].role != null || tokens[i + j].lower != words[j]) {
          hit = false;
          break;
        }
      }
      if (!hit) continue;
      for (var j = 0; j < words.length; j++) {
        tokens[i + j].role = role;
      }
      if (i > 0 && {'in', 'for', '#', '@', 'to', 'on'}.contains(tokens[i - 1].lower)) {
        tokens[i - 1].role = role;
      }
      return options[key];
    }
  }
  return null;
}

QuickGroup? _takeGroup(List<_Token> tokens, List<QuickGroup> groups) {
  final options = <String, QuickGroup>{};
  for (final g in groups) {
    final words = _tokenPattern.allMatches(g.name).map((m) => m[0]!.toLowerCase()).toList();
    if (words.isEmpty) continue;
    options.putIfAbsent(words.join(' '), () => g);
  }
  final full = _takePhrase(tokens, options, 'group');
  if (full != null) return full;
  // "in goa" for a group called "Goa trip", as long as only one group fits.
  for (var i = 1; i < tokens.length; i++) {
    if (!{'in', '#', '@', 'for'}.contains(tokens[i - 1].lower) || tokens[i].lower.length < 3) continue;
    final hits = groups
        .where((g) => g.name.toLowerCase().split(RegExp(r'[^\p{L}\d]+', unicode: true)).contains(tokens[i].lower))
        .toList();
    if (hits.length == 1) {
      tokens[i].role = 'group';
      tokens[i - 1].role = 'group';
      return hits.first;
    }
  }
  return null;
}

DateTime? _takeDate(List<_Token> tokens, DateTime today) {
  void mark(int from, int to) {
    for (var i = from; i <= to; i++) {
      tokens[i].role = 'date';
    }
    if (from > 0 && tokens[from - 1].lower == 'on') tokens[from - 1].role = 'date';
  }

  DateTime? safe(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > DateTime(y, m + 1, 0).day) return null;
    return DateTime(y, m, d);
  }

  /// Expenses are in the past, so "28 dec" said on 3 Jan is last year.
  DateTime past(DateTime d) => d.isAfter(addDays(today, 7)) ? DateTime(d.year - 1, d.month, d.day) : d;

  for (var i = 0; i < tokens.length; i++) {
    final w = tokens[i].lower;
    if (tokens[i].role != null) continue;
    if (w == 'today') {
      mark(i, i);
      return today;
    }
    if (w == 'yesterday') {
      if (i >= 2 && tokens[i - 1].lower == 'before' && tokens[i - 2].lower == 'day') {
        mark(i >= 3 && tokens[i - 3].lower == 'the' ? i - 3 : i - 2, i);
        return addDays(today, -2);
      }
      mark(i, i);
      return addDays(today, -1);
    }
    if (w == 'ago' && i >= 2) {
      final n = int.tryParse(tokens[i - 2].text);
      final unit = tokens[i - 1].lower;
      if (n != null && n < 1000) {
        final d = switch (unit) {
          'day' || 'days' => addDays(today, -n),
          'week' || 'weeks' => addDays(today, -7 * n),
          'month' || 'months' => addMonths(today, -n),
          _ => null,
        };
        if (d != null) {
          mark(i - 2, i);
          return d;
        }
      }
    }
    if (w.length >= 3) {
      final dow = weekdays.indexWhere(
        (d) => d.toLowerCase() == w || (w.length <= 5 && w.length >= 3 && d.toLowerCase().startsWith(w)),
      );
      // "sun" and "mon" alone are fine; "wed" is too, but "sat" in "sat down"
      // isn't worth worrying about in an expense.
      if (dow >= 0) {
        var back = (today.weekday - 1 - dow) % 7;
        if (back < 0) back += 7;
        final last = i > 0 && tokens[i - 1].lower == 'last';
        if (last && back == 0) back = 7;
        mark(last ? i - 1 : i, i);
        return addDays(today, -back);
      }
      final mon = months.indexWhere((m) => w == m.toLowerCase());
      final full = mon >= 0 ? mon : monthNames.indexWhere((m) => w == m.toLowerCase());
      if (full >= 0) {
        for (final j in [i - 1, i + 1]) {
          if (j < 0 || j >= tokens.length || tokens[j].role != null) continue;
          final day = int.tryParse(tokens[j].text);
          final d = day == null ? null : safe(today.year, full + 1, day);
          if (d != null) {
            mark(j < i ? j : i, j < i ? i : j);
            return past(d);
          }
        }
      }
    }
    final long = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})$').firstMatch(w);
    if (long != null) {
      var y = int.parse(long[3]!);
      if (y < 100) y += 2000;
      final d = safe(y, int.parse(long[2]!), int.parse(long[1]!));
      if (d != null) {
        mark(i, i);
        return d;
      }
    }
    final short = RegExp(r'^(\d{1,2})\s?[/-]\s?(\d{1,2})$').firstMatch(w);
    if (short != null) {
      final a = int.parse(short[1]!), b = int.parse(short[2]!);
      final d = a + b == 100 ? null : safe(today.year, b, a);
      if (d != null) {
        mark(i, i);
        return past(d);
      }
    }
  }
  return null;
}

(int, int)? _takeRatio(List<_Token> tokens) {
  for (final t in tokens) {
    final m = RegExp(r'^(\d{1,3})\s?[/:-]\s?(\d{1,3})$').firstMatch(t.lower);
    if (m == null || t.role != null) continue;
    final a = int.parse(m[1]!), b = int.parse(m[2]!);
    if (a + b == 100) {
      t.role = 'phrase';
      return (a, b);
    }
  }
  return null;
}

void _takeKnownNames(List<_Token> tokens, List<QuickPerson> people, QuickGroup? group) {
  // Full names first, then unambiguous parts. Members of the named group win
  // when two people share a first name; otherwise the earlier one in the list,
  // which callers sort by most recently used.
  final ordered = [
    if (group != null) ...people.where((p) => group.memberIds.contains(p.id)),
    if (group != null) ...people.where((p) => !group.memberIds.contains(p.id)) else ...people,
  ];
  final byName = <String, QuickPerson>{};
  for (final p in ordered) {
    byName.putIfAbsent(p.name.toLowerCase().trim(), () => p);
  }
  for (final p in ordered) {
    final first = p.name.toLowerCase().trim().split(RegExp(r'\s+')).first;
    if (first.length >= 2) byName.putIfAbsent(first, () => p);
  }
  final keys = byName.keys.where((k) => k.isNotEmpty).toList()
    ..sort((a, b) => b.split(' ').length.compareTo(a.split(' ').length));

  for (var i = 0; i < tokens.length; i++) {
    if (tokens[i].role != null) continue;
    for (final key in keys) {
      final words = key.split(RegExp(r'\s+'));
      if (i + words.length > tokens.length) continue;
      var hit = true;
      for (var j = 0; j < words.length && hit; j++) {
        final t = tokens[i + j];
        if (t.role != null || !_sameWord(t.lower, words[j], loose: words.length == 1)) hit = false;
      }
      if (!hit) continue;
      final p = byName[key]!;
      for (var j = 0; j < words.length; j++) {
        tokens[i + j].role = j == 0 ? 'name' : 'phrase';
      }
      tokens[i].who = QuickName(p.name, p.id);
      break;
    }
  }
}

bool _sameWord(String typed, String name, {required bool loose}) {
  final t = typed.replaceFirst(RegExp(r"['’]s$"), '');
  if (t == name) return true;
  // Forgive one slip in longer names: "Pryia" for "Priya". Never for ordinary
  // words, or "paid" could turn into someone called "Said".
  if (!loose || t.length < 5 || name.length < 5 || _notNames.contains(t) || isBillWord(t)) return false;
  return t[0] == name[0] && _oneSlip(t, name);
}

bool _oneSlip(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  var x = a.length, y = b.length;
  while (x > i && y > i && a[x - 1] == b[y - 1]) {
    x--;
    y--;
  }
  final da = x - i, db = y - i;
  if (da <= 1 && db <= 1) return true;
  return da == 2 && db == 2 && a[i] == b[i + 1] && a[i + 1] == b[i]; // swapped letters
}

/// Picks up names the app hasn't seen, but only where the sentence clearly
/// wants a person: after "with", in a list next to a known name, after "paid
/// by", or either side of lending words.
void _takeNewNames(List<_Token> tokens) {
  bool free(int i) =>
      i >= 0 &&
      i < tokens.length &&
      tokens[i].role == null &&
      RegExp(r'^\p{L}', unicode: true).hasMatch(tokens[i].text) &&
      tokens[i].text.length > 1 &&
      !_notNames.contains(tokens[i].lower) &&
      !isBillWord(tokens[i].lower);
  bool capital(int i) => tokens[i].text[0] != tokens[i].text[0].toLowerCase();

  void take(int i) {
    var name = tokens[i].text.replaceFirst(RegExp(r"['’]s$"), '');
    tokens[i].role = 'name';
    // "Ravi Kumar": a second capitalised word belongs to the same person.
    if (capital(i) && free(i + 1) && capital(i + 1)) {
      name = '$name ${tokens[i + 1].text}';
      tokens[i + 1].role = 'phrase';
    }
    tokens[i].who = QuickName('${name[0].toUpperCase()}${name.substring(1)}');
  }

  const joins = {'and', '&', ',', '+'};
  String at(int i) => i >= 0 && i < tokens.length ? tokens[i].lower : '';

  for (var i = 0; i < tokens.length; i++) {
    if (!free(i)) continue;
    final before = at(i - 1);
    final after = at(i + 1);
    final afterPerson =
        joins.contains(before) &&
        i >= 2 &&
        (tokens[i - 2].role == 'name' || tokens[i - 2].role == 'phrase' || {'me', 'i', 'myself'}.contains(at(i - 2)));
    final wanted =
        before == 'with' ||
        afterPerson ||
        (before == 'by' && at(i - 2) == 'paid') ||
        // "lent Ravi", "gave 500 to Ravi", "borrowed 200 from Ravi"
        ({'lent', 'loaned', 'repaid', 'owe'}.contains(before)) ||
        ({'gave', 'paid'}.contains(before) && capital(i)) ||
        ({'to', 'from'}.contains(before) &&
            tokens.any(
              (t) => {
                'lent',
                'gave',
                'loaned',
                'borrowed',
                'returned',
                'got',
                'received',
                'took',
                'loan',
                'udhar',
                'udhaar',
                'paid',
              }.contains(t.lower),
            )) ||
        // "Ravi borrowed", "Ravi owes me", "Ravi paid", "Ravi returned"
        ({'borrowed', 'owes', 'returned', 'repaid'}.contains(after)) ||
        ({'paid', 'gave', 'lent', 'took'}.contains(after) && capital(i));
    if (wanted) take(i);
  }
}

class _Money {
  _Money(this.total, this.currency, this.byName);
  final int? total;
  final String currency;
  final Map<QuickName, int> byName;
}

_Money _takeAmounts(List<_Token> tokens, String fallback) {
  final found = <({int index, double value, String? currency})>[];
  for (var i = 0; i < tokens.length; i++) {
    final t = tokens[i];
    if (t.role != null) continue;
    final m = RegExp(
      r'^(₹|rs\.?|inr|usd|eur|gbp|aed|sgd|thb|[$€£])?\s?(\d[\d,]*(?:\.\d+)?)\s?(k|lakhs?|lacs?|crores?|cr|l|rs|inr|usd|eur|gbp|aed|sgd|thb)?(?:\s?/-)?$',
      caseSensitive: false,
    ).firstMatch(t.lower);
    if (m == null) continue;
    var v = double.tryParse(m[2]!.replaceAll(',', ''));
    if (v == null) continue;
    final suffix = m[3] ?? '';
    if (suffix == 'k') v *= 1000;
    if (suffix.startsWith('l')) v *= 100000; // lakh
    if (suffix.startsWith('cr')) v *= 10000000;
    var code = _currencyWords[(m[1] ?? suffix).replaceAll('.', '')];
    if (code == null && i + 1 < tokens.length && tokens[i + 1].role == null) {
      code = _currencyWords[tokens[i + 1].lower];
      if (code != null) tokens[i + 1].role = 'phrase';
    }
    if (code == null && i > 0 && tokens[i - 1].role == null) {
      code = _currencyWords[tokens[i - 1].lower];
      if (code != null) tokens[i - 1].role = 'phrase';
    }
    found.add((index: i, value: v, currency: code));
  }
  if (found.isEmpty) return _Money(null, fallback, const {});

  final code = found.map((f) => f.currency).nonNulls.firstOrNull ?? fallback;
  int minor(double v) => (v * Currency.of(code).unit).round();

  // With several numbers, one that has a currency mark is the total, then the
  // largest. "2 coffees 300" should read 300, not 2.
  final afterName = found.where((f) => f.index > 0 && tokens[f.index - 1].role == 'name').toList();
  final loose = found.where((f) => !afterName.contains(f)).toList();
  final pool = loose.isNotEmpty ? loose : found;
  final total = pool.reduce((a, b) {
    if ((a.currency != null) != (b.currency != null)) return a.currency != null ? a : b;
    return b.value > a.value ? b : a;
  });
  tokens[total.index].role = 'amount';

  final byName = <QuickName, int>{};
  if (loose.isNotEmpty) {
    for (final f in afterName) {
      tokens[f.index].role = 'amount';
      byName[tokens[f.index - 1].who!] = minor(f.value);
    }
  } else {
    for (final f in found) {
      tokens[f.index].role = 'amount';
    }
  }
  return _Money(minor(total.value), code, byName);
}

QuickKind? _kindOf(String s, List<QuickName> names, Map<String, int> balances) {
  bool has(String p) => RegExp('(?:^| )(?:$p)(?: |\$)').hasMatch(s);
  // Which way "gave", "paid" and "got" point depends on who already owes whom.
  final balance = names.length == 1 ? (balances[names.first.id] ?? 0) : 0;

  if (has('NAME owes(?: me)?') || has('NAME (?:borrowed|took)')) return QuickKind.lent;
  if (has('i owe') || has('owe NAME') || has('NAME (?:lent|loaned) me')) return QuickKind.borrowed;
  if (has('NAME (?:paid|gave|sent|returned|transferred)(?: me)?(?: NUM)? back') ||
      has('NAME (?:returned|repaid|cleared|settled)') ||
      has('NAME paid me') ||
      has('(?:got|received)(?: back)? NUM(?: back)? from NAME') ||
      has('got back')) {
    // "got 500 from Ravi" when he owes nothing means he lent it to me.
    if (has('got NUM from NAME') && balance <= 0) return QuickKind.borrowed;
    return QuickKind.gotBack;
  }
  if (has('NAME gave(?: me)?')) return balance > 0 ? QuickKind.gotBack : QuickKind.borrowed;
  if (has('(?:paid|gave|sent) NAME(?: NUM)? back') ||
      has('(?:paid|gave|sent) back') ||
      has('repaid') ||
      has('returned(?: NUM)?(?: to)? NAME') ||
      has('returned NUM to NAME')) {
    return QuickKind.paidBack;
  }
  if (has('borrowed|took NUM from NAME')) return QuickKind.borrowed;
  if (has('lent|loaned|udhar|udhaar') || has('loan to')) return QuickKind.lent;
  if (has('(?:gave|sent|transferred)(?: NUM)?(?: to)? NAME')) {
    return balance < 0 ? QuickKind.paidBack : QuickKind.lent;
  }
  if (has('paid NAME') || has('paid NUM to NAME')) {
    return balance < 0 ? QuickKind.paidBack : QuickKind.lent;
  }
  return null;
}

QuickName? _payerOf(List<_Token> tokens) {
  for (var i = 0; i < tokens.length; i++) {
    final t = tokens[i];
    if (t.who == null) continue;
    var next = i + 1;
    while (next < tokens.length && tokens[next].role == 'phrase') {
      next++;
    }
    if (next < tokens.length && tokens[next].lower == 'paid') return t.who;
    if (i > 0 && tokens[i - 1].lower == 'by') return t.who;
  }
  return null;
}

/// "paid 500 for Ravi": he owes all of it. "for me and Ravi" doesn't count.
bool _isForOthersOnly(List<_Token> tokens) {
  for (var i = 1; i < tokens.length; i++) {
    if (tokens[i].role == 'name' && tokens[i - 1].lower == 'for') {
      return !tokens.any((t) => t.role == null && {'me', 'myself', 'us'}.contains(t.lower));
    }
  }
  return false;
}

String _titleFrom(String text, List<_Token> tokens) {
  // Keep joining words only when they sit between two describing words, so
  // "lunch at Truffles with Ravi" gives "Lunch at Truffles".
  final kept = <_Token>[];
  for (var i = 0; i < tokens.length; i++) {
    final t = tokens[i];
    if (t.role != null) continue;
    if (!_filler.contains(t.lower)) {
      kept.add(t);
      continue;
    }
    final prev = i > 0 && tokens[i - 1].role == null && !_filler.contains(tokens[i - 1].lower);
    final next = i + 1 < tokens.length && tokens[i + 1].role == null && !_filler.contains(tokens[i + 1].lower);
    if (prev && next && {'at', 'and', 'to', 'for', 'of', 'in', 'from', 'the', 'on', '&'}.contains(t.lower)) {
      kept.add(t);
    }
  }
  final title = kept.map((t) => t.text).join(' ').trim();
  if (title.isEmpty) return '';
  return '${title[0].toUpperCase()}${title.substring(1)}';
}
