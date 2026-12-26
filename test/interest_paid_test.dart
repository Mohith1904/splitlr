import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/money.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/ui/balances_tile.dart';
import 'package:splitlr/ui/kit.dart' show PaperRain;
import 'package:splitlr/ui/prefill.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// Paying with interest in it, and changing that payment later: what is left, and what the
/// pages say about it.
void main() {
  setUpAll(loadFonts);

  GoRouter router(WidgetTester t) => GoRouter.of(t.element(find.byType(Shell)));
  ProviderContainer app(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(Shell)));
  Ledger ledger(WidgetTester t) => app(t).read(ledgerProvider);
  Future<void> go(WidgetTester t, String path, {Object? extra}) async {
    unawaited(router(t).push(path, extra: extra));
    await settle(t);
  }

  Future<void> tap(WidgetTester t, Finder what, {int frames = 6}) async {
    await t.ensureVisible(what);
    await settle(t, frames: 2);
    await t.tap(what);
    await settle(t, frames: frames);
  }

  String amount(WidgetTester t) => t.widget<EditableText>(find.byType(EditableText).first).controller.text;

  /// Asha (you), Bela and Cato in one flat.
  late Person bela, cato;
  late String gid, me, b, c;
  GroupBook book(WidgetTester t) => app(t).read(bookProvider(gid))!;
  Future<void> flat(WidgetTester t) async {
    await openApp(t);
    await t.runAsync(() async {
      final l = ledger(t);
      bela = await l.addPerson('Bela');
      cato = await l.addPerson('Cato');
      gid = await l.createGroup(
        name: 'Flat',
        kind: GroupKind.home,
        currency: 'INR',
        members: [
          NewMember('Bela', person: bela),
          NewMember('Cato', person: cato),
        ],
      );
      final g = await l.loadGroup(gid);
      me = g.memberOf('local')!.id;
      b = g.members.values.firstWhere((m) => m.name == 'Bela').id;
      c = g.members.values.firstWhere((m) => m.name == 'Cato').id;
    });
    await settle(t);
  }

  /// A bill one of them paid for somebody else, with interest for the last two months.
  Future<void> bill(WidgetTester t, String payer, String ower, num sum, {bool interest = true}) async {
    await t.runAsync(
      () => ledger(t).saveEntry(
        book(t).group,
        Entry(
          id: '',
          groupId: gid,
          kind: EntryKind.expense,
          title: 'Rent',
          amount: (sum * 100).round(),
          currency: 'INR',
          date: addMonths(today(), -3),
          paid: {payer: (sum * 100).round()},
          owed: {ower: (sum * 100).round()},
          terms: interest ? Terms(freeUntil: addMonths(today(), -2), rate: 2) : null,
        ),
      ),
    );
    await settle(t);
  }

  Entry payment(WidgetTester t) => book(t).entries.firstWhere((e) => !e.isExpense);
  String money(int minor) => formatMoney(minor, 'INR');
  Standing standing(WidgetTester t) {
    final s = app(t).read(standingsProvider(Kind.all));
    return [...s.owe, ...s.owed].single;
  }

  testWidgets('interest the other way comes off what is paid', (t) async {
    await flat(t);
    await bill(t, me, b, 1000);
    final (_, x) = book(t).between(b, me);
    expect(x, greaterThan(0));
    for (final (kind, sum) in [(LoanKind.borrowed, 500000 - 100000 - x), (LoanKind.lent, 500000 + 100000 + x)]) {
      late String id;
      await t.runAsync(() async {
        id = await ledger(t)
            .saveLoan(Loan(id: '', personId: bela.id, kind: kind, amount: 500000, currency: 'INR', date: today()));
      });
      await settle(t);
      final s = standing(t);
      expect(s.whole.abs(), sum);
      expect(standingNote(s)?.$1, '${kind == LoanKind.lent ? '+' : '−'} ${money(x)} interest');
      await t.runAsync(() async {
        final loan = app(t).read(loansProvider).firstWhere((l) => l.id == id);
        await ledger(t).setLoanDeleted(loan, true);
      });
      await settle(t);
    }

    // Asked how much it was, both sums are right.
    await t.runAsync(
      () => ledger(t).saveLoan(
        Loan(id: '', personId: bela.id, kind: LoanKind.borrowed, amount: 500000, currency: 'INR', date: today()),
      ),
    );
    await settle(t);
    await go(t, '/people/p-${bela.id}');
    await tap(t, find.text("I've paid"));
    expect(find.text(money(500000 - 100000 - x)), findsOneWidget);
    expect(find.text('Interest waived'), findsOneWidget, reason: 'she owes it to me');
    await tap(t, find.text('With interest'), frames: 12);
    expect(find.textContaining('Paid Bela ${money(500000 - 100000 - x)}'), findsOneWidget);
    expect([book(t).mine, book(t).myInterest], [0, isEmpty]);
    await closeApp(t);
  });

  testWidgets('a changed payment is shared out like a new one', (t) async {
    await flat(t);
    await bill(t, me, b, 1000);
    await bill(t, me, c, 1500, interest: false);
    final (_, x) = book(t).between(b, me);

    // The bills alone, and only later that the interest was in it too.
    await go(t, '/groups/$gid/settle?from=$b&to=$me');
    await tap(t, find.bySemanticsLabel('Another amount').first);
    await t.enterText(find.byType(EditableText).first, '1000');
    await settle(t);
    await tap(t, find.text('Mark as paid'), frames: 14);
    expect((payment(t).amount, payment(t).interest), (100000, 0));
    Future<void> edit() => go(t, '/groups/$gid/settle?edit=${payment(t).id}');
    await edit();
    await tap(t, find.text('with interest'));
    await tap(t, find.text('Save'), frames: 12);
    expect((payment(t).amount, payment(t).interest), (100000, x));
    expect(book(t).between(b, me), (0, 0));

    // Only a note: what it was for stays as it is.
    await edit();
    await tap(t, find.text('Note'));
    await t.enterText(find.byType(EditableText).last, 'At the station');
    await settle(t);
    await tap(t, find.text('Done'));
    await tap(t, find.text('Save'), frames: 12);
    expect((payment(t).amount, payment(t).interest, payment(t).note), (100000, x, 'At the station'));

    // It was Cato all along, who has no interest to pay.
    await edit();
    await tap(t, find.bySemanticsLabel(RegExp('Bela')).first);
    await tap(t, find.text('Cato').last);
    await tap(t, find.text('Save'), frames: 12);
    expect((payment(t).amount, payment(t).interest), (100000 + x, 0));
    expect(book(t).between(c, me), (50000 - x, 0));
    expect(book(t).between(b, me), (100000, x));
    await closeApp(t);
  });

  testWidgets('interest that was let go is asked for again when only a part was paid', (t) async {
    await flat(t);
    await bill(t, me, b, 1000);
    final (_, x) = book(t).between(b, me);
    await go(t, '/groups/$gid/settle?from=$b&to=$me');
    expect(find.text(money(100000 + x)), findsWidgets, reason: 'the address alone starts with all of it');
    await tap(t, find.text('without'));
    expect(find.text('${money(x)} interest waived'), findsOneWidget);
    await tap(t, find.text('Mark as paid'), frames: 14);
    expect((payment(t).amount, payment(t).letGo), (100000, x));

    await go(t, '/groups/$gid/settle?edit=${payment(t).id}');
    expect(find.text('${money(x)} interest waived'), findsOneWidget);
    await tap(t, find.bySemanticsLabel('Another amount').first);
    await t.enterText(find.byType(EditableText).first, '400');
    await settle(t);
    expect(find.text('without interest'), findsOneWidget);
    await tap(t, find.text('Save'), frames: 12);
    expect((payment(t).amount, payment(t).letGo), (40000, 0));
    expect(book(t).between(b, me).$2, greaterThan(0));
    await closeApp(t);
  });

  testWidgets('nothing is celebrated while your interest is open', (t) async {
    await flat(t);
    await bill(t, c, me, 1000);
    final (_, x) = book(t).between(me, c);
    await go(t, '/groups/$gid/settle');
    await tap(t, find.text('without'));
    expect(find.text('${money(x)} interest stays open'), findsOneWidget);
    await tap(t, find.text('Already paid'), frames: 14);
    expect(find.text('Payment recorded'), findsOneWidget);
    expect(find.byType(PaperRain), findsNothing);
    expect(book(t).isSettled, isTrue);
    expect(book(t).myInterest.single.amount, x);
    await settle(t, frames: 60);

    // Now the rest of it, and that is the end.
    await go(t, '/groups/$gid/settle');
    await tap(t, find.text('Already paid'), frames: 14);
    expect(book(t).myInterest, isEmpty);
    expect(find.textContaining('settled with everyone'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('getting back from someone who sees new entries counts their interest', (t) async {
    await openApp(t);
    late Person p;
    late Group g;
    await t.runAsync(() async {
      final l = ledger(t);
      p = await l.addPerson('Bela');
      await l.editPerson(p, open: true);
      g = await l.loadGroup(await l.directWith(p, const []));
      final mine = g.memberOf('local')!.id, theirs = g.members.keys.firstWhere((k) => k != mine);
      await l.saveEntry(
        g,
        Entry(
          id: '',
          groupId: g.id,
          kind: EntryKind.expense,
          title: 'Rent',
          amount: 100000,
          currency: 'INR',
          date: addMonths(today(), -3),
          paid: {mine: 100000},
          owed: {theirs: 100000},
          terms: Terms(freeUntil: addMonths(today(), -2), rate: 2),
        ),
      );
    });
    await settle(t);
    GroupBook two() => app(t).read(bookProvider(g.id))!;
    final x = two().interest.unpaid(two().other!.id);
    expect(x, greaterThan(0));
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    expect(amount(t), typedAmount(100000 + x, 'INR'));
    expect(find.text('with ${money(x)} interest'), findsOneWidget);
    await t.enterText(find.byType(EditableText).first, '1000');
    await settle(t);
    expect(find.text('without interest'), findsOneWidget);
    await tap(t, find.text('all of it'));
    await tap(t, find.text('Save and show Bela'), frames: 14);
    final e = two().entries.firstWhere((e) => !e.isExpense);
    expect((e.amount, e.interest), (100000, x));
    expect([two().mine, two().myInterest], [0, isEmpty]);
    await closeApp(t);
  });

  testWidgets('interest a later payment has covered is not asked for again', (t) async {
    await flat(t);
    late String first;
    await t.runAsync(() async {
      final l = ledger(t), g = book(t).group;
      await l.saveEntry(
        g,
        Entry(
          id: '',
          groupId: gid,
          kind: EntryKind.expense,
          title: 'Rent',
          amount: 1000000,
          currency: 'INR',
          date: addDays(today(), -100),
          paid: {me: 1000000},
          owed: {b: 1000000},
          terms: Terms(freeUntil: addDays(today(), -90), rate: 5),
        ),
      );
      Entry pay(int sum, int ago, int interest) =>
          paymentEntry(g, from: b, to: me, amount: sum, date: addDays(today(), -ago), interest: interest);
      first = await l.saveEntry(g, pay(500000, 30, 0));
      await l.saveEntry(g, pay(500000, 10, 115000));
    });
    await settle(t);
    expect([book(t).mine, book(t).myInterest], [0, isEmpty]);
    // The first one was really a thousand more.
    await go(t, '/groups/$gid/settle?edit=$first');
    await tap(t, find.text(money(500000)).first);
    await t.enterText(find.byType(EditableText).first, '6000');
    await settle(t);
    expect(find.textContaining('interest'), findsNothing);
    await tap(t, find.text('Save'), frames: 12);
    expect(book(t).mine, -100000);
    expect(book(t).entries.firstWhere((e) => e.id == first).interest, 0);
    // The same for one that was never written down.
    expect(book(t).between(b, me, paidOn: addDays(today(), -40)).$2, 0);
    await closeApp(t);
  });

  testWidgets('interest that turns the sum around stays open on both sides', (t) async {
    await openApp(t);
    late Person p;
    late String a, z;
    await t.runAsync(() async {
      final l = ledger(t);
      p = await l.addPerson('Bela');
      Future<String> group(String name, int sum, double rate, {required bool mine}) async {
        final id = await l.createGroup(
          name: name,
          kind: GroupKind.home,
          currency: 'INR',
          members: [NewMember('Bela', person: p)],
        );
        final g = await l.loadGroup(id), me = g.memberOf('local')!.id;
        final her = g.members.keys.firstWhere((k) => k != me);
        await l.saveEntry(
          g,
          Entry(
            id: '',
            groupId: id,
            kind: EntryKind.expense,
            title: 'Rent',
            amount: sum,
            currency: 'INR',
            date: addMonths(today(), -3),
            paid: {mine ? me : her: sum},
            owed: {mine ? her : me: sum},
            terms: Terms(freeUntil: addMonths(today(), -2), rate: rate),
          ),
        );
        return id;
      }

      a = await group('Flat', 1000000, 1, mine: true);
      z = await group('Trip', 990000, 5, mine: false);
    });
    await settle(t);
    final s = standing(t);
    expect((s.exact, s.whole < 0), (10000, true));
    await go(t, '/people/p-${p.id}');
    await tap(t, find.text('They paid'), frames: 14);
    for (final id in [a, z]) {
      final e = app(t).read(bookProvider(id))!.entries.firstWhere((e) => !e.isExpense);
      expect((e.interest, e.letGo), (0, 0), reason: 'nobody was asked');
      expect(app(t).read(bookProvider(id))!.myInterest, isNotEmpty);
    }
    await closeApp(t);
  });

  testWidgets('a payment in another currency is as it was, not all of it', (t) async {
    await flat(t);
    await bill(t, me, b, 10000, interest: false);
    late String id;
    await t.runAsync(() async {
      id = await ledger(t).saveEntry(
        book(t).group,
        Entry(
          id: '',
          groupId: gid,
          kind: EntryKind.payment,
          title: 'Payment',
          amount: 2000,
          currency: 'USD',
          rate: 90,
          date: today(),
          paid: {b: 2000},
          owed: {me: 2000},
        ),
      );
    });
    await settle(t);
    await go(t, '/groups/$gid/settle?edit=$id');
    expect(find.text('as it was'), findsOneWidget);
    expect(find.text('all of it'), findsNothing);
    await closeApp(t);
  });

  testWidgets('interest by an earlier day, however long ago', (t) async {
    await flat(t);
    final from = addDays(today(), -80);
    await t.runAsync(
      () => ledger(t).saveEntry(
        book(t).group,
        Entry(
          id: '',
          groupId: gid,
          kind: EntryKind.expense,
          title: 'Rent',
          amount: 1000000,
          currency: 'INR',
          date: from,
          paid: {me: 1000000},
          owed: {b: 1000000},
          terms: Terms(freeUntil: from, rate: 5),
        ),
      ),
    );
    await settle(t);
    // Nothing is let go in between, only because it's written down late.
    var last = 0;
    for (final ago in [79, 60, 50, 32, 31, 30, 29, 10, 0]) {
      final (owed, extra) = book(t).between(b, me, paidOn: addDays(today(), -ago));
      expect((owed, extra >= last), (1000000, true), reason: '$ago days ago');
      last = extra;
    }
    final (_, then) = book(t).between(b, me, paidOn: addDays(today(), -50));
    expect(then, greaterThan(0));
    await t.runAsync(
      () => ledger(t).saveEntry(
        book(t).group,
        paymentEntry(book(t).group, from: b, to: me, amount: 1000000, date: addDays(today(), -50), interest: then),
      ),
    );
    await settle(t);
    expect([book(t).mine, book(t).myInterest], [0, isEmpty]);
    // A day later it is a little more, and it's still the same money.
    final base = book(t).without(payment(t)), later = addDays(today(), -49);
    expect(base.interestIn(1000000 + then, b, me, paidOn: later), then);
    expect(base.interestIn(1000000 + then + 100000, b, me, paidOn: later), base.between(b, me, paidOn: later).$2);
    await closeApp(t);
  });

  testWidgets('interest stays in a payment when the fewest payments name somebody else', (t) async {
    await flat(t);
    await bill(t, me, b, 1000);
    final (_, x) = book(t).between(b, me);
    await go(t, '/groups/$gid/settle?from=$b&to=$me');
    await tap(t, find.text('Mark as paid'), frames: 14);
    await bill(t, c, me, 1000, interest: false);
    final base = book(t).without(payment(t));
    expect(base.debts.where((d) => d.from == b).single.to, c, reason: 'she would pay Cato by now');
    final yesterday = addDays(today(), -1);
    final less = base.interestIn(100000 + x, b, me, paidOn: yesterday);
    expect(less, inInclusiveRange(x - 200, x));
    await go(t, '/groups/$gid/settle?edit=${payment(t).id}');
    expect(find.text('with ${money(x)} interest'), findsOneWidget);
    await tap(t, find.text('Paid today'));
    if (yesterday.month != today().month) await tap(t, find.byTooltip('Previous month'));
    await t.tap(find.text('${yesterday.day}').last);
    await settle(t);
    await t.tap(find.text('OK'));
    await settle(t);
    expect(find.text('with ${money(less)} interest'), findsOneWidget);
    await tap(t, find.text('Save'), frames: 12);
    expect((payment(t).interest, payment(t).handed), (less, 100000 + x));
    expect(book(t).myInterest, isEmpty);
    await closeApp(t);
  });

  testWidgets('interest alone, or from somebody who is ahead by now, goes by the day too', (t) async {
    await flat(t);
    await bill(t, me, b, 1000);
    final early = addDays(today(), -25);
    final (_, then) = book(t).between(b, me, paidOn: early);
    final (_, x) = book(t).between(b, me);
    expect(then, lessThan(x));
    // Only the interest is left.
    await t.runAsync(
      () =>
          ledger(t)
              .saveEntry(book(t).group, paymentEntry(book(t).group, from: b, to: me, amount: 100000, date: today())),
    );
    await settle(t);
    expect(book(t).between(b, me), (0, x));
    expect(book(t).between(b, me, paidOn: early), (0, then));
    // She paid it all, and later something for you.
    await t.runAsync(() => ledger(t).setEntryDeleted(book(t).group, payment(t), true));
    await settle(t);
    await bill(t, b, me, 3000, interest: false);
    expect(book(t).interestIn(100000 + x, b, me, paidOn: early), lessThanOrEqualTo(then));
    await closeApp(t);
  });

  testWidgets('without its interest means without it, also for one that is written down', (t) async {
    await flat(t);
    await bill(t, me, b, 1000);
    final (_, x) = book(t).between(b, me);
    await t.runAsync(
      () =>
          ledger(t)
              .saveEntry(book(t).group, paymentEntry(book(t).group, from: b, to: me, amount: 100000, date: today())),
    );
    await settle(t);
    await go(t, '/groups/$gid/settle?edit=${payment(t).id}');
    await tap(t, find.text('without'));
    expect(find.text('${money(x)} interest waived'), findsOneWidget);
    await tap(t, find.text('Save'), frames: 12);
    expect((payment(t).amount, payment(t).letGo), (100000, x));
    expect(book(t).myInterest, isEmpty);
    await closeApp(t);
  });

  testWidgets('interest is named for each currency, and not at all when it evens itself out', (t) async {
    await flat(t);
    await bill(t, me, b, 2000);
    await bill(t, me, b, 500, interest: false);
    final (_, x) = book(t).between(b, me);
    await t.runAsync(
      () => ledger(t)
          .saveLoan(Loan(id: '', personId: bela.id, kind: LoanKind.lent, amount: 2000, currency: 'USD', date: today())),
    );
    await settle(t);
    expect(standing(t).currency, isNull);
    expect(standingNote(standing(t))?.$1, '+ ${money(x)} interest');
    // The same the other way round in another group.
    await t.runAsync(() async {
      final l = ledger(t);
      final goa = await l.loadGroup(
        await l.createGroup(
          name: 'Goa',
          kind: GroupKind.trip,
          currency: 'INR',
          members: [NewMember('Bela', person: bela)],
        ),
      );
      final mine = goa.memberOf('local')!.id, hers = goa.members.keys.firstWhere((k) => k != mine);
      await l.saveEntry(
        goa,
        Entry(
          id: '',
          groupId: goa.id,
          kind: EntryKind.expense,
          title: 'Hotel',
          amount: 200000,
          currency: 'INR',
          date: addMonths(today(), -3),
          paid: {hers: 200000},
          owed: {mine: 200000},
          terms: Terms(freeUntil: addMonths(today(), -2), rate: 2),
        ),
      );
    });
    await settle(t);
    expect(standing(t).sums, {'INR': 50000, 'USD': 2000});
    expect(standing(t).parts.where((p) => p.interest > 0), hasLength(2));
    expect(standingNote(standing(t))?.$1 ?? '', isNot(contains('interest')));
    await closeApp(t);
  });

  testWidgets('two currencies: it asks about the interest, and reminds of both', (t) async {
    await flat(t);
    await bill(t, me, b, 1000);
    final (_, x) = book(t).between(b, me);
    await t.runAsync(
      () => ledger(t)
          .saveLoan(Loan(id: '', personId: bela.id, kind: LoanKind.lent, amount: 2000, currency: 'USD', date: today())),
    );
    await settle(t);
    await go(t, '/people/p-${bela.id}');
    await tap(t, find.text('Remind'));
    final said = t.widget<EditableText>(find.byType(EditableText).last).controller.text;
    expect(said, allOf(contains('₹1,000'), contains(r'$20')));
    await t.tapAt(const Offset(20, 40));
    await settle(t);
    await tap(t, find.text('They paid'));
    expect(find.textContaining(money(100000 + x)), findsOneWidget);
    await tap(t, find.text('Interest waived'), frames: 12);
    expect((payment(t).amount, payment(t).interest, payment(t).letGo), (100000, 0, x));
    await closeApp(t);
  });

  testWidgets('activity says what changed hands', (t) async {
    await flat(t);
    await bill(t, me, b, 1000);
    final (_, x) = book(t).between(b, me);
    await go(t, '/groups/$gid/settle?from=$b&to=$me');
    await tap(t, find.text('Mark as paid'), frames: 14);
    final paid = payment(t);
    await t.runAsync(() => ledger(t).setEntryDeleted(book(t).group, paid, true));
    await settle(t);
    final gone = app(t).read(activityProvider(gid)).value!.firstWhere((a) => a.type == 'deleted');
    expect(gone.amount, 100000 + x);
    expect(
      describeChanges(
        book(t).group,
        paid,
        paymentEntry(
          book(t).group,
          from: b,
          to: me,
          amount: 100000 + 1100,
          date: paid.date,
          method: 'upi',
          interest: x,
        ),
      ).first,
      '${money(100000 + x)} → ${money(101100 + x)}',
    );
    await closeApp(t);
  });

  test('less than a rupee of interest is never asked for', () {
    final day = addDays(today(), -60);
    final g = Group(
      id: 'g',
      name: 'G',
      kind: GroupKind.trip,
      currency: 'INR',
      uids: const ['u'],
      members: const {
        'a': Member(id: 'a', name: 'A', uid: 'u'),
        'b': Member(id: 'b', name: 'B'),
      },
    );
    Entry line(String id, EntryKind kind, String from, String to, int sum, DateTime date, {int interest = 0}) => Entry(
      id: id,
      groupId: 'g',
      kind: kind,
      title: id,
      amount: sum,
      currency: 'INR',
      date: date,
      paid: {from: sum},
      owed: {to: sum},
      interest: interest,
      terms: kind == EntryKind.expense && date == day ? Terms(freeUntil: day, rate: 3) : null,
    );
    final first = GroupBook(g, [line('1', EntryKind.expense, 'b', 'a', 33333, day)], 'u');
    final (owed, extra) = first.between('a', 'b');
    expect((owed, extra > 100), (33333, true));
    // A round sum, a few paise short of all of it.
    final rest = GroupBook(g, [
      ...first.entries,
      line('2', EntryKind.payment, 'a', 'b', 33333, today(), interest: extra - 33),
      line('3', EntryKind.expense, 'b', 'a', 30000, today()),
    ], 'u');
    expect(rest.interest.unpaid('a'), 33);
    expect(rest.interestNote('a'), isNull);
    expect(rest.between('a', 'b'), (30000, 0));
  });

  testWidgets('dollars are no part of rupees, and a payment keeps saying nothing about how', (t) async {
    await openApp(t);
    late Person p;
    late String gid, id;
    await t.runAsync(() async {
      final l = ledger(t);
      p = await l.addPerson('Bela');
      await l.saveLoan(
        Loan(id: '', personId: p.id, kind: LoanKind.lent, amount: 50000, currency: 'INR', date: today()),
      );
      final g = await l.loadGroup(await l.directWith(p, const []));
      gid = g.id;
      id = await l.showNew(
        person: p,
        group: g,
        loan: Loan(id: '', personId: p.id, kind: LoanKind.gotBack, amount: 40000, currency: 'INR', date: today()),
      );
    });
    await settle(t);
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    await tap(t, find.text('₹').first);
    await t.tap(find.text('US dollar'));
    await settle(t);
    await t.enterText(find.byType(EditableText).first, '5');
    await settle(t);
    expect(find.text('all of it'), findsOneWidget);
    expect(find.text('a part'), findsNothing);
    expect(find.text('amount'), findsOneWidget);
    await tap(t, find.byTooltip('Close'));
    await tap(t, find.text('Leave'));

    await go(t, '/groups/$gid/settle?edit=$id');
    await tap(t, find.text(money(40000)).first);
    await t.enterText(find.byType(EditableText).first, '450');
    await settle(t);
    await tap(t, find.text('Save'), frames: 12);
    final e = app(t).read(bookProvider(gid))!.entries.single;
    expect((e.amount, e.method), (45000, null));
    await closeApp(t);
  });
}
