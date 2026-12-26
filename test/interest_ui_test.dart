import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/money.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// Setting interest, and seeing what it does, the way someone would.
void main() {
  setUpAll(loadFonts);

  ProviderContainer appOf(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(Shell)));
  GoRouter router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Shell)));
  Future<void> go(WidgetTester tester, String path) async {
    router(tester).push(path);
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    final pages = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    // Boxes to type in scroll as well, but not what's asked for.
    final page = pages.evaluate().where((e) => e.findAncestorWidgetOfExactType<EditableText>() == null).last.widget;
    await tester.scrollUntilVisible(what, 160, scrollable: find.byWidget(page));
    await settle(tester, frames: 2);
    await tester.tap(what);
    await settle(tester);
  }

  String gid(Map<String, Map<String, Object?>> all, String name) => all.entries
      .firstWhere((e) => RegExp(r'^groups/[^/]+$').hasMatch(e.key) && e.value['name'] == name)
      .key
      .split('/')
      .last;

  testWidgets('a bill with interest, from adding it to its own page', (tester) async {
    final all = await openApp(tester, demo: true);
    final goa = gid(all, 'Goa trip');
    await go(tester, '/groups/$goa');
    await tester.tap(find.byTooltip('Add a bill'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).at(0), '4000');
    await tester.enterText(find.byType(EditableText).at(1), 'Paragliding');
    await settle(tester);
    expect(find.text('Interest', skipOffstage: false), findsNothing);
    await tap(tester, find.text('More options'));
    await photograph(tester, 'int 1 more');
    await tap(tester, find.text('Interest'));
    await photograph(tester, 'int 2 sheet');
    // A month and two percent to start with, on the ₹1,000 each of them owes.
    expect(find.text('1 month free'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Someone who owes ₹1,000 pays that until ')), findsOneWidget);
    expect(find.text('₹1,020'), findsOneWidget);
    expect(find.text('₹1,040'), findsOneWidget);
    await tester.drag(find.bySemanticsLabel('Free time'), const Offset(-90, 0));
    await tester.tap(find.text('3%'));
    await settle(tester);
    expect(find.text('1 week free'), findsOneWidget);
    expect(find.text('₹1,030'), findsOneWidget);
    expect(find.textContaining('so tell them yourself'), findsOneWidget);
    await photograph(tester, 'int 3 chosen');
    await tester.tap(find.text('Done'));
    await settle(tester);
    final until = addDays(today(), 7);
    expect(find.text('Free until ${shortDay(until)}, then 3% a month'), findsOneWidget);
    // Folding the rest away leaves it in sight.
    await tap(tester, find.text('More options'));
    expect(find.text('Free until ${shortDay(until)}, then 3% a month'), findsOneWidget);
    // What isn't set goes away, and the heading stays.
    expect(find.text('Repeat'), findsNothing);
    expect(find.text('More options'), findsOneWidget);
    await photograph(tester, 'int 4 set');
    await tester.tap(find.text('Save'));
    await settle(tester);

    await photograph(tester, 'int 5 group');
    expect(find.textContaining('Free until ${shortDay(until)}'), findsWidgets);
    await tester.tap(find.text('Paragliding'));
    await settle(tester);
    expect(find.text('Free until ${shortDay(until)}, then 3% a month'), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Still to pay: Arjun, Priya Nair and Ravi Kumar')), findsOneWidget);
    expect(find.text('You get ₹3,000 for this'), findsOneWidget);
    expect(find.text('₹1,000 each'), findsOneWidget);
    await photograph(tester, 'int 6 bill');
    // Two weeks more, and then none at all.
    Future<void> change(String what) async {
      await tap(tester, find.textContaining('then 3% a month').first);
      await tester.tap(find.text(what).last);
      await settle(tester);
    }

    await change('Free until');
    await photograph(tester, 'int 6 a later');
    await tester.tap(find.text('OK'));
    await settle(tester);
    final later = addDays(until, 14);
    expect(find.text('Remove interest'), findsNothing, reason: 'the sheet closed');
    expect(find.text('Free until ${shortDay(later)}, then 3% a month'), findsWidgets);
    await change('Remove interest');
    expect(find.text('Remove the interest?'), findsOneWidget);
    await photograph(tester, 'int 6 b sure');
    await tester.tap(find.text('Remove'));
    await settle(tester);
    expect(find.text('Remove interest'), findsNothing);
    expect(find.text('No interest any more, was 3% a month', skipOffstage: false), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('interest that has started stands next to what they owe, and can be let go', (tester) async {
    final all = await openApp(tester, demo: true);
    final app = appOf(tester);
    final flat = app.read(groupProvider(gid(all, 'Flat 402')))!;
    final me = flat.memberOf('local')!.id;
    final kabir = flat.active.firstWhere((m) => m.name == 'Kabir').id;
    await tester.runAsync(
      () => app
          .read(ledgerProvider)
          .saveEntry(
            flat,
            Entry(
              id: '',
              groupId: flat.id,
              kind: EntryKind.expense,
              title: 'New fridge',
              amount: 3000000,
              currency: 'INR',
              date: addMonths(today(), -3),
              paid: {me: 3000000},
              owed: {kabir: 3000000},
              terms: Terms(freeUntil: addMonths(today(), -2), rate: 2),
            ),
          ),
    );
    await settle(tester);
    await go(tester, '/groups/${flat.id}');
    await photograph(tester, 'int 7 owed');
    final book = app.read(bookProvider(flat.id))!;
    final owes = book.debts.firstWhere((d) => d.from == kabir && d.to == me);
    final extra = book.extraOn(owes);
    expect(extra, greaterThan(0));
    // The sum is what the bills come to, and the interest is next to it.
    final note = '+ ${formatMoney(extra, 'INR')} interest';
    expect(find.text(note), findsOneWidget);
    await tester.tap(find.text('Balances'));
    await settle(tester);
    expect(find.text(note), findsNWidgets(2));
    await photograph(tester, 'int 8 balances');
    await tap(tester, find.bySemanticsLabel(RegExp('^Kabir pays you')));
    await photograph(tester, 'int 14 settle');
    expect(find.text(formatMoney(owes.amount + extra, 'INR')), findsNWidgets(2));
    expect(find.bySemanticsLabel(RegExp('${formatMoney(extra, 'INR')} interest is waived')), findsOneWidget);
    router(tester).pop();
    await settle(tester);

    // Between just the two of you it's clear.
    final two = await tester.runAsync(() async {
      final ledger = app.read(ledgerProvider);
      final person = app.read(peopleProvider).firstWhere((p) => p.name == 'Kabir');
      final g = await ledger.loadGroup(await ledger.directWith(person, const []));
      final (mine, his) = (g.memberOf('local')!.id, g.active.firstWhere((m) => m.uid != 'local').id);
      await ledger.saveEntry(
        g,
        Entry(
          id: '',
          groupId: g.id,
          kind: EntryKind.expense,
          title: 'Laptop',
          amount: 5000000,
          currency: 'INR',
          date: addMonths(today(), -3),
          paid: {mine: 5000000},
          owed: {his: 5000000},
          terms: Terms(freeUntil: addMonths(today(), -2), rate: 1),
        ),
      );
      return g;
    });
    await settle(tester);
    await go(tester, '/groups/${two!.id}');
    expect(find.text('₹50,000'), findsWidgets);
    expect(find.text('+ ₹1,000 interest'), findsOneWidget);
    await photograph(tester, 'int 15 two');
    await tester.tap(find.text('Settle'));
    await settle(tester);
    expect(find.text('₹51,000'), findsNWidgets(2));
    await photograph(tester, 'int 16 let go');
    await tester.tap(find.text('without'));
    await settle(tester);
    expect(find.text('₹50,000'), findsNWidgets(2));
    await tester.tap(find.text('Mark as paid'));
    await settle(tester);
    final after = app.read(bookProvider(two.id))!;
    expect(after.isSettled, isTrue);
    expect(after.myInterest, isEmpty);
    final paid = after.entries.first;
    expect((paid.amount, paid.interest, paid.letGo), (5000000, 0, 100000));
    expect(find.text('₹1,000 interest waived'), findsOneWidget);
    await photograph(tester, 'int 17 even');

    // They did pay it after all, and later than was written down.
    await tester.runAsync(() async {
      final ledger = app.read(ledgerProvider);
      final fresh = app.read(groupProvider(two.id))!;
      await ledger.saveEntry(
        fresh,
        Entry(
          id: paid.id,
          groupId: paid.groupId,
          kind: paid.kind,
          title: paid.title,
          amount: paid.amount,
          currency: paid.currency,
          date: paid.date,
          paid: paid.paid,
          owed: paid.owed,
          method: paid.method,
        ),
        before: paid,
      );
    });
    await settle(tester);
    expect(app.read(bookProvider(two.id))!.myInterest.single.amount, 100000);
    expect(find.text('₹1,000 interest left'), findsOneWidget);
    await photograph(tester, 'int 18 left');
    await tester.tap(find.text('Settle'));
    await settle(tester);
    expect(find.text('₹1,000'), findsNWidgets(2));
    await photograph(tester, 'int 19 only interest');
    await tester.tap(find.text('Mark as paid'));
    await settle(tester);
    final done = app.read(bookProvider(two.id))!;
    expect((done.isSettled, done.myInterest.length, done.mine), (true, 0, 0));
    final last = done.entries.firstWhere((e) => !e.isExpense && e.id != paid.id);
    expect((last.amount, last.interest, last.handed), (0, 100000, 100000));
    expect(find.text('Interest'), findsOneWidget);
    await photograph(tester, 'int 20 all paid');
    await closeApp(tester);
  });

  testWidgets('a group can have it for every bill', (tester) async {
    final all = await openApp(tester, demo: true);
    final goa = gid(all, 'Goa trip');
    await go(tester, '/groups/$goa/settings');
    await tap(tester, find.text('No interest'));
    await photograph(tester, 'int 9 usual');
    expect(find.textContaining('unpaid bills too'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('Free for a month, then 2% a month'), findsOneWidget);
    await photograph(tester, 'int 10 settings');
    final app = appOf(tester);
    final bills = app.read(bookProvider(goa))!.entries.where((e) => e.isExpense);
    expect(bills.where((e) => e.terms != null), isNotEmpty);
    await closeApp(tester);
  });

  testWidgets('a personal debt can have it too', (tester) async {
    await openApp(tester, demo: true);
    await go(tester, '/private/add');
    await tester.enterText(find.byType(EditableText).at(0), '5000');
    await settle(tester);
    await photograph(tester, 'int 11 private');
    await tap(tester, find.text('More options'));
    await tap(tester, find.text('Interest'));
    await photograph(tester, 'int 12 private sheet');
    await tester.drag(find.bySemanticsLabel('Free time'), const Offset(-200, 0));
    await tester.tap(find.text('2% a month'));
    await settle(tester);
    expect(find.text('No free time'), findsOneWidget);
    // The same for a year, and then another one.
    await tester.tap(find.text('24% a year'));
    await settle(tester);
    await tester.tap(find.text('24% a year'));
    await settle(tester);
    await tester.tap(find.text('Another rate'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, '12');
    await tester.tap(find.text('Set'));
    await settle(tester);
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('12% a year'), findsOneWidget);
    await photograph(tester, 'int 13 private set');
    // Folding the rest away leaves it in sight.
    expect(find.text('Photo or screenshot'), findsOneWidget);
    await tap(tester, find.text('More options'));
    expect(find.text('Photo or screenshot'), findsNothing);
    expect(find.text('12% a year'), findsOneWidget);
    await closeApp(tester);
  });
}
