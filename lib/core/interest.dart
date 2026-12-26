/// Interest that starts after a free time, like on a credit card.
///
/// A bill can be free until a day and cost something after it. In a group the
/// interest stands next to what someone owes and never goes into the balance by
/// itself: a balance only moves when a person writes something down. It is paid
/// together with the bills, or let go.
library;

import 'dart:math' as math;

import 'balances.dart';
import 'dates.dart';
import 'money.dart';

/// What something costs once its free time is over.
class Terms {
  const Terms({required this.freeUntil, required this.rate, this.monthly = true, this.later = const {}});

  /// The last day without interest.
  final DateTime freeUntil;

  /// A later one for whoever was put into the bill afterwards. Nobody pays for
  /// days on which they couldn't know.
  final Map<String, DateTime> later;

  /// Percent a month or a year, on what is still open. Never on interest.
  final double rate;
  final bool monthly;

  /// The most that can be asked, so that a slip of the finger isn't expensive.
  /// Your own notes may say more: that is between you and whoever it was.
  static double most({required bool monthly, bool private = false}) => switch ((monthly, private)) {
    (true, false) => 5,
    (false, false) => 60,
    (true, true) => 10,
    (false, true) => 100,
  };

  Map<String, Object?> toMap() => {
    'freeUntil': dayKey(freeUntil),
    'rate': rate,
    'per': monthly ? 'month' : 'year',
    if (later.isNotEmpty) 'later': later.map((who, day) => MapEntry(who, dayKey(day))),
  };

  static Terms? from(Object? v, {bool private = false}) {
    if (v is! Map || v['freeUntil'] is! String) return null;
    final monthly = v['per'] != 'year';
    final rate = readRate(v['rate'], monthly: monthly, private: private);
    if (rate == null) return null;
    return Terms(
      freeUntil: parseDay(v['freeUntil']),
      rate: rate,
      monthly: monthly,
      later: {
        if (v['later'] case final Map m)
          for (final e in m.entries)
            if (e.value case final String day) '${e.key}': parseDay(day),
      },
    );
  }

  /// `2% a month`
  String get rateText => rateWords(rate, monthly: monthly);

  /// The rate for a whole year, to compare one with another.
  double get yearly => monthly ? rate * 12 : rate;

  bool overOn(DateTime day) => day.isAfter(freeUntil);

  /// The same terms, starting to count on another day.
  Terms until(DateTime day) => Terms(freeUntil: day, rate: rate, monthly: monthly, later: later);

  /// The same for [others], who can only hear about it now: free until [day] at
  /// least.
  Terms joining(Iterable<String> others, DateTime day) => day.isAfter(freeUntil)
      ? Terms(freeUntil: freeUntil, rate: rate, monthly: monthly, later: {...later, for (final id in others) id: day})
      : this;

  /// What counts for one person.
  Terms of(String who) => switch (later[who]) {
    final day? when day.isAfter(freeUntil) => Terms(freeUntil: day, rate: rate, monthly: monthly),
    _ => this,
  };

  /// `Free until 5 Jan, then 2% a month`, and once that is over `Was free until
  /// 5 Jan, now 2% a month`. Something from [start] that was never free is just
  /// the rate.
  String text({DateTime? now, DateTime? start}) {
    if (start != null && !freeUntil.isAfter(start)) return rateText;
    if (overOn(now ?? today())) return 'Was free until ${shortDay(freeUntil, now: now)}, now $rateText';
    return 'Free until ${shortDay(freeUntil, now: now)}, then $rateText';
  }

  /// The same, however long ago: `Free until 5 Jan, then 2% a month`.
  String get agreed => 'Free until ${shortDay(freeUntil)}, then $rateText';

  @override
  bool operator ==(Object other) =>
      other is Terms && dayKey(other.freeUntil) == dayKey(freeUntil) && other.rate == rate && other.monthly == monthly;

  @override
  int get hashCode => Object.hash(dayKey(freeUntil), rate, monthly);
}

/// A rate as it may be used, or null when there is none.
double? readRate(Object? v, {required bool monthly, bool private = false}) {
  if (v is! num || !v.isFinite || v <= 0) return null;
  return math.min(v.toDouble(), Terms.most(monthly: monthly, private: private));
}

String rateWords(double rate, {required bool monthly}) =>
    '${'$rate'.replaceFirst(RegExp(r'\.0$'), '')}% a ${monthly ? 'month' : 'year'}';

/// What new bills in a group start with: free for some days or until one day,
/// then a rate.
class UsualTerms {
  const UsualTerms({this.freeDays = 30, this.until, required this.rate, this.monthly = true});

  /// Counted for each bill on its own. Not used when there is one day for all.
  final int freeDays;

  /// One day for everything, such as two weeks after a trip.
  final DateTime? until;
  final double rate;
  final bool monthly;

  /// What a bill added on [day] gets. With one day for all that is over, or
  /// nearly, it is still free for a week: nobody should pay for a day before they
  /// could know about it.
  Terms startingOn(DateTime day) {
    final week = addDays(day, 7);
    final free = until == null ? addDays(day, freeDays) : (until!.isBefore(week) ? week : until!);
    return Terms(freeUntil: free, rate: rate, monthly: monthly);
  }

  Map<String, Object?> toMap() => {
    'freeDays': until == null ? freeDays : null,
    'freeUntil': until == null ? null : dayKey(until!),
    'rate': rate,
    'per': monthly ? 'month' : 'year',
  };

  static UsualTerms? from(Object? v) {
    if (v is! Map) return null;
    final monthly = v['per'] != 'year';
    final rate = readRate(v['rate'], monthly: monthly);
    if (rate == null) return null;
    if (v['freeUntil'] is String) return UsualTerms(until: parseDay(v['freeUntil']), rate: rate, monthly: monthly);
    final days = v['freeDays'];
    return days is! num || days < 0 ? null : UsualTerms(freeDays: days.toInt(), rate: rate, monthly: monthly);
  }

  /// `30 days free, then 2% a month` or `Free until 15 Jan, then 2% a month`
  String get text {
    final free = switch (freeDays) {
      _ when until != null => 'Free until ${shortDay(until!)}',
      7 => 'Free for a week',
      14 => 'Free for 2 weeks',
      30 => 'Free for a month',
      60 => 'Free for 2 months',
      90 => 'Free for 3 months',
      1 => 'Free for 1 day',
      _ => 'Free for $freeDays days',
    };
    return '$free, then ${rateWords(rate, monthly: monthly)}';
  }

  @override
  bool operator ==(Object other) =>
      other is UsualTerms &&
      other.freeDays == freeDays &&
      (other.until == null ? until == null : until != null && dayKey(other.until!) == dayKey(until!)) &&
      other.rate == rate &&
      other.monthly == monthly;

  @override
  int get hashCode => Object.hash(freeDays, until == null ? null : dayKey(until!), rate, monthly);
}

/// Days as numbers. Quicker to count with than dates.
final _start = DateTime(2000);
int _num(DateTime d) => daysBetween(_start, d);

/// The first day after [day] that can cost anything. Nothing grows before the
/// first free time is over, and what happened decades ago is left alone.
int _firstDay(List<int> free, int day, int last) => math.max(math.max(free.reduce(math.min), day) + 1, last - 20 * 366);

/// Interest is counted in whole rupees, and in cents where a unit is worth more.
int interestStep(String currency) => _small.contains(currency) ? Currency.of(currency).unit : 1;

const _small = {
  'INR', 'NPR', 'LKR', 'BDT', 'BTN', 'PKR', 'MUR', 'PHP', 'THB', 'TWD', 'KES', 'EGP', 'KZT', 'CZK', 'MVR', //
  'TRY', 'MXN', 'ZAR', 'SEK', 'NOK', 'DKK',
};

/// What is left to pay for one bill or loan.
class OpenPart {
  OpenPart(this.id, this.amount, this.date, this.terms) : left = amount;

  /// The bill or loan it belongs to.
  final String id;
  final int amount;
  final DateTime date;
  final Terms? terms;

  /// Still open, without interest.
  int left;

  /// Interest that isn't paid yet. It never grows by itself.
  int interest = 0;

  int get total => left + interest;

  // How much has built up exactly, how much of that has been counted, and what
  // one day costs until the month is over.
  double _grown = 0;
  int _counted = 0;
  late final int _free = terms == null ? 0 : _num(terms!.freeUntil);
  int _until = -100000000;
  double _cost = 0;

  double get _behind => _grown - _counted;

  void _grow(int day) {
    final t = terms;
    if (t == null || left == 0 || day <= _free) return;
    if (day > _until) _nextStretch(t, day);
    _grown += left * _cost;
  }

  /// A day costs its part of the month it's in, counted from the last free day.
  /// So one month later it is exactly the rate, however long the month was.
  void _nextStretch(Terms t, int day) {
    final step = t.monthly ? 1 : 12;
    final f = t.freeUntil, d = addDays(_start, day);
    var n = math.max(0, ((d.year - f.year) * 12 + d.month - f.month) ~/ step - 1);
    while (_num(addMonths(t.freeUntil, (n + 1) * step)) < day) {
      n++;
    }
    final from = _num(addMonths(t.freeUntil, n * step));
    _until = _num(addMonths(t.freeUntil, (n + 1) * step));
    _cost = t.rate / 100 / (_until - from);
  }
}

/// Everything one person still has to pay, bill by bill, and what they are ahead.
class Owing {
  Owing(this._step, {this.aside = false});
  final int _step;

  /// Interest stands next to the bills and money goes to those alone, see
  /// [settle]. It also stops once it comes to as much as the bill itself, so that
  /// something forgotten for years stays harmless.
  ///
  /// Otherwise money covers the interest first, as with someone who pays that
  /// every month and the loan at the end.
  final bool aside;

  final parts = <OpenPart>[];

  /// Paid more than was owed so far.
  int ahead = 0;

  /// The part of a rupee that bills had built up when they were paid. It counts
  /// for as long as others are open, so everything is rounded down only once.
  double _rest = 0;

  int get total => parts.fold(0, (a, p) => a + p.total);
  int get interest => parts.fold(0, (a, p) => a + p.interest);

  /// Which part is paid first: the one whose free time is over first, the dearest
  /// of several, and then the ones that never cost anything, oldest first.
  static int _first(OpenPart a, OpenPart b) {
    if ((a.terms == null) != (b.terms == null)) return a.terms == null ? 1 : -1;
    if (a.terms case final x?) {
      final free = a._free.compareTo(b._free);
      if (free != 0) return free;
      final dear = b.terms!.yearly.compareTo(x.yearly);
      if (dear != 0) return dear;
    }
    final date = a.date.compareTo(b.date);
    return date != 0 ? date : a.id.compareTo(b.id);
  }

  void open(OpenPart p) => parts.add(p);

  /// Uses [amount], and whatever was ahead, on what is open. Returns the parts
  /// that are done with.
  List<OpenPart> pay(int amount) {
    ahead += amount;
    if (ahead == 0 || parts.isEmpty) return const [];
    parts.sort(_first);
    for (final p in parts) {
      if (!aside) {
        final i = math.min(ahead, p.interest);
        p.interest -= i;
        ahead -= i;
      }
      final m = math.min(ahead, p.left);
      p.left -= m;
      ahead -= m;
      if (aside && p.left == 0) {
        _rest += p._behind;
        p._grown = p._counted.toDouble();
      }
      if (ahead == 0) break;
    }
    if (parts.every((p) => p.left == 0)) _rest = 0;
    return _clear();
  }

  /// Takes [amount] off the interest, because it was paid or let go.
  void settle(int amount) {
    var rest = amount;
    for (final p in parts..sort(_first)) {
      final i = math.min(rest, p.interest);
      p.interest -= i;
      rest -= i;
    }
    _clear();
  }

  /// Even with the other side, so whatever is still here is done with too. Returns it.
  List<OpenPart> close() {
    final open = [...parts];
    parts.clear();
    ahead = 0;
    _rest = 0;
    return open;
  }

  List<OpenPart> _clear() {
    final done = [
      for (final p in parts)
        if (p.total == 0) p,
    ];
    parts.removeWhere((p) => p.total == 0);
    return done;
  }

  /// Every day after [from], up to and including [to].
  void growBetween(DateTime from, DateTime to) {
    final free = [
      for (final p in parts)
        if (p.terms != null && p.left > 0) p._free,
    ];
    if (free.isEmpty) return;
    final last = _num(to);
    for (var d = _firstDay(free, _num(from), last); d <= last; d++) {
      _grow(d);
    }
  }

  /// One more day. Counted exactly, added in whole units.
  void _grow(int day) {
    var behind = _rest;
    for (final p in parts) {
      p._grow(day);
      if (aside && p._grown > p.amount) p._grown = p.amount.toDouble();
      behind += p._behind;
    }
    // The tiny extra makes up for sums like 0.1 + 0.2, which come out a hair low.
    final units = ((behind + 1e-6) / _step).floor();
    if (units <= 0) return;
    final shares = _byNeed(units, [for (final p in parts) p.left == 0 ? -1e9 : p._behind / _step]);
    for (final (i, p) in parts.indexed) {
      p._counted += shares[i] * _step;
      p.interest += shares[i] * _step;
    }
  }
}

/// Hands out [units], each to whoever is furthest behind.
List<int> _byNeed(int units, List<double> behind) {
  final out = List.filled(behind.length, 0);
  final order = List.generate(behind.length, (i) => i)
    ..sort((a, b) {
      final d = behind[b].compareTo(behind[a]);
      return d != 0 ? d : a - b;
    });
  var rest = units;
  for (final i in order) {
    final whole = behind[i].floor().clamp(0, rest);
    out[i] = whole;
    rest -= whole;
  }
  while (rest > 0) {
    var best = order.first;
    for (final i in order) {
      if (behind[i] - out[i] > behind[best] - out[best] + 1e-9) best = i;
    }
    out[best]++;
    rest--;
  }
  return out;
}

/// A bill or a payment, as far as interest is concerned.
class DatedLine {
  const DatedLine({required this.id, required this.date, required this.line, this.terms, this.settled = 0});
  final String id;
  final DateTime date;
  final LedgerLine line;

  /// Only bills have them. What anyone owes for other reasons is free.
  final Terms? terms;

  /// Interest that was paid on top of a payment, or let go with it.
  final int settled;
}

/// Interest in a group, next to the balances.
class GroupInterest {
  const GroupInterest._(this.open, this.soFar);

  /// By member: what they still have to pay, bill by bill, soonest first. A bill
  /// that is paid stays in while its interest isn't.
  final Map<String, List<OpenPart>> open;

  /// By bill, then by member: all the interest there has been, paid or not.
  final Map<String, Map<String, int>> soFar;

  static const none = GroupInterest._({}, {});

  /// What [member] could still be asked for.
  int unpaid(String? member) => (open[member] ?? const []).fold(0, (a, p) => a + p.interest);
}

/// Works out everyone's interest, up to and including [asOf].
///
/// Each person is on their own here: only their shares, what they paid for others
/// and their payments matter. Whatever puts them in a better position clears the
/// bill whose free time is over first, so nobody has interest while they are
/// even. It doesn't matter who they paid, or whether the group looks for the
/// fewest payments.
///
/// After [keep] no interest is let go because nobody took it. That is for working out what
/// a payment on that day would have covered.
GroupInterest groupInterest(
  Iterable<DatedLine> all,
  String currency, {
  required DateTime asOf,
  String? poolHolder,
  DateTime? keep,
}) {
  if (all.every((l) => l.terms == null)) return GroupInterest.none;
  final step = interestStep(currency);
  final own = <String, List<_Move>>{};
  for (final l in all) {
    final raw = l.line.inCurrency(currency).net;
    // Nobody is out of pocket for what came out of the trip pool.
    final terms = (raw[poolId] ?? 0) > 0 ? null : l.terms;
    final settled = convertMinor(l.settled, l.line.currency, currency, l.line.rate);
    (raw.containsKey(poolId) ? foldPool(raw, poolHolder) : raw).forEach((who, v) {
      // Whoever pays has a plus, also when all of it was interest.
      final mine = settled > 0 && (v > 0 || v == 0 && l.line.paid.containsKey(who)) ? settled : 0;
      if (v != 0 || mine > 0) (own[who] ??= []).add(_Move(l.id, l.date, terms?.of(who), v, mine));
    });
  }

  final open = <String, List<OpenPart>>{};
  final soFar = <String, Map<String, int>>{};
  own.forEach((who, moves) {
    if (!moves.any((m) => m.terms != null && m.amount < 0)) return;
    final tab = Owing(step, aside: true);
    final costing = <OpenPart>[];
    moves.sort((a, b) => a.date.compareTo(b.date));
    // Since when every bill is paid, whether or not interest is left.
    DateTime? even;
    for (var i = 0; i < moves.length;) {
      // Everything that happened on one day counts at once, whatever its order.
      final date = moves[i].date;
      var better = 0, settled = 0;
      for (; i < moves.length && moves[i].date == date; i++) {
        final m = moves[i];
        if (m.amount > 0) better += m.amount;
        // Looking back at an earlier day, what was paid later isn't paid yet.
        if (!date.isAfter(asOf)) settled += m.settled;
        if (m.amount >= 0) continue;
        final part = OpenPart(m.id, -m.amount, m.date, m.terms);
        tab.open(part);
        if (m.terms != null) costing.add(part);
      }
      tab
        ..pay(better)
        ..settle(settled);
      // Bills dated later than today count already, but don't cost anything yet.
      final next = i < moves.length && moves[i].date.isBefore(asOf) ? moves[i].date : asOf;
      tab.growBetween(date, next);
      even = tab.parts.every((p) => p.left == 0) ? even ?? date : null;
      // A month after everything was paid back, interest nobody took is let go.
      final until = keep != null && keep.isBefore(next) ? keep : next;
      if (even != null && daysBetween(even, until) > 30) tab.settle(tab.interest);
    }
    if (tab.parts.isNotEmpty) open[who] = tab.parts..sort(Owing._first);
    for (final p in costing) {
      if (p._counted > 0) (soFar[p.id] ??= {})[who] = p._counted;
    }
  });
  return GroupInterest._(open, soFar);
}

class _Move {
  const _Move(this.id, this.date, this.terms, this.amount, this.settled);
  final String id;
  final DateTime date;
  final Terms? terms;

  /// Above zero when it puts them in a better position.
  final int amount;
  final int settled;
}
