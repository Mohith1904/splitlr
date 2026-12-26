/// Interest worked out a second time, in another way, to compare the app with:
/// one person at a time, day after day, in whole numbers only. Written apart from
/// lib/core/interest.dart, so a mistake would have to be made twice.
library;

import 'dart:math' as math;

import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart' show Terms;

/// Something that made one person better (plus) or worse off (minus).
class Step {
  const Step(this.id, this.day, this.amount, {this.terms, this.interest = 0});
  final String id;
  final DateTime day;
  final int amount;
  final Terms? terms;

  /// Paid on top of a payment, or let go with it.
  final int interest;
}

class _Part {
  _Part(this.id, this.day, this.terms, this.left) : _room = left * 120000;
  final String id;
  final DateTime day;
  final Terms? terms;
  int left;

  /// What it may still cost: never more in all than the share itself.
  int _room;

  /// Hundredths of a percent a year.
  int get _rate => terms == null ? 0 : (terms!.yearly * 100).round();

  /// The one that starts to cost first is paid first.
  static int soonest(_Part a, _Part b) {
    final far = DateTime(9999);
    for (final d in [
      (a.terms?.freeUntil ?? far).compareTo(b.terms?.freeUntil ?? far),
      b._rate - a._rate,
      a.day.compareTo(b.day),
    ]) {
      if (d != 0) return d;
    }
    return a.id.compareTo(b.id);
  }

  /// This day's share of the month (or year) it is in, in 1/120,000 of a paisa.
  int cost(DateTime day) {
    final free = terms!.freeUntil, step = terms!.monthly ? 1 : 12;
    var n = math.max(0, ((day.year - free.year) * 12 + day.month - free.month) ~/ step - 1);
    while (addMonths(free, (n + 1) * step).isBefore(day)) {
      n++;
    }
    final from = addMonths(free, n * step), to = addMonths(free, (n + 1) * step);
    final k = daysBetween(from, day), len = daysBetween(from, to), all = left * _rate * step;
    final cost = math.min(_room, all * k ~/ len - all * (k - 1) ~/ len);
    _room -= cost;
    return cost;
  }
}

/// What is asked on top on day [on], in steps of one rupee.
int asked(Iterable<Step> own, DateTime on) {
  final steps = own.where((s) => s.amount != 0 || s.interest != 0).toList();
  if (steps.isEmpty) return 0;
  final parts = <_Part>[];
  var ahead = 0, sum = 0, built = 0;
  DateTime? even;
  final days = {for (final s in steps) s.day}.toList()..sort();
  for (var day = days.first; !day.isAfter(on); day = addDays(day, 1)) {
    // First what the day costs, on what was open when it began.
    for (final p in parts) {
      if (p.terms != null && p.terms!.freeUntil.isBefore(day)) built += p.cost(day);
    }
    sum += built ~/ 12000000 * 100;
    built %= 12000000;
    if (even != null && daysBetween(even, day) > 30) sum = 0;
    if (!days.contains(day)) continue;
    // Then everything that happened on it, all at once.
    var paid = 0;
    for (final s in steps.where((s) => s.day == day)) {
      paid += s.interest;
      if (s.amount > 0) ahead += s.amount;
      if (s.amount < 0) parts.add(_Part(s.id, s.day, s.terms, -s.amount));
    }
    parts.sort(_Part.soonest);
    while (ahead > 0 && parts.isNotEmpty) {
      final v = math.min(ahead, parts.first.left);
      parts.first.left -= v;
      ahead -= v;
      if (parts.first.left == 0) parts.removeAt(0);
    }
    sum = math.max(0, sum - paid);
    if (parts.isEmpty) built = 0;
    even = parts.isEmpty ? even ?? day : null;
  }
  return sum;
}
