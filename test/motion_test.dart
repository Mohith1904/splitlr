import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/ui/covers.dart';
import 'package:splitlr/ui/kit.dart';
import 'package:splitlr/ui/trip_row.dart';

import 'app.dart';

const laptop = Phone(Size(1280, 860), bars: false);

/// Movement is quick to start and soft to stop, short, and comes from what was
/// pressed.
void main() {
  setUpAll(loadFonts);

  Offset middle(WidgetTester tester, Finder f) => tester.getCenter(f);

  testWidgets('a dialog grows out of the button that opened it, and goes back into it', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    GoRouter.of(tester.element(find.byType(TripRow))).go('/friends');
    await settle(tester);
    final button = middle(tester, find.text('Add a bill').last);
    await tester.tapAt(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await photograph(tester, 'dialog a in 040');
    final early = middle(tester, find.byType(Dialog));
    await tester.pump(const Duration(milliseconds: 60));
    await photograph(tester, 'dialog b in 100');
    await settle(tester);
    final open = middle(tester, find.byType(Dialog));
    expect((early - button).distance, lessThan((open - button).distance));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await photograph(tester, 'dialog c out 060');
    expect((middle(tester, find.byType(Dialog)) - button).distance, lessThan((open - button).distance));
    await tester.pump(Motion.leave);
    await tester.pump();
    expect(find.byType(Dialog), findsNothing);
    await closeApp(tester);
  });

  testWidgets('leaving is faster than arriving, and neither is long', (tester) async {
    for (final d in [Motion.enter, Motion.leave]) {
      expect(d.inMilliseconds, inInclusiveRange(120, 300));
    }
    expect(Motion.leave, lessThan(Motion.enter));
    // Most of the way is behind it after a third of the time.
    expect(Motion.curve.transform(1 / 3), greaterThan(0.75));
    expect(1 - Motion.back.transform(2 / 3), greaterThan(0.75));
  });

  testWidgets("a trip's photo grows into its page and goes back into its place", (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    final tile = tester.getRect(find.byType(FlyingCover).first);
    await tester.tapAt(tile.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final seen = <double>[];
    for (final ms in [30, 60, 120]) {
      await tester.pump(Duration(milliseconds: ms ~/ 2));
      await photograph(tester, 'trip in ${'$ms'.padLeft(3, '0')}');
      seen.add(tester.getSize(find.byType(PhotoShade).last).width);
    }
    expect(seen, orderedEquals([...seen]..sort()));
    expect(seen.first, greaterThan(tile.width));
    await settle(tester);
    final top = tester.getRect(find.byType(FlyingCover));
    expect(top.width, greaterThan(500));

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 30));
    await photograph(tester, 'trip out 030');
    await settle(tester);
    expect(tester.getRect(find.byType(FlyingCover).first), tile);
    await closeApp(tester);
  });

  testWidgets('the trip you point at gets wider and shows its bills, the others step aside', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    List<double> widths() => [
      for (final e in tester.widgetList<Positioned>(
        find.descendant(
          of: find.byType(TripRow),
          matching: find.byWidgetPredicate((w) => w is Positioned && w.key != null),
        ),
      ))
        e.width!,
    ]..sort();
    Rect row(String name) => tester.getRect(find.descendant(of: find.byType(TripRow), matching: find.text(name)));
    expect(widths(), [200, 200, 200]);

    final flat = row('Flat 402');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(flat.topLeft - const Offset(-60, 60));
    await tester.pump();
    for (var i = 0; i < 90; i++) {
      if (i == 5 || i == 14) await photograph(tester, 'hover ${i * 16}');
      await tester.pump(const Duration(milliseconds: 16));
    }
    await photograph(tester, 'hover end');
    final [narrow, other, wide] = widths();
    expect(wide, closeTo(288, 0.5));
    expect([narrow, other], everyElement(closeTo(156, 0.5)));
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'still moving');

    await mouse.moveTo(const Offset(300, 600));
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(widths(), [200, 200, 200]);
    expect(row('Flat 402').topLeft, offsetMoreOrLessEquals(flat.topLeft, epsilon: 0.5));
    await closeApp(tester);
  });
}
