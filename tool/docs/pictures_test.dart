import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/data/books.dart' show Kind;
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/dev/demo.dart';
import 'package:splitlr/dev/examples.dart';
import 'package:splitlr/ui/quick_add_sheet.dart';
import 'package:splitlr/ui/shell.dart';

import '../../test/app.dart';
import '../../test/signin_test.dart' show FakeCloud;

/// Takes every picture in the docs again, of people who don't exist:
///
///     flutter test tool/docs/pictures_test.dart
///
/// It needs a minute or two, and isn't one of the tests that `flutter test` runs.
void main() {
  setUpAll(loadFonts);

  const phone = Phone(Size(392, 852)), site = Phone(Size(1280, 860), bars: false);

  /// Saves what's on the screen, half as large again as it's shown.
  Future<void> picture(WidgetTester tester, String name) async {
    final view = tester.binding.renderViews.single, layer = view.debugLayer! as OffsetLayer;
    await tester.runAsync(() async {
      final shot = await layer.toImage(view.paintBounds, pixelRatio: 0.75);
      final dots = (await shot.toByteData())!;
      final all = img.Image.fromBytes(
        width: shot.width,
        height: shot.height,
        bytes: dots.buffer,
        numChannels: 4,
      ).convert(numChannels: 3);
      shot.dispose();
      File('web/docs/pictures/$name.webp')
        ..createSync(recursive: true)
        ..writeAsBytesSync(img.encodeWebP(all, lossless: false, quality: 80, method: 6));
    });
  }

  /// Opens the example. Its odd paise land with somebody else each time, so this goes on until
  /// the sum on Home is the one that all the pictures have.
  Future<Map<String, Map<String, Object?>>> example(
    WidgetTester tester, {
    required Phone phone,
    Map<String, Object> settings = const {},
  }) async {
    while (true) {
      final all = await openApp(tester, phone: phone, demo: true, settings: settings);
      final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
      if (app.read(standingsProvider(Kind.all)).net == 1448809) {
        await settle(tester, frames: 60);
        return all;
      }
      await closeApp(tester);
    }
  }

  GoRouter router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Shell)));

  Future<void> go(WidgetTester tester, String to) async {
    router(tester).go(to);
    await settle(tester, frames: 24);
  }

  String idOf(Map<String, Map<String, Object?>> all, String under, String name) => all.entries
      .firstWhere(
        (e) => e.key.startsWith(under) && !e.key.substring(under.length).contains('/') && e.value['name'] == name,
      )
      .key
      .substring(under.length);

  testWidgets('a phone', (tester) async {
    final all = await example(tester, phone: phone);
    final goa = idOf(all, 'groups/', 'Goa trip'), ravi = idOf(all, 'users/local/people/', 'Ravi Kumar');
    await picture(tester, 'phone-home');
    for (final (to, name) in [
      ('/friends', 'friends'),
      ('/people/p-$ravi', 'friend'),
      ('/groups', 'groups'),
      ('/groups/$goa', 'group'),
      ('/activity', 'activity'),
      ('/spending', 'spending'),
      ('/private/$ravi', 'personal'),
      ('/private/$ravi/show', 'public'),
    ]) {
      await go(tester, to);
      await picture(tester, 'phone-$name');
    }

    await go(tester, '/groups/$goa');
    await tester.tap(find.text('Balances'));
    await settle(tester, frames: 12);
    await picture(tester, 'phone-balances');

    // Ravi is one of the first in the row of faces.
    await go(tester, '/private/add');
    await tester.tap(find.text('Ravi'));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).first, '500');
    await settle(tester, frames: 12);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester, frames: 12);
    await picture(tester, 'phone-debt');
    router(tester).go('/');
    await settle(tester, frames: 12);
    // It asks before what was typed is gone.
    await tester.tap(find.text('Leave'));
    await settle(tester, frames: 12);

    await go(tester, '/');
    showQuickAdd(tester.element(find.byType(Shell))).ignore();
    await settle(tester, frames: 10);
    await tester.enterText(find.byType(EditableText).first, 'Dinner 1200 with Ravi and Priya');
    await settle(tester, frames: 12);
    await picture(tester, 'phone-quick');
    await tester.tap(find.text('Next').evaluate().isEmpty ? find.text('Continue') : find.text('Next'));
    await settle(tester, frames: 24);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester, frames: 12);
    await picture(tester, 'phone-bill');
    await closeApp(tester);
  });

  testWidgets('paying on a phone', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const pay = MethodChannel('splitlr/pay');
    messenger.setMockMethodCallHandler(
      pay,
      (call) async => [
        for (final app in examplePayApps) {'id': app.id, 'name': app.name, 'icon': null},
      ],
    );
    addTearDown(() => messenger.setMockMethodCallHandler(pay, null));
    final all = await example(tester, phone: phone);
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final meena = app.read(personProvider(idOf(all, 'users/local/people/', 'Meena Iyer')))!;
    await tester.runAsync(() => app.read(ledgerProvider).editPerson(meena, upiId: 'meena@okbank'));
    await go(tester, '/groups/${idOf(all, 'groups/', 'Flat 402')}/settle');
    await picture(tester, 'phone-settle');
    await tester.tap(find.text('Pay'));
    await settle(tester, frames: 20);
    await picture(tester, 'phone-pay');
    await closeApp(tester);
  });

  testWidgets('with an account', (tester) async {
    const asha = Me(uid: Me.guestUid, name: 'Asha');
    // ignore: invalid_use_of_visible_for_testing_member, this is a test
    SharedPreferences.setMockInitialValues({});
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    final store = LocalStore((await tester.runAsync(() => newDatabaseFactoryMemory().openDatabase('all.db')))!);
    await tester.runAsync(() => seedDemo(store, prefs));
    final goa = idOf((await tester.runAsync(store.everything))!, 'groups/', 'Goa trip');
    await openApp(
      tester,
      phone: phone,
      cloud: FakeCloud(() async => asha, current: asha, store: store),
      frames: 40,
    );
    await go(tester, '/groups/$goa/invite');
    await picture(tester, 'phone-invite');
    await go(tester, '/settings');
    await picture(tester, 'phone-settings');
    await closeApp(tester);
  });

  testWidgets('the website', (tester) async {
    final all = await example(tester, phone: site);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester, frames: 12);
    await picture(tester, 'web-home');
    await go(tester, '/people/p-${idOf(all, 'users/local/people/', 'Ravi Kumar')}');
    await picture(tester, 'web-friends');
    await go(tester, '/groups/${idOf(all, 'groups/', 'Goa trip')}');
    await picture(tester, 'web-group');
    await closeApp(tester);
  });

  testWidgets('in the dark', (tester) async {
    for (final (size, name) in [(phone, 'phone'), (site, 'web')]) {
      await example(tester, phone: size, settings: {'look': 'dark'});
      await tester.pump(const Duration(seconds: 6));
      await settle(tester, frames: 12);
      await picture(tester, '$name-home-dark');
      await closeApp(tester);
    }
  });

  testWidgets('someone new', (tester) async {
    for (final (size, name) in [(phone, 'phone'), (site, 'web')]) {
      await openApp(tester, phone: size, frames: 40);
      await picture(tester, '$name-new');
      await closeApp(tester);
    }
  });
}
