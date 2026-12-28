import 'dart:convert';

import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/balances.dart' show poolId;
import 'package:splitlr/core/money.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/ui/covers.dart';
import 'package:splitlr/ui/expense_editor.dart';
import 'package:splitlr/ui/group_bits.dart';
import 'package:splitlr/ui/home.dart';
import 'package:splitlr/ui/kit.dart' show toast;
import 'package:splitlr/ui/prefill.dart';
import 'package:splitlr/ui/shell.dart';
import 'package:splitlr/ui/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';

/// Opens every page the way a phone shows it: with a status bar and navigation
/// bar, on a small phone, with large text, and with the keyboard up.
void main() {
  setUpAll(loadFonts);

  const phones = {
    'a normal phone': Phone(Size(392, 852)),
    'a small phone with large text': Phone(Size(320, 640), text: 1.3),
    'the largest text': Phone(Size(392, 852), text: 2),
    'the keyboard open': Phone(Size(360, 740), keyboard: 280),
    // The website, in a browser window.
    'a laptop': Phone(Size(1280, 860), bars: false),
    'a narrow window': Phone(Size(1000, 640), bars: false),
    'a big screen': Phone(Size(1720, 1000), bars: false),
  };
  for (final MapEntry(key: name, value: phone) in phones.entries) {
    testWidgets('every page fits on $name', (tester) async {
      final all = await openApp(tester, phone: phone, demo: true);
      String idUnder(String path, [bool Function(Map<String, Object?>)? where]) => all.entries
          .firstWhere(
            (e) =>
                e.key.startsWith(path) && !e.key.substring(path.length).contains('/') && (where?.call(e.value) ?? true),
          )
          .key
          .substring(path.length);
      final gid = idUnder('groups/', (g) => g['name'] == 'Goa trip');
      final eid = idUnder('groups/$gid/entries/');
      final loan = idUnder('users/local/loans/');
      final spend = idUnder('users/local/spends/');
      final ravi = idUnder('users/local/people/', (p) => p['name'] == 'Ravi Kumar');

      final router = GoRouter.of(tester.element(find.byType(Shell)));
      final problems = <String>[];
      for (final path in [
        // None of these has a text box, so the keyboard never opens there.
        if (phone.keyboard == 0) ...['/', '/friends', '/groups', '/activity', '/private', '/spending'],
        '/groups/new',
        '/groups/$gid',
        '/groups/$gid/invite',
        '/groups/$gid/settings',
        '/groups/$gid/split',
        '/groups/$gid/pool',
        '/groups/$gid/settle',
        '/groups/$gid/e/$eid',
        '/groups/$gid/e/$eid/edit',
        '/groups/$gid/deleted',
        '/add',
        '/private/add',
        '/private/loan/$loan',
        '/private/$ravi',
        '/private/$ravi/show',
        '/private/deleted',
        '/spending/$spend',
        '/people/p-$ravi',
        '/search',
        '/settings',
        '/settings/deleted',
        '/import',
        '/join',
      ]) {
        router.go(path);
        await settle(tester);
        final label = path.replaceAll(RegExp(r'[A-Za-z0-9_-]{16,}'), 'x');
        for (Object? e = tester.takeException(); e != null; e = tester.takeException()) {
          problems.add('$label: ${'$e'.split('\n').take(2).join(' ')}');
        }
        await photograph(tester, '$name$label');
        problems.addAll(phone.covered(tester).map((p) => '$label: $p'));
        problems.addAll(cutWords(tester).map((p) => '$label: $p'));
      }
      expect(problems, isEmpty);
      await closeApp(tester);
    });
  }

  testWidgets('the keyboard stays up from the Add sheet to the next page', (tester) async {
    await openApp(tester);
    await tester.tap(find.byTooltip('Add'));
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);

    tester.testTextInput.log.clear();
    await tester.tap(find.text('Shared bill'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(BottomSheet), findsNothing, reason: "the sheet doesn't hang around");
    await settle(tester);
    expect(find.text('New bill'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.testTextInput.log.map((call) => call.method), isNot(contains('TextInput.hide')));

    // The sheet isn't waiting underneath.
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(find.text('New bill'), findsNothing);
    expect(find.text('Shared bill'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('the keyboard comes back only for a box that is still empty', (tester) async {
    await openApp(tester);
    GoRouter.of(tester.element(find.byType(Shell))).go('/add');
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);

    Future<void> chooseCurrency() async {
      await tester.tap(find.text('₹'));
      await settle(tester);
      await tester.tap(find.text('Indian rupee'));
      await settle(tester);
    }

    await chooseCurrency();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(find.byType(TextField).first, '1947');
    await chooseCurrency();
    expect(tester.testTextInput.isVisible, isFalse);
    await closeApp(tester);
  });

  testWidgets('the keyboard stays up when a sheet has a box of its own', (tester) async {
    await openApp(tester, demo: true);
    GoRouter.of(tester.element(find.byType(Shell))).go('/add');
    await settle(tester);
    await tester.ensureVisible(find.byTooltip('More ways to split'));
    await tester.tap(find.byTooltip('More ways to split'));
    await settle(tester);
    await tester.ensureVisible(find.text('By item'));
    await settle(tester);
    await tester.tap(find.text('By item'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '1947');
    await tester.ensureVisible(find.text('Add an item'));
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);

    tester.testTextInput.log.clear();
    await tester.tap(find.text('Add an item'));
    await settle(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.testTextInput.log.map((call) => call.method), isNot(contains('TextInput.hide')));

    await tester.tap(find.byTooltip('Close').last);
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    await closeApp(tester);
  });

  testWidgets('a private debt asks for one missing thing at a time', (tester) async {
    await openApp(tester, phone: const Phone(Size(392, 852)));
    GoRouter.of(tester.element(find.byType(Shell))).go('/private/add');
    await settle(tester);
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(find.text('Only you'), findsOneWidget);
    // The lock on the button.
    expect(find.bySemanticsLabel(RegExp('Only you can see it')), findsOneWidget);
    await tester.tap(save);
    await settle(tester);
    expect(find.text('Enter an amount'), findsOneWidget);

    final boxes = find.byType(TextField);
    await tester.enterText(boxes.first, '500');
    await settle(tester);
    expect(find.text('Enter an amount'), findsNothing);
    expect(find.text('Pick someone'), findsOneWidget);

    await tester.tap(find.text('New'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, 'Kiran');
    await settle(tester);
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('Pick someone'), findsNothing);
    await tester.tap(save);
    await settle(tester);
    expect(save, findsNothing);
    expect(find.text('Saved'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a mistake is explained in the box, which keeps what you typed', (tester) async {
    await openApp(tester, demo: true);
    GoRouter.of(tester.element(find.byType(Shell))).go('/settings');
    await settle(tester);
    await tester.tap(find.text('UPI ID'));
    await settle(tester);
    final box = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(box, 'asha');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(find.text('A UPI ID looks like name@bank'), findsOneWidget);
    expect(tester.widget<TextField>(box).controller!.text, 'asha');
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(box, 'asha@newbank');
    await settle(tester);
    expect(find.text('A UPI ID looks like name@bank'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('asha@newbank'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets("Home doesn't say you're even before it knows", (tester) async {
    SharedPreferences.setMockInitialValues({'guestName': 'Asha'});
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    final db = await tester.runAsync(() => newDatabaseFactoryMemory().openDatabase('t.db'));
    Future<void> show({required bool loading}) => tester.pumpWidget(
      ProviderScope(
        key: ValueKey(loading),
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          localStoreProvider.overrideWithValue(LocalStore(db!)),
          loadingProvider.overrideWithValue(loading),
          friendsProvider.overrideWithValue([Friend(key: 'p-r', name: 'Ravi')]),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const Scaffold(body: Headline()),
        ),
      ),
    );
    await show(loading: true);
    expect(find.textContaining('even'), findsNothing);
    expect(find.text('Adding it all up'), findsOneWidget);
    await show(loading: false);
    expect(find.text('All settled'), findsWidgets);
    await closeApp(tester);
  });

  testWidgets('money from the trip pool is named in full', (tester) async {
    final all = await openApp(tester, demo: true);
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final id = all.entries.firstWhere((e) => e.value['name'] == 'Goa trip').key.split('/').last;
    final trip = app.read(groupProvider(id))!;
    final me = trip.memberOf('local')!.id;
    expect(paidBy(trip, const {poolId: 400}, me), 'Trip pool');
    expect(paidBy(trip, {me: 400}, me), 'You');
    expect(paidBy(trip, {trip.active.firstWhere((m) => m.name == 'Ravi Kumar').id: 400}, me), 'Ravi');
    await closeApp(tester);
  });

  testWidgets('a link to something else shows that, though the same page was open', (tester) async {
    await openApp(tester, demo: true);
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final router = GoRouter.of(tester.element(find.byType(Shell)));
    String typed() => tester.widget<EditableText>(find.byType(EditableText).first).controller.text;
    final loans = app.read(loansProvider);
    for (final l in [loans.first, loans.last]) {
      router.go('/private/loan/${l.id}');
      await settle(tester);
      expect(typed(), typedAmount(l.amount, l.currency));
    }
    final trip = app.read(booksProvider).firstWhere((b) => b.group.name == 'Goa trip');
    expect(trip.debts.length, greaterThan(1));
    for (final d in trip.debts) {
      router.go('/groups/${trip.group.id}/settle?from=${d.from}&to=${d.to}');
      await settle(tester);
      final (owed, extra) = trip.between(d.from, d.to);
      final sum = d.from == trip.meId || d.to == trip.meId ? owed + extra : owed;
      expect(find.text(formatMoney(sum, 'INR')), findsWidgets);
    }
    await closeApp(tester);
  });

  testWidgets('a new expense starts with the group used last', (tester) async {
    final all = await openApp(tester, demo: true);
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final router = GoRouter.of(tester.element(find.byType(Shell)));
    final groups = all.entries.where((e) => RegExp(r'^groups/[^/]+$').hasMatch(e.key) && e.value['kind'] != 'direct');
    expect(groups.length, greaterThan(1));
    for (final g in groups) {
      final id = g.key.substring('groups/'.length);
      final any = app.read(entriesProvider(id)).value!.firstWhere((e) => e.isExpense && !e.deleted);
      await tester.runAsync(
        () => app.read(ledgerProvider).saveEntry(app.read(groupProvider(id))!, any.copyWith(id: '')),
      );
      await settle(tester);
      router.go('/add');
      await settle(tester);
      expect(
        find.descendant(of: find.byType(ExpenseEditor), matching: find.text(g.value['name']! as String)),
        findsOneWidget,
      );
      router.go('/groups');
      await settle(tester);
      expect(tester.widget<CoverCard>(find.byType(CoverCard).first).group.id, id);
    }
    await closeApp(tester);
  });

  testWidgets('equal shares are said once, uneven ones beside every name', (tester) async {
    final all = await openApp(tester, demo: true);
    final id = all.entries.firstWhere((e) => e.value['name'] == 'Goa trip').key.split('/').last;
    GoRouter.of(tester.element(find.byType(Shell))).go('/add', extra: Prefill(groupId: id));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '1000');
    await settle(tester);
    expect(find.text('₹250 each'), findsOneWidget);
    expect(find.text('₹250'), findsNothing);
    expect(find.bySemanticsLabel('Arjun, ₹250'), findsOneWidget);

    await tester.ensureVisible(find.text('Arjun'));
    await settle(tester);
    await tester.tap(find.text('Arjun'));
    await settle(tester);
    expect(find.textContaining('each'), findsNothing);
    expect(find.text('₹333.33'), findsNWidgets(2));
    expect(find.text('₹333.34'), findsOneWidget);
    expect(find.text('₹0'), findsOneWidget);
    await closeApp(tester);
  });

  for (final keyboard in [0.0, 280.0]) {
    final how = keyboard > 0 ? ' while typing' : '';
    testWidgets("a message doesn't cover the main button$how", (tester) async {
      await openApp(tester, phone: Phone(const Size(392, 852), keyboard: keyboard), demo: true);
      GoRouter.of(tester.element(find.byType(Shell))).go('/add');
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, '900');
      toast('Something happened');
      await settle(tester);
      final save = find.widgetWithText(FilledButton, 'Save');
      final words = find.descendant(of: find.byType(SnackBar), matching: find.text('Something happened'));
      final message = find.ancestor(of: words, matching: find.byType(Material)).first;
      expect(tester.getRect(message).bottom, lessThan(tester.getRect(save).top));
      expect(tester.getRect(save).bottom, lessThan(852 - keyboard));
      await tester.tap(save);
      await settle(tester);
      expect(find.byType(ExpenseEditor), findsNothing);
      expect(find.text('You\u00A0₹900'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets("why it can't be saved stays above the button until it's put right$how", (tester) async {
      await openApp(tester, phone: Phone(const Size(392, 852), keyboard: keyboard), demo: true);
      GoRouter.of(tester.element(find.byType(Shell))).go('/add');
      await settle(tester);
      final save = find.widgetWithText(FilledButton, 'Save');
      final why = find.text('Enter an amount');
      expect(why, findsNothing);
      await tester.tap(save);
      await settle(tester);
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.getRect(why).bottom, lessThan(tester.getRect(save).top));
      expect(tester.getRect(save).bottom, lessThan(852 - keyboard));
      await tester.pump(const Duration(seconds: 20));
      expect(why, findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '900');
      await tester.pump();
      expect(why, findsNothing);
      await tester.tap(save);
      await settle(tester);
      expect(find.byType(ExpenseEditor), findsNothing);
      expect(find.text('You\u00A0₹900'), findsOneWidget);
      await closeApp(tester);
    });
  }

  group('scanning a bill', () {
    Future<void> scan(WidgetTester tester, ImagePickerPlatform picker) async {
      ImagePickerPlatform.instance = picker;
      await openApp(tester);
      GoRouter.of(tester.element(find.byType(Shell))).go('/add');
      await settle(tester);
      // With no groups yet, nothing is assumed about who it's with.
      expect(find.text('Who is this with?'), findsOneWidget);
      expect(find.text('Just me'), findsNothing);
      await tester.tap(find.text('Scan'));
      await settle(tester);
      await tester.tap(find.text('Gallery'));
      await settle(tester);
    }

    testWidgets("says so when the photo can't be opened", (tester) async {
      await scan(tester, _Gallery(() => throw PlatformException(code: 'no_valid_image_uri')));
      expect(find.text("Couldn't open that photo. Try another one."), findsOneWidget);
      expect(find.bySemanticsLabel('Photo of the bill'), findsNothing);
      await closeApp(tester);
    });

    testWidgets("keeps the photo when the words on it can't be read", (tester) async {
      final png = base64.decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      );
      await scan(tester, _Gallery(() => XFile.fromData(png, path: 'bill.png')));
      expect(find.textContaining("Couldn't read that bill. The photo is attached"), findsOneWidget);
      expect(find.bySemanticsLabel('Photo of the bill'), findsOneWidget);
      await closeApp(tester);
    });
  });
}

class _Gallery extends ImagePickerPlatform {
  _Gallery(this.pick);
  final XFile? Function() pick;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => pick();
}
