import 'dart:math';

import 'package:splitlr/core/balances.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/money.dart';
import 'package:splitlr/core/split.dart';
import 'package:flutter_test/flutter_test.dart';

int total(Map<String, int> m) => m.values.fold(0, (a, b) => a + b);

void main() {
  group('formatting', () {
    test('rupees use Indian grouping, dollars do not', () {
      expect(formatMoney(12000000, 'INR'), '₹1,20,000');
      expect(formatMoney(12345678900, 'INR'), '₹12,34,56,789');
      expect(formatMoney(12000000, 'USD'), r'$120,000');
      expect(formatMoney(99900, 'INR'), '₹999');
      expect(formatMoney(123450, 'INR'), '₹1,234.50');
      expect(formatMoney(-5005, 'INR'), '−₹50.05');
      expect(formatMoney(5000, 'INR', plus: true), '+₹50');
      expect(formatMoney(5000, 'INR', fixed: true), '₹50.00');
    });
    test('currencies with no decimals or three', () {
      expect(formatMoney(1500, 'JPY'), '¥1,500');
      expect(formatMoney(1500, 'KWD'), 'KWD\u00A01.500');
      expect(formatMoney(4000, 'AED'), 'AED\u00A040');
    });
    test('typed amounts, including sums', () {
      expect(parseAmount('1,200.50', 'INR'), 120050);
      expect(parseAmount('₹ 99', 'INR'), 9900);
      expect(parseAmount('120+80', 'INR'), 20000);
      expect(parseAmount('1200/3', 'INR'), 40000);
      expect(parseAmount('100+50*2', 'INR'), 20000);
      expect(parseAmount('100-20+5', 'INR'), 8500);
      expect(parseAmount('120+', 'INR'), 12000);
      expect(parseAmount('1500', 'JPY'), 1500);
      for (final bad in ['', 'abc', '1.2.3', '5/0', '5**5', '+', '.']) {
        expect(parseAmount(bad, 'INR'), isNull, reason: bad);
      }
      expect(editableAmount(120050, 'INR'), '1200.50');
      expect(editableAmount(120000, 'INR'), '1200');
      expect(editableAmount(-20000, 'INR'), '-200');
      for (final n in [1, -1, 50, -50, -9950, 9950, -123456, 700000]) {
        for (final c in ['INR', 'JPY', 'KWD']) {
          expect(parseAmount(editableAmount(n, c), c), n, reason: '$n $c');
        }
      }
    });
  });

  group('sharing out', () {
    test('₹100 between three people adds back up to ₹100', () {
      final a = allocate(10000, {'a': 1, 'b': 1, 'c': 1});
      expect(total(a), 10000);
      expect(a.values.toList()..sort(), [3333, 3333, 3334]);
    });
    test('the odd paisa moves around with the seed', () {
      final who = {
        for (var s = 0; s < 3; s++)
          allocate(10000, {'a': 1, 'b': 1, 'c': 1}, seed: s).entries.firstWhere((e) => e.value == 3334).key,
      };
      expect(who, {'a', 'b', 'c'});
    });
    test('always exact, for thousands of random cases', () {
      final r = Random(7);
      for (var i = 0; i < 5000; i++) {
        final n = 1 + r.nextInt(12);
        final weights = {
          for (var j = 0; j < n; j++) 'p$j': r.nextInt(4) == 0 ? r.nextDouble() * 9 : r.nextInt(500) + 1,
        };
        final t = r.nextInt(1 << 31) - (1 << 30);
        final out = allocate(t, weights, seed: i);
        expect(total(out), t);
        final sum = weights.values.fold<double>(0, (a, b) => a + b);
        for (final id in out.keys) {
          expect((out[id]! - t * weights[id]! / sum).abs(), lessThan(1.001));
        }
      }
    });
    test('zero weights get nothing', () {
      expect(allocate(100, {'a': 0, 'b': 1}), {'b': 100});
      expect(allocate(100, {'a': 0}), isEmpty);
    });
  });

  group('split modes', () {
    const cur = 'INR';
    test('equal', () {
      final r = computeSplit(120000, cur, SplitSpec.equally(['me', 'ravi', 'priya']));
      expect(r.ok, isTrue);
      expect(r.owed, {'me': 40000, 'ravi': 40000, 'priya': 40000});
    });
    test('exact amounts say what is left', () {
      const s = SplitSpec(mode: SplitMode.exact, values: {'a': 30000, 'b': 50000});
      expect(computeSplit(100000, cur, s).problem, '₹200 left');
      expect(computeSplit(70000, cur, s).problem, '₹100 too much');
      expect(computeSplit(80000, cur, s).ok, isTrue);
    });
    test('percentages', () {
      final ok = computeSplit(99999, cur, const SplitSpec(mode: SplitMode.percent, values: {'a': 33.33, 'b': 66.67}));
      expect(ok.ok, isTrue);
      expect(total(ok.owed), 99999);
      final bad = computeSplit(100, cur, const SplitSpec(mode: SplitMode.percent, values: {'a': 40, 'b': 50}));
      expect(bad.problem, '10% left');
    });
    test('shares and adjustments', () {
      expect(computeSplit(90000, cur, const SplitSpec(mode: SplitMode.shares, values: {'a': 2, 'b': 1})).owed, {
        'a': 60000,
        'b': 30000,
      });
      // Everyone pays the same, but Ravi had a ₹100 dessert on top.
      final adj = computeSplit(100000, cur, const SplitSpec(mode: SplitMode.adjust, values: {'me': 0, 'ravi': 10000}));
      expect(adj.owed, {'me': 45000, 'ravi': 55000});
      expect(computeSplit(5000, cur, const SplitSpec(mode: SplitMode.adjust, values: {'a': 10000})).ok, isFalse);
    });
    test('by item: quantities, and tax and tip in proportion', () {
      const spec = SplitSpec(
        mode: SplitMode.items,
        items: [
          BillItem(name: 'Coffee', amount: 60000, qty: 3, shares: {'ravi': 2, 'priya': 1}),
          BillItem(name: 'Cake', amount: 40000, shares: {'priya': 1}),
        ],
        extras: BillExtras(tax: 5000, tip: 10000, discount: 5000),
      );
      expect(spec.itemsTotal, 110000);
      final r = computeSplit(110000, cur, spec);
      expect(r.ok, isTrue);
      // Ravi had 400 of 1000, so 40% of the net ₹100 extra.
      expect(r.owed, {'ravi': 44000, 'priya': 66000});
      expect(computeSplit(120000, cur, spec).ok, isFalse);
    });
    test('an item nobody claimed is flagged', () {
      const spec = SplitSpec(
        mode: SplitMode.items,
        items: [BillItem(name: 'Naan', amount: 100)],
      );
      expect(computeSplit(100, cur, spec).problem, '1 item has nobody on it');
    });
    test('tapping names on a line shares it out', () {
      Map<String, num> tap(int qty, List<String> names) {
        var item = BillItem(name: 'Soda', amount: 27000, qty: qty);
        for (final n in names) {
          item = item.copyWith(shares: tapShare(item, n, ['you', 'zoya']));
        }
        return item.shares;
      }

      // Three sodas: one for you and two for Zoya, tapped in any order.
      expect(tap(3, ['you', 'zoya', 'zoya']), {'you': 1, 'zoya': 2});
      expect(tap(3, ['zoya', 'zoya', 'you']), {'you': 1, 'zoya': 2});
      expect(tap(3, ['zoya', 'you', 'zoya']), {'you': 1, 'zoya': 2});
      // One more than there are takes them off.
      expect(tap(2, ['you', 'zoya', 'zoya', 'zoya']), {'you': 1});
      // A single thing: both, then a tap makes it just theirs.
      expect(tap(1, ['you', 'zoya']), {'you': 1, 'zoya': 1});
      expect(tap(1, ['you', 'zoya', 'zoya']), {'zoya': 1});
      expect(tap(1, ['you', 'you']), isEmpty);
    });
    test('survives being saved and reopened', () {
      const spec = SplitSpec(
        mode: SplitMode.items,
        items: [
          BillItem(name: 'Coffee', amount: 600, qty: 3, shares: {'a': 2, 'b': 1}),
        ],
        extras: BillExtras(tax: 5, service: 6, tip: 7, discount: 8),
      );
      final back = SplitSpec.fromMap(spec.toMap());
      expect(back.toMap(), spec.toMap());
      expect(back.itemsTotal, spec.itemsTotal);
    });
  });

  group('balances', () {
    LedgerLine line(int amount, Map<String, int> paid, Map<String, int> owed, {String c = 'INR', double rate = 1}) =>
        LedgerLine(amount: amount, currency: c, rate: rate, paid: paid, owed: owed);

    test('an expense and a payment', () {
      final lines = [
        line(120000, {'me': 120000}, {'me': 40000, 'ravi': 40000, 'priya': 40000}),
        line(40000, {'ravi': 40000}, {'me': 40000}),
      ];
      expect(netBalances(lines, 'INR'), {'me': 40000, 'ravi': 0, 'priya': -40000});
      expect(pairwiseDebts(lines, 'INR'), [const Debt('priya', 'me', 40000)]);
    });

    test('simplifying removes the middle person', () {
      final lines = [
        line(100, {'b': 100}, {'a': 100}), // a owes b
        line(100, {'c': 100}, {'b': 100}), // b owes c
      ];
      expect(pairwiseDebts(lines, 'INR').length, 2);
      expect(simplifyDebts(netBalances(lines, 'INR')), [const Debt('a', 'c', 100)]);
    });

    test('finds the true minimum where greedy pairing would not', () {
      // Largest-first pairs 6 with 5 and leaves a tail of extra payments.
      final net = {'a': 6, 'b': 4, 'c': -5, 'd': -5};
      expect(simplifyDebts(net).length, 3);
      final two = {'a': 7, 'b': 3, 'c': 2, 'd': -5, 'e': -3, 'f': -4};
      expect(simplifyDebts(two).length, 4); // 3/-3 cancels on its own
      final three = {'a': 10, 'b': 9, 'c': 8, 'd': -8, 'e': -9, 'f': -10};
      expect(simplifyDebts(three).length, 3);
    });

    test('settling every suggestion leaves everyone at zero', () {
      final r = Random(3);
      for (var i = 0; i < 300; i++) {
        final n = 2 + r.nextInt(16); // covers both the exact and greedy paths
        final net = <String, int>{};
        for (var j = 0; j < n - 1; j++) {
          net['p$j'] = r.nextInt(20001) - 10000;
        }
        net['p${n - 1}'] = -total(net);
        final debts = simplifyDebts(net);
        expect(debts.length, lessThan(n));
        for (final d in debts) {
          expect(d.amount, greaterThan(0));
          net[d.from] = net[d.from]! + d.amount;
          net[d.to] = net[d.to]! - d.amount;
        }
        expect(net.values.every((v) => v == 0), isTrue);
      }
    });

    test('who-owes-whom agrees with net balances in random groups', () {
      final r = Random(11);
      for (var i = 0; i < 300; i++) {
        final ids = [for (var j = 0; j < 2 + r.nextInt(6); j++) 'p$j'];
        final lines = [
          for (var k = 0; k < 12; k++)
            () {
              final amount = 1 + r.nextInt(500000);
              final payers = {
                for (final p in ids)
                  if (r.nextInt(3) == 0) p: 1 + r.nextInt(5),
              };
              final sharers = {
                for (final p in ids)
                  if (r.nextBool()) p: 1 + r.nextInt(5),
              };
              return line(
                amount,
                allocate(amount, payers.isEmpty ? {ids.first: 1} : payers),
                allocate(amount, sharers.isEmpty ? {ids.last: 1} : sharers),
              );
            }(),
        ];
        final net = netBalances(lines, 'INR');
        expect(total(net), 0);
        final check = <String, int>{};
        for (final d in pairwiseDebts(lines, 'INR')) {
          check[d.from] = (check[d.from] ?? 0) - d.amount;
          check[d.to] = (check[d.to] ?? 0) + d.amount;
        }
        for (final p in ids) {
          expect(check[p] ?? 0, net[p] ?? 0);
        }
      }
    });

    test('foreign expenses stay balanced after conversion', () {
      final l = line(1000, {'a': 1000}, {'a': 334, 'b': 333, 'c': 333}, c: 'USD', rate: 92.3751);
      final inr = l.inCurrency('INR');
      expect(inr.amount, 92375);
      expect(total(inr.owed), 92375);
      expect(total(inr.net), 0);
      // Yen have no paise: ¥1000 at 0.6 is ₹600.
      expect(convertMinor(1000, 'JPY', 'INR', 0.6), 60000);
    });

    test('trip pool: what is left goes back through whoever holds it', () {
      final lines = [
        for (final p in ['x', 'y', 'z']) line(200000, {p: 200000}, {poolId: 200000}),
        line(450000, {poolId: 450000}, {'x': 150000, 'y': 150000, 'z': 150000}),
      ];
      final net = netBalances(lines, 'INR');
      expect(net[poolId], -150000); // ₹1,500 still in the pot
      expect(simplifyDebts(foldPool(net, 'x')).toSet(), {const Debt('x', 'y', 50000), const Debt('x', 'z', 50000)});
      expect(pairwiseDebts(lines, 'INR', poolHolder: 'x').toSet(), {
        const Debt('x', 'y', 50000),
        const Debt('x', 'z', 50000),
      });
    });
  });

  group('private loans', () {
    var n = 0;
    LoanEvent ev(LoanKind k, int amount, String day, {String? due, double rate = 0}) => LoanEvent(
      id: '${n++}',
      kind: k,
      amount: amount,
      date: parseDay(day),
      due: due == null ? null : parseDay(due),
      terms: rate == 0 ? null : Terms(freeUntil: parseDay(day), rate: rate, monthly: false),
      order: n,
    );

    test('part repayments clear the oldest loan first', () {
      final s = summariseLoans(
        [
          ev(LoanKind.lent, 50000, '2026-01-01'),
          ev(LoanKind.lent, 30000, '2026-02-01', due: '2026-03-01'),
          ev(LoanKind.gotBack, 60000, '2026-02-10'),
        ],
        'INR',
        asOf: parseDay('2026-04-01'),
      );
      expect(s.balance, 20000);
      expect(s.open.single.left, 20000);
      expect(s.open.single.isOverdue(parseDay('2026-04-01')), isTrue);
      expect(s.paybackDays, [40]);
    });
    test('borrowing and lending net off', () {
      final s = summariseLoans([
        ev(LoanKind.lent, 50000, '2026-01-01'),
        ev(LoanKind.borrowed, 20000, '2026-01-05'),
      ], 'INR');
      expect(s.balance, 30000);
      expect(s.open.length, 2);
    });
    test('overpaying becomes credit for next time', () {
      final paid = [ev(LoanKind.lent, 50000, '2026-01-01'), ev(LoanKind.gotBack, 60000, '2026-01-10')];
      expect(summariseLoans(paid, 'INR').balance, -10000);
      expect(summariseLoans([...paid, ev(LoanKind.lent, 30000, '2026-02-01')], 'INR').balance, 20000);
    });
    test('writing off is not counted as being paid back', () {
      final s = summariseLoans([
        ev(LoanKind.lent, 50000, '2026-01-01'),
        ev(LoanKind.forgiven, 50000, '2026-05-01'),
      ], 'INR');
      expect(s.balance, 0);
      expect(s.open, isEmpty);
      expect(s.paybackDays, isEmpty);
    });
    test('simple interest, with repayments taking interest first', () {
      final loan = ev(LoanKind.lent, 10000000, '2025-01-01', rate: 12);
      expect(summariseLoans([loan], 'INR', asOf: parseDay('2026-01-01')).interest, 1200000);
      final s = summariseLoans(
        [loan, ev(LoanKind.gotBack, 2200000, '2026-01-01')],
        'INR',
        asOf: parseDay('2027-01-01'),
      );
      // ₹12,000 interest cleared, ₹10,000 off the loan, then a year on ₹90,000.
      expect(s.balance, 9000000 + 1080000);
    });
    test('usual payback needs at least two finished loans', () {
      final one = [ev(LoanKind.lent, 100, '2026-01-01'), ev(LoanKind.gotBack, 100, '2026-01-11')];
      expect(summariseLoans(one, 'INR').usualPayback, isNull);
      final two = [...one, ev(LoanKind.lent, 100, '2026-02-01'), ev(LoanKind.gotBack, 100, '2026-02-21')];
      expect(summariseLoans(two, 'INR').usualPayback, 15);
    });
    test('reminders run from the day before until weeks after', () {
      final d = reminderDays(parseDay('2026-03-10'), from: parseDay('2026-03-10'), max: 4);
      expect(d.map(dayKey), ['2026-03-10', '2026-03-13', '2026-03-17', '2026-03-24']);
    });
  });

  group('dates', () {
    test('a bill on the 31st goes back to the 31st after February', () {
      final start = parseDay('2026-01-31');
      final due = Repeat.monthly.due(start, after: start, until: parseDay('2026-05-31'));
      expect(due.map(dayKey), ['2026-02-28', '2026-03-31', '2026-04-30', '2026-05-31']);
    });
    test('29 February yearly', () {
      expect(dayKey(Repeat.yearly.nth(parseDay('2024-02-29'), 1)), '2025-02-28');
      expect(dayKey(Repeat.yearly.nth(parseDay('2024-02-29'), 4)), '2028-02-29');
    });
    test('weekly and fortnightly', () {
      final s = parseDay('2026-12-22');
      expect(dayKey(Repeat.weekly.next(s, parseDay('2026-12-30'))), '2027-01-05');
      expect(Repeat.fortnightly.due(s, after: s, until: parseDay('2027-01-20')).length, 2);
    });
    test('friendly names', () {
      final now = parseDay('2026-12-22');
      expect(friendlyDay(now, now: now), 'Today');
      expect(friendlyDay(parseDay('2026-12-21'), now: now), 'Yesterday');
      expect(friendlyDay(parseDay('2026-12-01'), now: now), '1 Dec');
      expect(friendlyDay(parseDay('2025-12-01'), now: now), '1 Dec 2025');
    });
  });
}
