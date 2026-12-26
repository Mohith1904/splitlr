import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/ui/balances_tile.dart';
import 'package:splitlr/ui/kit.dart';
import 'package:splitlr/ui/mark_paid.dart';

import 'app.dart';

const laptop = Phone(Size(1280, 860), bars: false);

/// How amounts, words and messages change where they are.
void main() {
  setUpAll(loadFonts);

  Future<void> show(WidgetTester tester, Widget child, {bool still = false}) => tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(800, 600), disableAnimations: still),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );

  testWidgets('digits change one after the other and end up right', (tester) async {
    final painter = find.descendant(of: find.byType(ChangingText), matching: find.byType(CustomPaint));
    for (final (from, to) in [
      ('₹1,033', '₹4,258 in groups'),
      ('₹999', '₹1,00,000'),
      ('₹12', '₹12.50'),
      ('Even', '+₹380'),
    ]) {
      for (final end in [false, true]) {
        await show(tester, ChangingText(from, end: end));
        await tester.pumpAndSettle();
        expect(painter, findsNothing);
        await show(tester, ChangingText(to, end: end));
        await tester.pump(const Duration(milliseconds: 80));
        expect(painter, findsOneWidget, reason: '$from to $to');
        // Whoever listens to the page hears the new one straight away.
        expect(find.text(to), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 90));
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        expect(painter, findsNothing, reason: 'still moving after 0.6 s');
      }
    }
    await show(tester, const ChangingText('a'), still: true);
    await show(tester, const ChangingText('b'), still: true);
    expect(painter, findsNothing);
  });

  testWidgets('a wrong answer shakes, less and less, and stands still again', (tester) async {
    Future<void> tries(int n) => show(tester, Shake(turn: n, child: const Text('No')));
    await tries(0);
    final home = tester.getCenter(find.text('No')).dx;
    await tries(1);
    final swings = <double>[];
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      swings.add((tester.getCenter(find.text('No')).dx - home).abs());
    }
    final first = swings.take(8).reduce((a, b) => a > b ? a : b),
        last = swings.skip(16).reduce((a, b) => a > b ? a : b);
    expect(first, greaterThan(4));
    expect(last, lessThan(first / 2));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('No')).dx, home);
  });

  testWidgets('copying says so where you pressed', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    await show(tester, const CopyWord('ravi@okbank'));
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, 'ravi@okbank');
    expect(find.text('Copied'), findsOneWidget);
    expect(find.text('Copy'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
  });

  testWidgets('clearing the search lets its words drop, and it is empty at once', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    GoRouter.of(tester.element(find.byType(BalancesTile))).go('/search');
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'dinner with Ravi');
    await settle(tester);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pump();
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, isEmpty);
    for (final ms in [90, 90, 90]) {
      await tester.pump(Duration(milliseconds: ms));
      await photograph(tester, 'search ${tester.binding.clock.now().millisecond}');
      expect(tester.takeException(), isNull);
    }
    await settle(tester);
    await closeApp(tester);
  });

  testWidgets('switching what Home shows turns the amounts over', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    await tester.tap(find.text('Groups').last);
    await tester.pump();
    for (final ms in [60, 60, 80, 100]) {
      await tester.pump(Duration(milliseconds: ms));
      await photograph(tester, 'digits ${'${tester.binding.clock.now().millisecond}'.padLeft(3, '0')}');
    }
    expect(tester.takeException(), isNull);
    await settle(tester);
    expect(find.textContaining('in groups'), findsOneWidget);
    await closeApp(tester);
  });

  /// Lets what was just saved come back, without waiting for the paper to end.
  Future<void> saved(WidgetTester tester) async {
    for (var i = 0; i < 24; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  testWidgets('paying someone gets a tick, and nothing more while others still owe', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    final app = ProviderScope.containerOf(tester.element(find.byType(BalancesTile)));
    for (final (s, button) in [
      // Kabir still owes Meena in Flat 402, so it isn't settled by this.
      (app.read(standingsProvider(Kind.all)).owe.single, "I've paid"),
      (app.read(standingsProvider(Kind.all)).owed.last, 'They paid'),
    ]) {
      app.read(openPersonProvider.notifier).open(s.key);
      await settle(tester);
      await tester.tap(find.text(button));
      await tester.pump(const Duration(milliseconds: 500));
      await saved(tester);
      expect(find.byType(SuccessCheck), findsOneWidget);
      expect(find.textContaining(RegExp('settled with|is all settled')), findsNothing);
      expect(find.byType(PaperRain), findsNothing, reason: button);
    }
    await closeApp(tester);
  });

  testWidgets('paper rains once nobody in a group owes anything, and lands on the message', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    final app = ProviderScope.containerOf(tester.element(find.byType(BalancesTile)));
    final router = GoRouter.of(tester.element(find.byType(BalancesTile)));
    final goa = app.read(booksProvider).firstWhere((b) => b.group.name == 'Goa trip').group.id;
    final debts = app.read(bookProvider(goa))!.debts;
    expect(debts.length, greaterThan(1));

    for (final (i, d) in debts.indexed) {
      router.go('/groups/$goa/settle?from=${d.from}&to=${d.to}&amount=${d.amount}');
      await settle(tester);
      await tester.tap(find.text('Mark as paid'));
      await saved(tester);
      final last = i == debts.length - 1;
      expect(find.byType(PaperRain), last ? findsOneWidget : findsNothing, reason: 'payment ${i + 1}');
      expect(find.text(last ? 'Goa trip is all settled' : 'Payment recorded'), findsOneWidget);
    }
    expect(app.read(bookProvider(goa))!.isSettled, isTrue);
    expect(toastRect(), isNotNull);
    for (var i = 0; i < 70; i++) {
      if (i == 4 || i == 24 || i == 40) await photograph(tester, 'paper $i');
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PaperRain), findsNothing);
    await closeApp(tester);
  });

  testWidgets('and once you are even with everyone', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    final app = ProviderScope.containerOf(tester.element(find.byType(BalancesTile)));
    Standings now() => app.read(standingsProvider(Kind.all));
    while (now().owe.length + now().owed.length > 1) {
      final s = [...now().owe, ...now().owed].first;
      unawaited(markPaid(tester.element(find.byType(BalancesTile)), s, 'it'));
      await saved(tester);
      expect(find.textContaining('settled with everyone'), findsNothing);
      // Let the paper of a settled group fall first.
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
    }
    unawaited(markPaid(tester.element(find.byType(BalancesTile)), now().owed.followedBy(now().owe).single, 'it'));
    await saved(tester);
    expect(find.textContaining("You're settled with everyone"), findsOneWidget);
    expect(find.byType(PaperRain), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));

    // Undoing it is nothing to celebrate.
    await tester.tap(find.text('Undo'));
    await saved(tester);
    expect(now().isEmpty, isFalse);
    expect(find.byType(PaperRain), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a personal debt paid back in its own form follows the same rule', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    final app = ProviderScope.containerOf(tester.element(find.byType(BalancesTile)));
    final router = GoRouter.of(tester.element(find.byType(BalancesTile)));
    Future<void> theyPaidBack(PrivateBook b) async {
      router.go('/private/${b.person.id}');
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, b.balances.values.single > 0 ? 'Got back' : 'Paid back'));
      await settle(tester);
      await tester.tap(find.text('Save'));
      await saved(tester);
    }

    List<PrivateBook> open() => app.read(privateBooksProvider).where((b) => !b.settled).toList();
    expect(open().length, greaterThan(1));
    await theyPaidBack(open().first);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.byType(SuccessCheck), findsOneWidget);
    expect(find.byType(PaperRain), findsNothing);

    // Now with everything else out of the way.
    router.go('/');
    await settle(tester);
    Standings now() => app.read(standingsProvider(Kind.all));
    // Someone you share no bills with, so their form is all there is to it.
    final last = open().firstWhere(
      (b) => [
        ...now().owe,
        ...now().owed,
      ].any((s) => s.private?.person.id == b.person.id && s.parts.every((p) => p.private != null)),
    );
    while (now().owe.length + now().owed.length > 1) {
      final s = [...now().owe, ...now().owed].firstWhere((s) => s.private?.person.id != last.person.id);
      unawaited(markPaid(tester.element(find.byType(BalancesTile)), s, 'it'));
      await saved(tester);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
    }
    await theyPaidBack(last);
    expect(find.text("You're settled with everyone"), findsOneWidget);
    expect(find.byType(PaperRain), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await closeApp(tester);
  });

  testWidgets('everyday messages just say it', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    expect(find.byType(PaperRain), findsNothing);
    toast('Link copied');
    await settle(tester);
    expect(find.text('Link copied'), findsOneWidget);
    expect(find.byType(SuccessCheck), findsNothing);
    await closeApp(tester);
  });

  testWidgets('the friend you point at stands up, and their neighbours a little', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    GoRouter.of(tester.element(find.byType(BalancesTile))).go('/groups');
    await settle(tester);
    await tester.tap(find.text('Goa trip'));
    await settle(tester);
    await settle(tester);
    final faces = find.descendant(of: find.byType(CloseFaces), matching: find.byType(Avatar));
    List<double> tops() => [for (final e in faces.evaluate()) tester.getTopLeft(find.byWidget(e.widget)).dy];
    final before = tops();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(faces.first) - const Offset(8, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await photograph(tester, 'faces');
    final up = [for (final (i, y) in tops().indexed) before[i] - y];
    expect(up[0], closeTo(8, 0.1));
    expect(up[1], closeTo(4, 0.1));
    expect(up[2], closeTo(1, 0.1));
    await closeApp(tester);
  });

  testWidgets('what is loading shows where it will be, then comes into focus', (tester) async {
    Future<void> at(bool loading) => show(
      tester,
      SizedBox(
        width: 420,
        child: Panel(
          child: Reveal(
            loading: loading,
            child: Column(
              children: [
                for (final n in ['Kabir', 'Ravi', 'Meena', 'Arjun'])
                  RowTile(leading: const CircleAvatar(), title: n, subtitle: 'Goa trip', chevron: true, onTap: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    await at(true);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 900));
    await photograph(tester, 'load a');
    await tester.pump(const Duration(milliseconds: 220));
    await photograph(tester, 'load b');
    await at(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));
    await photograph(tester, 'load c');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await photograph(tester, 'load d');
    expect(find.bySemanticsLabel('Loading'), findsNothing);
    expect(find.text('Meena'), findsOneWidget);
  });
}
