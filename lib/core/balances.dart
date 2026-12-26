import 'dart:math' as math;

import 'money.dart';

/// The shared pot in a group. Everyone pays in up front and expenses come out
/// of it. It behaves like a member so the sums need no special cases.
const poolId = 'pool';

/// The part of a stored group entry that affects balances.
class LedgerLine {
  const LedgerLine({
    required this.amount,
    required this.currency,
    required this.paid,
    required this.owed,
    this.rate = 1,
  });

  final int amount;
  final String currency;
  final double rate; // to the group's currency
  final Map<String, int> paid;
  final Map<String, int> owed;

  /// Same line in the group's currency, still adding up exactly on both sides.
  LedgerLine inCurrency(String target) {
    if (currency == target) return this;
    final total = convertMinor(amount, currency, target, rate);
    return LedgerLine(amount: total, currency: target, paid: allocate(total, paid), owed: allocate(total, owed));
  }

  /// Paid minus owed for everyone involved.
  Map<String, int> get net {
    final out = <String, int>{...paid};
    owed.forEach((id, v) => out[id] = (out[id] ?? 0) - v);
    return out;
  }
}

/// [from] should pay [to].
class Debt {
  const Debt(this.from, this.to, this.amount);
  final String from;
  final String to;
  final int amount;

  @override
  bool operator ==(Object other) => other is Debt && other.from == from && other.to == to && other.amount == amount;

  @override
  int get hashCode => Object.hash(from, to, amount);

  @override
  String toString() => '$from→$to $amount';
}

/// Net position per person: positive means the group owes them.
Map<String, int> netBalances(Iterable<LedgerLine> lines, String currency) {
  final net = <String, int>{};
  for (final line in lines) {
    line.inCurrency(currency).net.forEach((id, v) => net[id] = (net[id] ?? 0) + v);
  }
  return net;
}

/// Whoever is holding the pot physically has that cash, so for settling up
/// their position absorbs the pot's.
Map<String, int> foldPool(Map<String, int> net, String? holder) {
  final pot = net[poolId] ?? 0;
  if (pot == 0 || holder == null) return {...net}..remove(poolId);
  final out = {...net}..remove(poolId);
  out[holder] = (out[holder] ?? 0) + pot;
  return out;
}

/// What each person owes each other person, following who actually paid for
/// whom. Opposite debts between the same two people cancel out.
List<Debt> pairwiseDebts(Iterable<LedgerLine> lines, String currency, {String? poolHolder}) {
  final owes = <(String, String), int>{};
  for (final raw in lines) {
    var net = raw.inCurrency(currency).net;
    if (net.containsKey(poolId)) net = foldPool(net, poolHolder);
    final creditors = {
      for (final e in net.entries)
        if (e.value > 0) e.key: e.value,
    };
    if (creditors.isEmpty) continue;
    // Hand each debtor's amount to the creditors in proportion, keeping a
    // running remainder so neither side drifts by a paisa.
    final left = {...creditors};
    final debtors = net.entries.where((e) => e.value < 0).toList()..sort((a, b) => a.key.compareTo(b.key));
    for (final d in debtors) {
      final part = allocate(-d.value, left);
      part.forEach((c, v) {
        if (v == 0) return;
        left[c] = left[c]! - v;
        owes[(d.key, c)] = (owes[(d.key, c)] ?? 0) + v;
      });
    }
  }
  final out = <Debt>[];
  for (final key in owes.keys.toList()) {
    final (a, b) = key;
    if (a.compareTo(b) > 0 && owes.containsKey((b, a))) continue;
    final diff = owes[key]! - (owes[(b, a)] ?? 0);
    if (diff > 0) out.add(Debt(a, b, diff));
    if (diff < 0) out.add(Debt(b, a, -diff));
  }
  return out..sort((a, b) => b.amount.compareTo(a.amount));
}

/// The fewest payments that settle everyone.
///
/// If people can be split into k groups that each cancel out on their own, the
/// whole thing takes n − k payments, so this looks for the most such groups.
/// That search is exact up to [exactLimit] people; beyond that it pairs the
/// largest debts first, which is at most a few payments off.
List<Debt> simplifyDebts(Map<String, int> net, {int exactLimit = 14}) {
  final people = net.entries.where((e) => e.value != 0).toList()..sort((a, b) => a.key.compareTo(b.key));
  if (people.isEmpty) return const [];
  final n = people.length;
  if (n > exactLimit) return _settleGreedy(people);

  final size = 1 << n;
  final sum = List<int>.filled(size, 0);
  final best = List<int>.filled(size, 0); // most zero-sum groups inside this set
  final from = List<int>.filled(size, 0); // person removed to get there
  for (var mask = 1; mask < size; mask++) {
    final low = mask & -mask;
    final i = _bitIndex(low);
    sum[mask] = sum[mask ^ low] + people[i].value;
    var top = -1;
    for (var j = 0; j < n; j++) {
      final bit = 1 << j;
      if (mask & bit == 0) continue;
      if (best[mask ^ bit] > top) {
        top = best[mask ^ bit];
        from[mask] = bit;
      }
    }
    best[mask] = top + (sum[mask] == 0 ? 1 : 0);
  }

  final out = <Debt>[];
  var mask = size - 1;
  var block = <MapEntry<String, int>>[];
  while (mask != 0) {
    final bit = from[mask];
    block.add(people[_bitIndex(bit)]);
    mask ^= bit;
    if (sum[mask] == 0) {
      out.addAll(_settleGreedy(block));
      block = [];
    }
  }
  return out..sort((a, b) => b.amount.compareTo(a.amount));
}

int _bitIndex(int bit) {
  var i = 0;
  while (bit > 1) {
    bit >>= 1;
    i++;
  }
  return i;
}

List<Debt> _settleGreedy(List<MapEntry<String, int>> people) {
  int byAmount(MapEntry<String, int> a, MapEntry<String, int> b) {
    final d = b.value.abs().compareTo(a.value.abs());
    return d != 0 ? d : a.key.compareTo(b.key);
  }

  final plus = people.where((e) => e.value > 0).toList()..sort(byAmount);
  final minus = people.where((e) => e.value < 0).toList()..sort(byAmount);
  final out = <Debt>[];
  while (plus.isNotEmpty && minus.isNotEmpty) {
    final c = plus.removeAt(0);
    final d = minus.removeAt(0);
    final v = math.min(c.value, -d.value);
    out.add(Debt(d.key, c.key, v));
    if (c.value > v) plus.add(MapEntry(c.key, c.value - v));
    if (-d.value > v) minus.add(MapEntry(d.key, d.value + v));
    plus.sort(byAmount);
    minus.sort(byAmount);
  }
  return out;
}
