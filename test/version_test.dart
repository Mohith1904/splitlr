import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/app/config.dart';
import 'package:splitlr/services/start_times.dart';
import 'package:splitlr/ui/kit.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

void main() {
  setUpAll(loadFonts);

  test('Settings says the version that is built', () {
    final spec = File('pubspec.yaml').readAsStringSync();
    expect(RegExp(r'^version: (.+)\+', multiLine: true).firstMatch(spec)![1], AppConfig.version);
  });

  testWidgets('and a tap on it says what the last start did, and when', (tester) async {
    StartTimes.note('App runs');
    await openApp(tester);
    StartTimes.note('App runs');
    expect(StartTimes.all.where((t) => t.$1 == 'App runs'), hasLength(1), reason: 'only the first time counts');
    expect(StartTimes.all.map((t) => t.$1), contains('Bills there'));
    GoRouter.of(tester.element(find.byType(Shell))).go('/settings');
    await settle(tester);
    // The page itself, not the row of choices in it that scrolls sideways.
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    await tester.scrollUntilVisible(find.text('Version'), 300, scrollable: page.last);
    await tester.tap(find.text('Version'));
    await settle(tester);
    expect(find.text('Last start'), findsOne);
    expect(find.text('Bills there'), findsOne);
    expect(find.textContaining(RegExp(r'^\d+\.\d s$')), findsWidgets);
    await closeApp(tester);
  });
}
