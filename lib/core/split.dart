import 'package:collection/collection.dart';

import 'ids.dart';
import 'money.dart';

enum SplitMode {
  equal('Equally'),
  exact('Exact amounts'),
  percent('Percentages'),
  shares('Shares'),
  adjust('Adjustments'),
  items('By item');

  const SplitMode(this.label);
  final String label;

  static SplitMode parse(Object? v) => values.firstWhere((m) => m.name == v, orElse: () => SplitMode.equal);
}

/// One line on a bill. [shares] says who had it and how much of it: for
/// "3 coffees", `{ravi: 2, priya: 1}` charges Ravi for two.
class BillItem {
  const BillItem({required this.name, required this.amount, this.qty = 1, this.shares = const {}});

  final String name;
  final int amount; // line total in minor units
  final int qty;
  final Map<String, num> shares;

  BillItem copyWith({String? name, int? amount, int? qty, Map<String, num>? shares}) => BillItem(
    name: name ?? this.name,
    amount: amount ?? this.amount,
    qty: qty ?? this.qty,
    shares: shares ?? this.shares,
  );

  Map<String, Object?> toMap() => {'name': name, 'amount': amount, 'qty': qty, 'shares': shares};

  static BillItem fromMap(Map<Object?, Object?> m) => BillItem(
    name: '${m['name'] ?? ''}',
    amount: (m['amount'] as num?)?.toInt() ?? 0,
    qty: (m['qty'] as num?)?.toInt() ?? 1,
    shares: readNums(m['shares']),
  );
}

/// Who had [item] after a tap on [id]'s name. Each tap gives them one more, and
/// one tap past the quantity takes them off again.
Map<String, num> tapShare(BillItem item, String id, Iterable<String> people) {
  // When everyone shares a single thing, a tap means it was just theirs.
  final shared = people.length > 1 && people.every((p) => item.shares[p] == 1);
  if (shared && item.qty == 1) return {id: 1};
  final next = {...item.shares};
  final count = (next[id] ?? 0) + 1;
  count > item.qty ? next.remove(id) : next[id] = count;
  return next;
}

/// Everything on a bill besides the items. These are shared in proportion to
/// what each person ordered.
class BillExtras {
  const BillExtras({this.tax = 0, this.service = 0, this.tip = 0, this.discount = 0});

  final int tax;
  final int service;
  final int tip;
  final int discount; // positive number, subtracted from the bill

  int get total => tax + service + tip - discount;

  BillExtras copyWith({int? tax, int? service, int? tip, int? discount}) => BillExtras(
    tax: tax ?? this.tax,
    service: service ?? this.service,
    tip: tip ?? this.tip,
    discount: discount ?? this.discount,
  );

  Map<String, Object?> toMap() => {'tax': tax, 'service': service, 'tip': tip, 'discount': discount};

  static BillExtras fromMap(Object? v) {
    if (v is! Map) return const BillExtras();
    int n(String k) => (v[k] as num?)?.toInt() ?? 0;
    return BillExtras(tax: n('tax'), service: n('service'), tip: n('tip'), discount: n('discount'));
  }
}

Map<String, num> readNums(Object? v) => {
  if (v is Map)
    for (final e in v.entries)
      if (e.value is num) '${e.key}': e.value as num,
};

Map<String, int> readInts(Object? v) => {
  if (v is Map)
    for (final e in v.entries)
      if (e.value is num) '${e.key}': (e.value as num).toInt(),
};

/// How an expense was divided, kept so it can be reopened and edited.
///
/// The meaning of [values] depends on [mode]:
/// equal: 1 for everyone included; exact: minor units; percent: 0-100;
/// shares: weights; adjust: extra minor units on top of an equal share, with a
/// key for everyone included.
class SplitSpec {
  const SplitSpec({
    this.mode = SplitMode.equal,
    this.values = const {},
    this.items = const [],
    this.extras = const BillExtras(),
  });

  final SplitMode mode;
  final Map<String, num> values;
  final List<BillItem> items;
  final BillExtras extras;

  static SplitSpec equally(Iterable<String> ids) => SplitSpec(values: {for (final id in ids) id: 1});

  int get itemsTotal => items.fold<int>(0, (a, i) => a + i.amount) + extras.total;

  Set<String> get people => mode == SplitMode.items
      ? {for (final i in items) ...i.shares.keys.where((k) => i.shares[k]! > 0)}
      : mode == SplitMode.adjust
      ? values.keys.toSet()
      : {
          for (final e in values.entries)
            if (e.value > 0) e.key,
        };

  /// Whether [other] shares a bill in the same way.
  bool isSame(SplitSpec other) => const DeepCollectionEquality().equals(toMap(), other.toMap());

  Map<String, Object?> toMap() => {
    'mode': mode.name,
    'values': values,
    if (items.isNotEmpty) 'items': [for (final i in items) i.toMap()],
    if (items.isNotEmpty) 'extras': extras.toMap(),
  };

  static SplitSpec fromMap(Object? v) {
    if (v is! Map) return const SplitSpec();
    return SplitSpec(
      mode: SplitMode.parse(v['mode']),
      values: readNums(v['values']),
      items: [
        if (v['items'] is List)
          for (final i in v['items'] as List)
            if (i is Map) BillItem.fromMap(i),
      ],
      extras: BillExtras.fromMap(v['extras']),
    );
  }
}

class SplitResult {
  const SplitResult(this.owed, {this.problem, this.left = 0});

  final Map<String, int> owed;

  /// What the person still has to fix, in words. Null when the split is ready.
  final String? problem;

  /// For exact and percent splits: what is still unassigned (minor units for
  /// exact amounts, hundredths of a percent for percentages).
  final int left;

  bool get ok => problem == null;
}

/// Works out who owes what. [seedKey] decides who gets the odd paisa.
SplitResult computeSplit(int total, String currency, SplitSpec spec, {String seedKey = ''}) {
  final seed = stableHash(seedKey);
  switch (spec.mode) {
    case SplitMode.equal:
      final owed = allocate(total, spec.values, seed: seed);
      return SplitResult(owed, problem: owed.isEmpty ? 'Choose who shares this' : null);

    case SplitMode.shares:
      final owed = allocate(total, spec.values, seed: seed);
      return SplitResult(owed, problem: owed.isEmpty ? 'Give someone a share' : null);

    case SplitMode.exact:
      final owed = {
        for (final e in spec.values.entries)
          if (e.value != 0) e.key: e.value.toInt(),
      };
      final left = total - owed.values.fold<int>(0, (a, b) => a + b);
      return SplitResult(
        owed,
        left: left,
        problem: left == 0
            ? null
            : left > 0
            ? '${formatMoney(left, currency)} left'
            : '${formatMoney(-left, currency)} too much',
      );

    case SplitMode.percent:
      final sum = spec.values.values.fold<double>(0, (a, b) => a + b);
      final left = ((100 - sum) * 100).round();
      final pct = (left.abs() / 100).toStringAsFixed(left % 100 == 0 ? 0 : 2);
      return SplitResult(
        allocate(total, spec.values, seed: seed),
        left: left,
        problem: left == 0
            ? null
            : left > 0
            ? '$pct% left'
            : '$pct% too much',
      );

    case SplitMode.adjust:
      final extra = spec.values.values.fold<int>(0, (a, b) => a + b.toInt());
      if (spec.values.isEmpty) return const SplitResult({}, problem: 'Choose who shares this');
      if (extra > total) {
        return SplitResult(const {}, problem: '${formatMoney(extra - total, currency)} too much');
      }
      final base = allocate(total - extra, {for (final id in spec.values.keys) id: 1}, seed: seed);
      final owed = {for (final id in spec.values.keys) id: base[id]! + spec.values[id]!.toInt()};
      final negative = owed.values.any((v) => v < 0);
      return SplitResult(owed, problem: negative ? 'Someone ends up below zero' : null);

    case SplitMode.items:
      return _splitItems(total, currency, spec, seed);
  }
}

SplitResult _splitItems(int total, String currency, SplitSpec spec, int seed) {
  if (spec.items.isEmpty) return const SplitResult({}, problem: 'Add the items');
  final subtotal = <String, int>{};
  for (var i = 0; i < spec.items.length; i++) {
    final part = allocate(spec.items[i].amount, spec.items[i].shares, seed: seed + i);
    part.forEach((id, v) => subtotal[id] = (subtotal[id] ?? 0) + v);
  }
  final unclaimed = spec.items.where((i) => !i.shares.values.any((v) => v > 0)).length;
  // Someone who only had free items still shouldn't break the proportions.
  final weights = subtotal.values.any((v) => v > 0) ? subtotal : {for (final id in subtotal.keys) id: 1};
  final extras = allocate(spec.extras.total, weights, seed: seed);
  final owed = {for (final id in subtotal.keys) id: subtotal[id]! + (extras[id] ?? 0)};
  if (unclaimed > 0) {
    return SplitResult(
      owed,
      problem: unclaimed == 1 ? '1 item has nobody on it' : '$unclaimed items have nobody on them',
    );
  }
  final diff = total - spec.itemsTotal;
  return SplitResult(
    owed,
    left: diff,
    problem: diff == 0
        ? null
        : 'Items add up to ${formatMoney(spec.itemsTotal, currency)}, not ${formatMoney(total, currency)}',
  );
}
