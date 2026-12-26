import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/core/balances.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/money.dart';

import 'interest_check.dart';

/// Free until a day, then interest: the sums behind it.
Terms two(String until, {double rate = 2, bool monthly = true}) =>
    Terms(freeUntil: parseDay(until), rate: rate, monthly: monthly);

DatedLine bill(
  String id,
  String day,
  Map<String, int> paid,
  Map<String, int> owed, [
  Terms? terms,
  String cur = 'INR',
]) => DatedLine(
  id: id,
  date: parseDay(day),
  terms: terms,
  line: LedgerLine(amount: paid.values.fold(0, (a, b) => a + b), currency: cur, paid: paid, owed: owed),
);

DatedLine pays(String id, String day, String from, String to, int amount, {int settled = 0}) => DatedLine(
  id: id,
  date: parseDay(day),
  settled: settled,
  line: LedgerLine(amount: amount, currency: 'INR', paid: {from: amount}, owed: {to: amount}),
);

/// What each of them could be asked for on top, by [on].
Map<String, int> extra(List<DatedLine> lines, String on, {String cur = 'INR', String? holder}) {
  final i = groupInterest(lines, cur, asOf: parseDay(on), poolHolder: holder);
  return {
    for (final p in i.open.keys)
      if (i.unpaid(p) > 0) p: i.unpaid(p),
  };
}

void main() {
  group('one bill between two people', () {
    final dinner = bill('1', '2026-12-22', {'a': 200000}, {'a': 100000, 'b': 100000}, two('2027-01-05'));

    test('costs nothing up to and including the last free day', () {
      expect(extra([dinner], '2026-12-22'), isEmpty);
      expect(extra([dinner], '2027-01-05'), isEmpty);
    });

    test('is exactly the rate after each month, however long the month is', () {
      expect(extra([dinner], '2027-02-05'), {'b': 2000});
      expect(extra([dinner], '2027-03-05'), {'b': 4000});
      expect(extra([dinner], '2027-04-05'), {'b': 6000});
      expect(extra([dinner], '2028-01-05'), {'b': 24000});
    });

    test('counts whole rupees, and never too many', () {
      // Two percent of ₹1,000 over the 31 days is about 65 paise a day.
      expect(extra([dinner], '2027-01-06'), isEmpty);
      expect(extra([dinner], '2027-01-07'), {'b': 100});
      expect(extra([dinner], '2027-01-20'), {'b': 900});
    });

    test('paid in time costs nothing, however late you look', () {
      final paid = [dinner, pays('2', '2027-01-05', 'b', 'a', 100000)];
      expect(extra(paid, '2027-08-01'), isEmpty);
    });

    test('a payment written down late counts from the day it was made', () {
      expect(extra([dinner, pays('2', '2027-01-04', 'b', 'a', 100000)], '2027-06-01'), isEmpty);
      expect(extra([dinner, pays('2', '2027-01-07', 'b', 'a', 100000)], '2027-01-20'), {'b': 100});
    });

    test('money goes to the bill, and interest that is left no longer grows', () {
      final paid = [dinner, pays('2', '2027-02-05', 'b', 'a', 100000)];
      final left = groupInterest(paid, 'INR', asOf: parseDay('2027-02-20')).open['b']!.single;
      expect((left.left, left.interest), (0, 2000));
      // Half of it paid, so the rest costs half as much from here on.
      final half = [dinner, pays('2', '2027-02-05', 'b', 'a', 50000)];
      expect(extra(half, '2027-03-05'), {'b': 3000});
    });

    test('interest is gone once it is paid with the bill, or let go', () {
      expect(extra([dinner, pays('2', '2027-02-05', 'b', 'a', 100000, settled: 2000)], '2027-02-05'), isEmpty);
      // What isn't paid goes on. ₹400 at 2% for a month is ₹8.
      expect(extra([dinner, pays('2', '2027-02-05', 'b', 'a', 60000, settled: 2000)], '2027-03-05'), {'b': 800});
      expect(extra([dinner, pays('2', '2027-02-05', 'b', 'a', 60000, settled: 500)], '2027-02-05'), {'b': 1500});
      // Too much of it never turns into a debt the other way round.
      expect(extra([dinner, pays('2', '2027-02-05', 'b', 'a', 60000, settled: 900000)], '2027-02-05'), isEmpty);
    });

    test('nobody asks for what is left a month after all is paid', () {
      final paid = [dinner, pays('2', '2027-02-05', 'b', 'a', 100000)];
      expect(extra(paid, '2027-03-07'), {'b': 2000});
      expect(extra(paid, '2027-03-08'), isEmpty);
      // Small things in between don't start the month again.
      final milk = [
        for (final (n, d) in ['2027-02-15', '2027-02-25', '2027-03-06'].indexed)
          bill('m$n', d, {'b': 5000}, {'a': 5000}),
      ];
      expect(extra([...paid, ...milk], '2027-03-07'), {'b': 2000});
      expect(extra([...paid, ...milk], '2027-03-08'), isEmpty);
      // And it doesn't come back with the next bill.
      expect(
        extra([
          ...paid,
          bill('3', '2027-05-01', {'a': 50000}, {'b': 50000}),
        ], '2027-05-02'),
        isEmpty,
      );
    });

    test('never costs interest on interest, or more than the bill itself', () {
      expect(extra([dinner], '2030-01-05'), {'b': 72000});
      expect(extra([dinner], '2036-01-05'), {'b': 100000});
      // Also when part of it was paid in between.
      final part = [dinner, pays('2', '2027-02-05', 'b', 'a', 90000)];
      expect(extra(part, '2027-03-05'), {'b': 2200});
      expect(extra(part, '2090-01-05')['b'], lessThanOrEqualTo(100000));
      final big = bill('1', '2026-12-22', {'a': 123456700}, {'b': 123456700}, two('2027-01-05', rate: 5));
      expect(extra([big], '2036-01-05'), {'b': 123456700});
    });

    test('paying a day late costs a day', () {
      final big = bill('1', '2026-12-22', {'a': 10000000}, {'b': 10000000}, two('2027-01-05'));
      expect(extra([big], '2027-01-06'), {'b': 6400});
    });

    test('a yearly rate, also over a leap year', () {
      final one = bill('1', '2027-03-01', {'a': 1000000}, {'b': 1000000}, two('2027-03-01', rate: 12, monthly: false));
      expect(extra([one], '2028-03-01'), {'b': 120000});
      expect(extra([one], '2029-03-01'), {'b': 240000});
      expect(extra([one], '2027-08-31')['b'], closeTo(60000, 200));
    });

    test('dollars count in cents, yen in yen', () {
      final usd = bill('1', '2026-12-22', {'a': 5000}, {'b': 5000}, two('2027-01-05'), 'USD');
      expect(extra([usd], '2027-02-05', cur: 'USD'), {'b': 100});
      expect(extra([usd], '2027-01-10', cur: 'USD'), {'b': 16});
      final yen = bill('1', '2026-12-22', {'a': 5000}, {'b': 5000}, two('2027-01-05'), 'JPY');
      expect(extra([yen], '2027-02-05', cur: 'JPY'), {'b': 100});
    });
  });

  group('several bills', () {
    test('money clears the bill whose free time ends first', () {
      final lines = [
        bill('old', '2026-11-01', {'a': 50000}, {'b': 50000}),
        bill('later', '2026-12-01', {'a': 50000}, {'b': 50000}, two('2027-03-01')),
        bill('soon', '2026-12-10', {'a': 50000}, {'b': 50000}, two('2027-01-05')),
        pays('p', '2027-01-04', 'b', 'a', 50000),
      ];
      final open = groupInterest(lines, 'INR', asOf: parseDay('2027-02-05')).open['b']!;
      expect(open.map((p) => p.id), ['later', 'old']);
      expect(extra(lines, '2027-02-05'), isEmpty);
    });

    test('of two that end on the same day the dearest is cleared first', () {
      final lines = [
        bill('cheap', '2026-12-01', {'a': 50000}, {'b': 50000}, two('2027-01-05', rate: 1)),
        bill('dear', '2026-12-02', {'a': 50000}, {'b': 50000}, two('2027-01-05', rate: 3)),
        pays('p', '2027-01-04', 'b', 'a', 50000),
      ];
      expect(groupInterest(lines, 'INR', asOf: parseDay('2027-02-05')).open['b']!.single.id, 'cheap');
      expect(extra(lines, '2027-02-05'), {'b': 500});
    });

    test('the order they were written down in changes nothing', () {
      final lines = [
        bill('1', '2026-12-10', {'a': 900000}, {'a': 300000, 'b': 300000, 'c': 300000}, two('2027-01-05')),
        bill('2', '2026-12-10', {'b': 600000}, {'a': 200000, 'b': 200000, 'c': 200000}),
        bill('3', '2026-12-12', {'c': 300000}, {'a': 100000, 'b': 100000, 'c': 100000}, two('2026-12-31')),
        pays('4', '2027-01-20', 'c', 'a', 50000),
      ];
      final r = Random(3);
      final want = extra(lines, '2027-04-01');
      expect(want, isNotEmpty);
      for (var i = 0; i < 20; i++) {
        expect(extra([...lines]..shuffle(r), '2027-04-01'), want);
      }
    });

    test('a bill you pay for them counts like paying back', () {
      final lines = [
        bill('1', '2026-12-10', {'a': 100000}, {'b': 100000}, two('2027-01-05')),
        bill('2', '2027-01-03', {'b': 100000}, {'a': 100000}),
      ];
      expect(extra(lines, '2027-12-01'), isEmpty);
    });

    test('a bill dated later costs nothing yet', () {
      final lines = [
        bill('1', '2027-05-01', {'a': 100000}, {'b': 100000}, two('2027-01-05')),
      ];
      expect(extra(lines, '2027-04-30'), isEmpty);
      expect(groupInterest(lines, 'INR', asOf: parseDay('2027-04-30')).open['b']!.single.left, 100000);
      expect(extra(lines, '2027-06-05')['b'], greaterThan(0));
    });
  });

  group('in a group', () {
    // Asha paid the hotel, Bala the food, Chitra nothing.
    final trip = [
      bill('hotel', '2026-12-20', {'a': 900000}, {'a': 300000, 'b': 300000, 'c': 300000}, two('2027-01-05')),
      bill('food', '2026-12-21', {'b': 300000}, {'a': 100000, 'b': 100000, 'c': 100000}, two('2027-01-05')),
    ];

    test('everyone pays on what they owe overall', () {
      expect(extra(trip, '2027-02-05'), {'b': 2000, 'c': 8000});
    });

    test('someone in the middle, who owes as much as they are owed, pays nothing', () {
      final chain = [
        bill('1', '2026-12-20', {'a': 100000}, {'b': 100000}, two('2027-01-05')),
        bill('2', '2026-12-20', {'b': 100000}, {'c': 100000}, two('2027-01-05')),
      ];
      expect(extra(chain, '2027-02-05'), {'c': 2000});
    });

    test("other people's bills and payments never change yours", () {
      final before = extra(trip, '2027-03-05')['c'];
      final more = [
        ...trip,
        bill('cab', '2026-12-28', {'a': 80000}, {'b': 80000}, two('2027-01-05')),
        pays('p', '2027-01-20', 'b', 'a', 100000),
      ];
      expect(extra(more, '2027-03-05')['c'], before);
    });

    test('paying anyone the app suggests is as good as paying whoever paid the bill', () {
      final paid = [...trip, pays('p1', '2027-01-04', 'c', 'a', 400000), pays('p2', '2027-01-04', 'b', 'a', 100000)];
      expect(extra(paid, '2028-01-01'), isEmpty);
    });

    test('says how much each bill has cost each person', () {
      final i = groupInterest(trip, 'INR', asOf: parseDay('2027-02-05'));
      expect(i.soFar['hotel'], {'b': 2000, 'c': 6000});
      expect(i.soFar['food'], {'c': 2000});
    });

    test('bills from the trip pool stay free', () {
      final lines = [
        bill('in', '2026-12-01', {'a': 100000}, {poolId: 100000}),
        bill('1', '2026-12-20', {poolId: 90000}, {'a': 30000, 'b': 30000, 'c': 30000}, two('2027-01-05')),
      ];
      expect(extra(lines, '2027-06-05', holder: 'c'), isEmpty);
    });
  });

  test('for any group: only those who owe have it, it never runs backwards, and paying it all ends it', () {
    final r = Random(11);
    for (var round = 0; round < 250; round++) {
      final people = ['a', 'b', 'c', 'd', 'e'].take(2 + r.nextInt(4)).toList();
      final start = DateTime(2026, 1 + r.nextInt(12), 1 + r.nextInt(28));
      final lines = <DatedLine>[];
      for (var i = 0; i < 3 + r.nextInt(12); i++) {
        final day = addDays(start, r.nextInt(200));
        if (r.nextInt(3) == 0) {
          final two = [...people]..shuffle(r);
          lines.add(pays('$i', dayKey(day), two[0], two[1], (1 + r.nextInt(300)) * 100));
          continue;
        }
        final amount = 1 + r.nextInt(500000);
        final w = [for (final _ in people) r.nextInt(4)];
        final sum = w.fold(0, (a, b) => a + b);
        if (sum == 0) continue;
        final owed = <String, int>{};
        var left = amount;
        for (final (n, p) in people.indexed) {
          final v = n == people.length - 1 ? left : amount * w[n] ~/ sum;
          owed[p] = v;
          left -= v;
        }
        final t = r.nextInt(4) == 0
            ? null
            : Terms(freeUntil: addDays(day, r.nextInt(40)), rate: (1 + r.nextInt(10)) / 2, monthly: r.nextBool());
        lines.add(bill('$i', dayKey(day), {people[r.nextInt(people.length)]: amount}, owed, t));
      }
      final net = netBalances(lines.map((l) => l.line), 'INR');
      final before = <String, int>{};
      for (final after in [200, 230, 260, 400]) {
        final i = groupInterest(lines, 'INR', asOf: addDays(start, after));
        for (final p in people) {
          final x = i.unpaid(p);
          expect(x % 100, 0, reason: 'whole rupees');
          if ((net[p] ?? 0) < 0) {
            expect(x, greaterThanOrEqualTo(before[p] ?? 0));
            before[p] = x;
            // What is open is exactly what the balance says.
            if (i.open.containsKey(p)) expect(i.open[p]!.fold(0, (a, x) => a + x.left), -net[p]!, reason: p);
          } else {
            expect((i.open[p] ?? const []).every((x) => x.left == 0), isTrue);
          }
        }
      }
      // Everyone pays what the app suggests on day 250, with the interest.
      final day = addDays(start, 250);
      final now = groupInterest(lines, 'INR', asOf: day);
      final asked = <String>{};
      final paid = [
        ...lines,
        for (final (n, d) in simplifyDebts(net).indexed)
          pays('z$n', dayKey(day), d.from, d.to, d.amount, settled: asked.add(d.from) ? now.unpaid(d.from) : 0),
      ];
      for (final after in [250, 251, 700]) {
        final i = groupInterest(paid, 'INR', asOf: addDays(start, after));
        for (final d in simplifyDebts(net)) {
          expect(i.unpaid(d.from), 0, reason: 'round $round, day $after');
        }
      }
    }
  });

  test('agrees with a second calculation, made in another way', () {
    final r = Random(23);
    var compared = 0, asking = 0;
    for (var round = 0; round < 120; round++) {
      final people = ['a', 'b', 'c', 'd', 'e'].take(2 + r.nextInt(4)).toList();
      final start = DateTime(2026, 1 + r.nextInt(12), 1 + r.nextInt(28));
      final lines = <DatedLine>[];
      for (var i = 0; i < 2 + r.nextInt(14); i++) {
        final day = addDays(start, r.nextInt(170));
        if (r.nextInt(4) == 0) {
          final two = [...people]..shuffle(r);
          final settled = r.nextInt(3) == 0 ? (1 + r.nextInt(40)) * 100 : 0;
          lines.add(pays('p$i', dayKey(day), two[0], two[1], 1 + r.nextInt(300000), settled: settled));
          continue;
        }
        final amount = 1 + r.nextInt(400000);
        final paid = allocate(amount, {
          for (final p in people) p: 0,
          people[r.nextInt(people.length)]: 1 + r.nextInt(4),
        });
        final owed = allocate(amount, {for (final p in people) p: r.nextInt(4), people[r.nextInt(people.length)]: 1});
        var terms = r.nextInt(5) == 0
            ? null
            : Terms(freeUntil: addDays(day, r.nextInt(45)), rate: (1 + r.nextInt(10)) / 2, monthly: r.nextInt(6) != 0);
        if (r.nextInt(6) == 0) terms = terms?.joining([people.last], addDays(day, 60));
        lines.add(
          bill('b$i', dayKey(day), paid..removeWhere((_, v) => v == 0), owed..removeWhere((_, v) => v == 0), terms),
        );
      }
      for (final after in [60, 200, 215, 420]) {
        final day = addDays(start, after), app = groupInterest(lines, 'INR', asOf: day);
        for (final p in people) {
          final steps = [
            for (final l in lines)
              Step(
                l.id,
                l.date,
                l.line.net[p] ?? 0,
                terms: l.terms?.of(p),
                interest: l.line.paid.containsKey(p) ? l.settled : 0,
              ),
          ];
          final want = asked(steps, day);
          compared++;
          if (want > 0) asking++;
          expect(app.unpaid(p), want, reason: 'round $round, day $after, $p');
        }
      }
    }
    expect((compared > 1200, asking > 300), (true, true), reason: '$compared, $asking');
  });

  test('someone who joins an old bill gets time of their own', () {
    final hotel = bill(
      '1',
      '2026-01-01',
      {'a': 90000},
      {'a': 30000, 'b': 30000, 'c': 30000},
      two('2026-01-31').joining(['c'], parseDay('2026-03-17')),
    );
    expect(extra([hotel], '2026-03-17'), {'b': 900});
    expect(extra([hotel], '2026-04-17'), {'b': 1500, 'c': 600});
    // Never less time than everyone else.
    expect(two('2026-01-31').joining(['c'], parseDay('2026-01-10')), two('2026-01-31'));
    final kept = Terms.from(hotel.terms!.toMap())!;
    expect((dayKey(kept.of('c').freeUntil), dayKey(kept.of('b').freeUntil)), ('2026-03-17', '2026-01-31'));
  });

  group('your own notes', () {
    LoanEvent ev(int n, LoanKind kind, int amount, String day, [Terms? terms]) =>
        LoanEvent(id: '$n', kind: kind, amount: amount, date: parseDay(day), order: n, terms: terms);

    test('are free first as well', () {
      final loan = ev(1, LoanKind.lent, 500000, '2026-12-01', two('2026-12-31'));
      expect(summariseLoans([loan], 'INR', asOf: parseDay('2026-12-31')).balance, 500000);
      final s = summariseLoans([loan], 'INR', asOf: parseDay('2027-01-31'));
      expect((s.balance, s.interest, s.open.single.interest), (510000, 10000, 10000));
    });

    test('money covers the interest first, so paying it every month leaves the loan as it was', () {
      final events = [ev(1, LoanKind.lent, 10000000, '2026-01-01', two('2026-01-01'))];
      for (var m = 1; m <= 12; m++) {
        events.add(ev(1 + m, LoanKind.gotBack, 200000, dayKey(addMonths(parseDay('2026-01-01'), m))));
      }
      expect(summariseLoans(events, 'INR', asOf: parseDay('2027-01-01')).balance, 10000000);
    });

    test('and go on growing for as long as nobody pays', () {
      final loan = ev(1, LoanKind.borrowed, 100000, '2020-01-01', two('2020-01-01', rate: 24, monthly: false));
      expect(summariseLoans([loan], 'INR', asOf: parseDay('2026-01-01')).balance, -244000);
    });
  });

  group('in words', () {
    final now = parseDay('2026-12-24');
    test('before, after, and from the start', () {
      expect(two('2027-01-05').text(now: now), 'Free until 5 Jan, then 2% a month');
      expect(two('2026-12-30').text(now: now), 'Free until 30 Dec, then 2% a month');
      expect(two('2026-12-01').text(now: now), 'Was free until 1 Dec, now 2% a month');
      expect(two('2026-12-01', rate: 12, monthly: false).text(now: now, start: parseDay('2026-12-01')), '12% a year');
      expect(const UsualTerms(freeDays: 10, rate: 1.5).text, 'Free for 10 days, then 1.5% a month');
      expect(const UsualTerms(rate: 2).text, 'Free for a month, then 2% a month');
      expect(const UsualTerms(freeDays: 60, rate: 2).text, 'Free for 2 months, then 2% a month');
      expect(UsualTerms(until: addDays(today(), 40), rate: 2).text, startsWith('Free until '));
      expect(const UsualTerms(freeDays: 1, rate: 2).text, 'Free for 1 day, then 2% a month');
    });

    test('saved and read back, and nothing silly is let in', () {
      final t = two('2027-01-05', rate: 2.5);
      expect(Terms.from(t.toMap()), t);
      expect(Terms.from({'freeUntil': '2027-01-05', 'rate': 400, 'per': 'month'})!.rate, 5);
      expect(Terms.from({'freeUntil': '2027-01-05', 'rate': 90, 'per': 'year'}, private: true)!.rate, 90);
      for (final bad in [
        null,
        'x',
        <String, Object>{},
        {'freeUntil': '2027-01-05'},
        {'freeUntil': '2027-01-05', 'rate': 0},
        {'freeUntil': '2027-01-05', 'rate': -2},
        {'freeUntil': '2027-01-05', 'rate': double.nan},
        {'freeUntil': 5, 'rate': 2},
      ]) {
        expect(Terms.from(bad), isNull, reason: '$bad');
      }
      expect(UsualTerms.from({'freeDays': 10, 'rate': 2, 'per': 'month'}), const UsualTerms(freeDays: 10, rate: 2));
      expect(UsualTerms.from({'freeDays': -1, 'rate': 2}), isNull);
      final day = UsualTerms(until: parseDay('2027-01-15'), rate: 2);
      expect(UsualTerms.from(day.toMap()), day);
    });

    test('one day for all bills still leaves a week for new ones', () {
      final usual = UsualTerms(until: parseDay('2027-01-15'), rate: 2);
      expect(dayKey(usual.startingOn(parseDay('2026-12-24')).freeUntil), '2027-01-15');
      expect(dayKey(usual.startingOn(parseDay('2027-01-12')).freeUntil), '2027-01-19');
      expect(dayKey(usual.startingOn(parseDay('2027-03-01')).freeUntil), '2027-03-08');
      expect(
        dayKey(const UsualTerms(freeDays: 10, rate: 2).startingOn(parseDay('2027-03-01')).freeUntil),
        '2027-03-11',
      );
    });
  });

  test('a broken date from long ago does not freeze the app', () {
    final w = Stopwatch()..start();
    final line = bill('1', '0001-01-01', {'a': 100000}, {'b': 100000}, two('0001-01-01'));
    expect(extra([line], '2026-12-24')['b'], greaterThan(0));
    expect(w.elapsedMilliseconds, lessThan(500));
  });
}
