import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/services/letter_picture.dart';
import 'package:splitlr/ui/expense_editor.dart';
import 'package:splitlr/ui/first_look.dart';
import 'package:splitlr/ui/kit.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

void main() {
  setUpAll(loadFonts);

  const phone = Phone(Size(392, 852)), laptop = Phone(Size(1280, 800), bars: false);
  GoRouter router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Shell)));

  /// Which pictures that came with the app are on the page, such as `covers/beach`.
  List<String> shown() => [
    for (final e in find.byType(Image).evaluate())
      if ((e.widget as Image).image case AssetImage(:final assetName) when assetName.startsWith('assets/art/'))
        assetName.substring(11, assetName.length - 5),
  ];

  for (final (where, device) in const [('phone', phone), ('website', laptop)]) {
    testWidgets('someone new gets pictures on the $where, and a tap on one starts that bill', (tester) async {
      await openApp(tester, phone: device);
      expect(find.byType(FirstBills), findsOne);
      expect(
        shown(),
        containsAll(['bills/pizza', 'bills/basket', 'bills/cab', 'bills/movie', 'bills/rent', 'bills/coffee']),
      );
      expect(find.bySemanticsLabel('Add a bill for taxi'), findsOne);

      await tester.tap(find.text('Taxi'));
      await settle(tester);
      expect(find.byType(ExpenseEditor), findsOne);
      expect(find.widgetWithText(TextField, 'Taxi'), findsOne);
      expect(shown(), contains('bills/cab'));
      await closeApp(tester);
    });

    testWidgets('photos show the ways to a group on the $where, until there is one', (tester) async {
      await openApp(tester, phone: device);
      const ways = ['covers/canyon', 'covers/coffee', 'covers/dinner'];
      expect(shown(), containsAll(ways));
      router(tester).go('/groups');
      await settle(tester);
      expect(shown(), containsAll(ways));
      final join = find.descendant(of: find.byType(StartPhotos), matching: find.text('Join a group'));
      await tester.tap(join);
      await settle(tester);
      expect(router(tester).state.uri.path, '/join');

      final app = ProviderScope.containerOf(tester.element(find.byType(Shell, skipOffstage: false)));
      await tester.runAsync(
        () => app
            .read(ledgerProvider)
            .createGroup(name: 'Goa trip', kind: GroupKind.trip, currency: 'INR', members: const [NewMember('Ravi')]),
      );
      for (final page in ['/', '/groups']) {
        router(tester).go(page);
        await settle(tester);
        expect(find.text('Goa trip'), findsOne);
        // They would only look like more groups.
        expect(shown().toSet().intersection(ways.toSet()), isEmpty, reason: page);
      }
      // Still no bill, so that's what Home asks for.
      router(tester).go('/');
      await settle(tester);
      expect(find.byType(FirstBills), findsOne);
      await closeApp(tester);
    });

    testWidgets('wooden friends ask for yours on the $where', (tester) async {
      await openApp(tester, phone: device);
      router(tester).go('/friends');
      await settle(tester);
      expect(find.byType(FriendsWelcome), findsOne);
      expect(shown().where((p) => p.startsWith('people/') && p.endsWith('-full')), hasLength(5));
      await tester.tap(find.widgetWithText(FilledButton, 'Add a friend'));
      await settle(tester);
      expect(find.byType(BottomSheet).evaluate().isNotEmpty || find.byType(Dialog).evaluate().isNotEmpty, isTrue);
      await closeApp(tester);
    });
  }

  testWidgets('on a phone the ways to a group come before the first bill', (tester) async {
    await openApp(tester, phone: phone);
    double top(Finder what) => tester.getTopLeft(what).dy;
    expect(top(find.text('Start with a group')), lessThan(top(find.byType(StartPhotos))));
    expect(top(find.byType(StartPhotos)), lessThan(top(find.text('Add your first bill'))));
    expect(top(find.text('Add your first bill')), lessThan(top(find.byType(FirstBills))));
    await closeApp(tester);
  });

  testWidgets('it all goes away with the first bill', (tester) async {
    await openApp(tester, demo: true);
    expect(find.byType(FirstBills), findsNothing);
    expect(find.byType(StartPhotos), findsNothing);
    router(tester).go('/friends');
    await settle(tester);
    expect(find.byType(FriendsWelcome), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a letter in place of a photo becomes a wooden figure', (tester) async {
    final photo = Completer<bool>(), letter = Completer<bool>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          figuresProvider.overrideWithValue(const {'ravi': 1, 'meena': 2, 'kabir': 3}),
          isPhotoProvider('https://x/photo').overrideWith((_) => photo.future),
          isPhotoProvider('https://x/letter').overrideWith((_) => letter.future),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const Row(
            children: [
              Avatar('Ravi', photoUrl: 'https://x/photo'),
              Avatar('Meena', photoUrl: 'https://x/letter'),
              Avatar('Kabir'),
            ],
          ),
        ),
      ),
    );
    Finder of(int i) => find.descendant(of: find.byType(Avatar).at(i), matching: find.byType(Image));
    expect([for (var i = 0; i < 3; i++) of(i).evaluate().length], [0, 0, 1], reason: 'nobody gets a face for a moment');
    photo.complete(true);
    letter.complete(false);
    await tester.pump();
    await tester.pump();
    expect(tester.widget<Image>(of(0).first).image, isA<NetworkImage>());
    expect(tester.widget<Image>(of(1)).image, isA<AssetImage>());
    tester.takeException();
  });
}
