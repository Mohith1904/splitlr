import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/ui/kit.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// The cut that goes through the logo is on the one thing to press, and nowhere else.
void main() {
  setUpAll(loadFonts);

  test('it leans like the one in the logo', () {
    final (left, right) = (MarkPainter.left, MarkPainter.right);
    // The straight side of each half, found by walking along it from the top.
    double edge(Path half, double y, {required bool last}) {
      final xs = [for (var x = 0.0; x < 24; x += 0.01) x].where((x) => half.contains(Offset(x, y)));
      return last ? xs.last : xs.first;
    }

    expect((edge(left, 4, last: true) - edge(left, 12, last: true)) / 8, closeTo(lean, 0.01));
    expect((edge(right, 12, last: false) - edge(right, 20, last: false)) / 8, closeTo(lean, 0.01));

    const box = Rect.fromLTWH(10, 20, 300, 54);
    final button = const CutPill().getOuterPath(box);
    double cutAt(double y) =>
        [for (var x = 200.0; x < 300; x += 0.05) x].firstWhere((x) => !button.contains(Offset(x, y)));
    expect((cutAt(30) - cutAt(60)) / 30, closeTo(lean, 0.01));
    expect(cutAt(47), closeTo(10 + CutPill.middle(box.size), 0.1));
    // As round as it always was.
    final whole = const StadiumBorder().getOuterPath(box);
    for (final at in const [Offset(11, 47), Offset(15, 26), Offset(309, 47), Offset(305, 26), Offset(12, 22)]) {
      expect(button.contains(at), whole.contains(at), reason: '$at');
    }
  });

  testWidgets('the main button is cut, and one of two is whole', (tester) async {
    await openApp(tester, phone: const Phone(Size(392, 852)), demo: true);
    ShapeBorder? shape(String words) => tester
        .widget<Material>(
          find.descendant(of: find.widgetWithText(FilledButton, words), matching: find.byType(Material)).first,
        )
        .shape;
    await tester.tap(find.text('Arjun').first);
    await settle(tester);
    expect(shape('Remind'), isA<StadiumBorder>());
    GoRouter.of(tester.element(find.byType(Shell))).go('/add');
    await settle(tester);
    expect(shape('Save'), isA<CutPill>());
    await tester.enterText(find.byType(EditableText).first, '900');
    await settle(tester);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(shape('Leave'), isA<StadiumBorder>());
    await closeApp(tester);
  });

  for (final (how, phone) in const [
    ('on a phone', Phone(Size(392, 852))),
    ('with large text', Phone(Size(360, 740), text: 1.8)),
    ('on the website', Phone(Size(1280, 860), bars: false)),
  ]) {
    testWidgets('a message with something to press is cut in two $how', (tester) async {
      await openApp(tester, phone: phone, demo: true);
      var pressed = 0;
      toast('Ravi paid you back ₹8,276.25', action: 'Undo', onAction: () => pressed++, done: true);
      await settle(tester, frames: 12);
      final words = tester.getRect(find.textContaining('paid you back')), undo = tester.getRect(find.text('Undo'));
      final last = tester.getRect(find.ancestor(of: find.text('Undo'), matching: find.byType(Material)).first);
      final first = tester.getRect(
        find.ancestor(of: find.textContaining('paid you back'), matching: find.byType(Material)).first,
      );
      expect(first.right, closeTo(last.left, 0.01));
      expect((first.top, first.bottom), (last.top, last.bottom));
      // Neither reaches the cut, not even where it leans over.
      expect(words.right, lessThan(first.right - words.height / 2 * lean - 3));
      expect(undo.left, greaterThan(last.left + undo.height / 2 * lean + 3));
      if (phone.text == 1) expect(first.height, lessThan(60), reason: 'one line is enough for it');

      expect(
        tester.getSemantics(find.text('Undo')),
        isSemantics(label: 'Undo', isButton: true, hasTapAction: true, isFocusable: true),
      );
      // Twice in a row is once.
      await tester.tap(find.text('Undo'));
      await tester.tap(find.text('Undo'), warnIfMissed: false);
      expect(pressed, 1);
      await settle(tester, frames: 12);
      expect(find.text('Undo'), findsNothing);
      await closeApp(tester);
    });
  }

  testWidgets('it can be pressed with the keyboard', (tester) async {
    await openApp(tester, phone: const Phone(Size(1280, 860), bars: false), demo: true);
    var pressed = 0;
    toast('Deleted', action: 'Undo', onAction: () => pressed++);
    await settle(tester, frames: 12);
    for (var i = 0; i < 80 && pressed == 0; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final at = FocusManager.instance.primaryFocus?.context;
      if (at != null &&
          find
              .descendant(of: find.byElementPredicate((e) => e == at), matching: find.text('Undo'))
              .evaluate()
              .isNotEmpty) {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        break;
      }
    }
    expect(pressed, 1);
    await closeApp(tester);
  });
}
