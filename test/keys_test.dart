import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/ui/focus_ring.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// Using the website without a mouse.
void main() {
  setUpAll(loadFonts);

  final ring = find.descendant(
    of: find.byType(FocusRing),
    matching: find.byWidgetPredicate((w) => w is CustomPaint && '${w.painter.runtimeType}' == '_RingPainter'),
  );

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Presses Tab until it's on something with [what] in it.
  Future<void> reach(WidgetTester tester, Finder what) async {
    for (var i = 0; i < 40; i++) {
      await press(tester, LogicalKeyboardKey.tab);
      final at = FocusManager.instance.primaryFocus?.context;
      if (at != null &&
          find.descendant(of: find.byElementPredicate((e) => e == at), matching: what).evaluate().isNotEmpty) {
        return;
      }
    }
    fail('Tab never gets to $what');
  }

  testWidgets('a menu opens, moves and closes with the keys, and the line shows where you are', (tester) async {
    await openApp(tester, demo: true, phone: const Phone(Size(1280, 900), bars: false));
    GoRouter.of(tester.element(find.byType(Shell))).push('/private/add');
    await settle(tester);
    expect(ring, paintsNothing, reason: 'nobody has used the keys yet');

    await reach(tester, find.text('Lent'));
    expect(ring, paints..rrect(), reason: 'around the word');
    await photograph(tester, 'keys 1 word');
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Paid back'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await photograph(tester, 'keys 2 menu');
    await press(tester, LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.text('Borrowed'), findsOneWidget);
    expect(find.text('Paid back'), findsNothing, reason: 'the menu is closed');

    // From the first to the last one, going up.
    await reach(tester, find.text('Borrowed'));
    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.text('Paid back'), findsOneWidget);

    // Escape changes nothing.
    await reach(tester, find.text('Paid back'));
    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.text('Paid back'), findsOneWidget);
    expect(find.text('Lent'), findsNothing);

    // Enter after an amount goes on from there, and not back to the top.
    await tester.enterText(find.byType(EditableText).first, '500');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(ring, paints..rrect());
    expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>(), isNull);
    expect(
      find.descendant(
        of: find.byElementPredicate((e) => e == FocusManager.instance.primaryFocus?.context),
        matching: find.text('Paid back'),
      ),
      findsOneWidget,
    );

    // With the mouse the line goes away.
    await tester.tapAt(const Offset(640, 860));
    await settle(tester);
    expect(ring, paintsNothing);
    await closeApp(tester);
  });

  /// What a browser says about whatever has the focus.
  String? heard(WidgetTester tester) {
    String? said;
    void visit(SemanticsNode n) {
      final d = n.getSemanticsData();
      if (d.flagsCollection.isFocused == Tristate.isTrue) {
        said = [d.label, d.value, d.tooltip].where((t) => t.isNotEmpty).join(', ').replaceAll('\n', ', ');
      }
      if (n.mergeAllDescendantsIntoThisNode) return;
      n.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder).forEach(visit);
    }

    visit(tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!);
    return said;
  }

  testWidgets('wherever Tab stops there is something to hear', (tester) async {
    final words = tester.ensureSemantics();
    await openApp(tester, demo: true, phone: const Phone(Size(1280, 900), bars: false));
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final kabir = app.read(peopleProvider).firstWhere((p) => p.name == 'Kabir').id;
    final flat = app.read(booksProvider).firstWhere((b) => b.group.name == 'Flat 402');
    final debt = flat.debts.first;
    for (final path in [
      '/',
      '/friends',
      '/groups',
      '/groups/${flat.group.id}',
      '/groups/${flat.group.id}/settle?from=${debt.from}&to=${debt.to}&amount=${debt.amount}',
      '/private/$kabir',
      '/private/add',
      '/spending',
    ]) {
      GoRouter.of(tester.element(find.byType(Shell))).go(path);
      await settle(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      final silent = <String>[];
      for (var i = 0; i < 30; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final node = FocusManager.instance.primaryFocus;
        if ((heard(tester) ?? '').isEmpty) {
          silent.add('stop ${i + 1} on ${node?.context?.widget.runtimeType} ${node?.debugLabel}');
        }
      }
      expect(silent, isEmpty, reason: path.replaceAll(RegExp('[A-Za-z0-9_-]{12,}'), 'x'));
    }
    await closeApp(tester);
    words.dispose();
  });

  testWidgets('nothing hides behind the bar at the bottom', (tester) async {
    await openApp(tester, demo: true, phone: const Phone(Size(640, 800), bars: false));
    final bar = tester.getRect(find.text('Activity').last).top - 14;
    for (final path in ['/', '/friends', '/activity']) {
      GoRouter.of(tester.element(find.byType(Shell))).go(path);
      await settle(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      for (var i = 0; i < 34; i++) {
        await press(tester, LogicalKeyboardKey.tab);
        // The page scrolls a little.
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 300));
        final at = FocusManager.instance.primaryFocus!;
        final inBar = at.context!.findAncestorWidgetOfExactType<Scrollable>() == null;
        if (!inBar) expect(at.rect.center.dy, lessThan(bar), reason: 'stop ${i + 1} on $path: ${at.context}');
      }
    }
    await closeApp(tester);
  });

  testWidgets('on a wide page the friends come first, then the open one', (tester) async {
    await openApp(tester, demo: true, phone: const Phone(Size(1280, 800), bars: false));
    GoRouter.of(tester.element(find.byType(Shell))).go('/friends');
    await settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    final sides = <bool>[];
    for (var i = 0; i < 45; i++) {
      await press(tester, LogicalKeyboardKey.tab);
      await tester.pump(const Duration(milliseconds: 400));
      final at = FocusManager.instance.primaryFocus!;
      // The bar at the top isn't part of either.
      if (at.context!.findAncestorWidgetOfExactType<Scrollable>() != null) sides.add(at.rect.center.dx > 470);
    }
    final turns = [
      for (var i = 1; i < sides.length; i++)
        if (sides[i] != sides[i - 1]) i,
    ].length;
    expect(sides, containsAll([true, false]));
    expect(turns, lessThanOrEqualTo(2), reason: '$sides');
    await closeApp(tester);
  });
}
