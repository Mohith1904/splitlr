import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/ui/balance_line.dart';
import 'package:splitlr/ui/parts.dart';
import 'package:splitlr/ui/shell.dart';
import 'package:splitlr/ui/theme.dart';

import 'app.dart';

/// Writing down a personal debt, and the page about one friend.
void main() {
  setUpAll(loadFonts);

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Shell))).push(path);
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await settle(tester, frames: 2);
    await tester.tap(what);
    await settle(tester);
  }

  ProviderContainer app(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(Shell)));
  Person who(WidgetTester tester, String name) =>
      app(tester).read(peopleProvider).firstWhere((p) => p.name.startsWith(name));
  String amount(WidgetTester tester) => tester.widget<EditableText>(find.byType(EditableText).first).controller.text;
  bool toFriend(WidgetTester tester) => tester.widget<MoneyPass>(find.byType(MoneyPass)).toRight;

  testWidgets('the coin goes to whoever gets the money', (tester) async {
    await openApp(tester, demo: true);
    await go(tester, '/private/add');
    expect(toFriend(tester), isTrue);
    await tap(tester, find.text('You'));
    expect(find.text('Borrowed'), findsOneWidget);
    expect(toFriend(tester), isFalse);
    // Nobody is there yet, so the empty face asks who it is.
    await tap(tester, find.text('Who?'));
    expect(find.text('Who did you borrow from?'), findsOneWidget);
    // A part of the name finds the ones you know, so nobody is there twice.
    await tester.enterText(find.byType(EditableText).last, 'ravi');
    await settle(tester);
    await tester.tap(find.widgetWithText(ActionChip, 'Ravi Kumar'));
    await settle(tester);
    expect(find.text('Who?'), findsNothing);
    // Now it sends the coin there.
    await tap(tester, find.text('Ravi').first);
    expect(find.text('Lent'), findsOneWidget);
    expect(toFriend(tester), isTrue);
    // The same in the list of words.
    await tap(tester, find.text('Lent'));
    expect(find.text('Got back'), findsOneWidget);
    await tester.tap(find.text('Paid back'));
    await settle(tester);
    expect(toFriend(tester), isTrue);
    await tap(tester, find.text('You'));
    expect(find.text('Got back'), findsOneWidget);
    expect(toFriend(tester), isFalse);
    await closeApp(tester);
  });

  testWidgets('getting money back starts with all of it, and says what is left', (tester) async {
    await openApp(tester, demo: true);
    final ravi = who(tester, 'Ravi');
    await go(tester, '/private/${ravi.id}');
    await tap(tester, find.text('Got back'));
    expect(amount(tester), '3,500');
    expect(find.text('all of it'), findsOneWidget);
    expect(find.text('All settled'), findsOneWidget);
    // No due date and no interest on money that came back.
    expect(find.text('Due date'), findsNothing);
    expect(find.text('What for?'), findsNothing);

    await tester.enterText(find.byType(EditableText).first, '1000');
    await settle(tester);
    expect(amount(tester), '1,000');
    expect(find.text('a part'), findsOneWidget);
    expect(find.text('₹2,500 left'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, '4000');
    await settle(tester);
    expect(find.text('₹500 too much'), findsOneWidget);
    await tap(tester, find.text('all of it'));
    expect(amount(tester), '3,500');

    // What was filled in for one person goes with them, what was typed stays.
    await tap(tester, find.text('Kabir'));
    expect(amount(tester), '1,200');
    await tester.enterText(find.byType(EditableText).first, '700');
    await settle(tester);
    await tap(tester, find.text('Ravi'));
    expect(amount(tester), '700');

    await tap(tester, find.text('Save'));
    final last = app(tester).read(loansProvider).where((l) => l.personId == ravi.id && l.amount == 70000).single;
    expect(last.kind, LoanKind.gotBack);
    await closeApp(tester);
  });

  testWidgets("someone from the phone's contacts, whose number stays with you", (tester) async {
    const channel = MethodChannel('splitlr/contacts');
    var asked = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      // The app may not read them here, so it's the phone's own list.
      if (call.method == 'access') return 'none';
      asked.add(call.arguments);
      return [
        {'key': 'a', 'name': 'Zoya Khan', 'phone': '+91 90000 11111', 'mobile': true},
      ];
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await openApp(tester, demo: true);
    await go(tester, '/private/add');
    await tap(tester, find.text('Contacts'));
    expect(asked, [false], reason: 'one person');
    expect(find.text('Zoya'), findsNWidgets(2), reason: 'in the card and in the row');
    await tester.enterText(find.byType(EditableText).first, '250');
    await tap(tester, find.text('Save'));
    expect(who(tester, 'Zoya').phone, '+91 90000 11111');

    // In a group they only have a name.
    asked = [];
    await go(tester, '/groups/new');
    await tester.enterText(find.byType(EditableText).first, 'Picnic');
    await tap(tester, find.byTooltip('From your contacts'));
    expect(asked, [true], reason: 'as many as you like');
    expect(find.text('Zoya Khan'), findsOneWidget);
    await tap(tester, find.text('Create group'));
    final all = await tester.runAsync(app(tester).read(localStoreProvider).everything);
    for (final MapEntry(:key, :value) in all!.entries) {
      if (!key.contains('/people/')) expect('$value'.contains('90000'), isFalse, reason: key);
    }
    await closeApp(tester);
  });

  testWidgets('a friend: round tools, what is open, and how it went', (tester) async {
    final words = tester.ensureSemantics();
    await openApp(tester, demo: true);
    final kabir = who(tester, 'Kabir');
    await go(tester, '/private/${kabir.id}');
    expect(find.bySemanticsLabel(RegExp('^Kabir owes you ₹1,200')), findsOneWidget);
    // With one loan there is nothing else to tell.
    expect(find.byType(BalanceLine), findsNothing);
    expect(find.text('History'), findsNothing);
    expect(find.text('Concert ticket'), findsOneWidget);
    // The word below a tool works like the circle.
    await tap(tester, find.text('Remind'));
    final message = find.textContaining('for concert ticket');
    expect(message, findsOneWidget);
    Navigator.of(tester.element(message)).pop();
    await settle(tester);

    await tester.runAsync(() async {
      final l = app(tester).read(ledgerProvider);
      await l.saveLoan(
        Loan(
          id: '',
          personId: kabir.id,
          kind: LoanKind.lent,
          amount: 500000,
          currency: 'INR',
          date: addDays(today(), -46),
          note: 'Bike repair',
        ),
      );
      await l.saveLoan(
        Loan(
          id: '',
          personId: kabir.id,
          kind: LoanKind.gotBack,
          amount: 150000,
          currency: 'INR',
          date: addDays(today(), -12),
        ),
      );
    });
    await settle(tester);
    expect(find.text('₹4,700'), findsOneWidget);
    expect(find.text('₹3,500'), findsWidgets);
    expect(find.text('of ₹5,000'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^How it went\. .*: ₹5,000\. .*: ₹3,500\. .*: ₹4,700$')), findsOneWidget);
    await tester.scrollUntilVisible(find.text('History'), 200, scrollable: find.byType(Scrollable).last);
    await closeApp(tester);
    words.dispose();
  });

  testWidgets('two entries that cancel out on one day leave nothing to draw', (tester) async {
    await openApp(tester, demo: true);
    late Person zoya;
    await tester.runAsync(() async {
      final l = app(tester).read(ledgerProvider);
      zoya = await l.addPerson('Zoya');
      for (final kind in [LoanKind.lent, LoanKind.gotBack]) {
        await l.saveLoan(
          Loan(id: '', personId: zoya.id, kind: kind, amount: 50000, currency: 'INR', date: today(), note: 'Shoes'),
        );
      }
    });
    await settle(tester);
    await go(tester, '/private/${zoya.id}');
    expect(find.text('All settled'), findsOneWidget);
    expect(find.byType(BalanceLine), findsNothing);
    expect(find.text('History'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a line of what is between you, down when you owe', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: BalanceLine([
            BalanceStep(DateTime(2026, 11, 3), 0, 50000),
            BalanceStep(DateTime(2026, 11, 20), 50000, -30000),
            BalanceStep(DateTime(2026, 12, 1), -30000, 0),
          ], 'INR'),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(
      find.bySemanticsLabel('How it went. 3 November: ₹500. 20 November: ₹300, you owe. 1 December: ₹0'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
