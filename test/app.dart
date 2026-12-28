import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/dev/demo.dart';
import 'package:splitlr/main.dart';
import 'package:splitlr/services/cloud.dart';
import 'package:splitlr/ui/cut.dart';
import 'package:splitlr/ui/lettering.dart';

/// The app's own fonts, so pages come out as wide and as tall as they really are.
Future<void> loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fonts = json.decode(await rootBundle.loadString('FontManifest.json')) as List<Object?>;
  for (final f in fonts.cast<Map<String, Object?>>()) {
    final loader = FontLoader(f['family']! as String);
    for (final a in (f['fonts']! as List<Object?>).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(a['asset']! as String));
    }
    await loader.load();
  }
  await Lettering.load(wide: false);
  await Lettering.load(wide: true);
}

/// Starts the whole app on a phone, [behind] something if that's given, and returns
/// everything stored in it.
Future<Map<String, Map<String, Object?>>> openApp(
  WidgetTester tester, {
  Phone phone = const Phone(Size(392, 852)),
  bool demo = false,
  Map<String, Object> settings = const {},
  int frames = 6,
  Cloud? cloud,
  Widget Function(Widget app)? behind,
}) async {
  final db = await tester.runAsync(() => newDatabaseFactoryMemory().openDatabase('t.db'));
  final store = LocalStore(db!);
  // LOOK=dark with SHOTS set photographs the pages in dark mode.
  SharedPreferences.setMockInitialValues({'guestName': 'Asha', 'look': ?Platform.environment['LOOK'], ...settings});
  final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
  if (demo) await tester.runAsync(() => seedDemo(store, prefs));
  phone.apply(tester);
  final app = ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      localStoreProvider.overrideWithValue(store),
      cloudProvider.overrideWithValue(cloud),
    ],
    child: const SplitlrApp(),
  );
  await tester.pumpWidget(behind?.call(app) ?? app);
  await settle(tester, frames: frames);
  return (await tester.runAsync(store.everything))!;
}

/// Lets storage answer and animations finish.
Future<void> settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 10));
}

class Phone {
  const Phone(this.size, {this.text = 1, this.keyboard = 0, this.bars = true});
  final Size size;
  final double text, keyboard;

  /// A phone's clock at the top and buttons at the bottom.
  final bool bars;
  double get statusBar => bars ? 32 : 0;
  double get buttons => bars ? 48 : 0;

  void apply(WidgetTester tester) {
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    tester.view.viewPadding = FakeViewPadding(top: statusBar * 2, bottom: buttons * 2);
    tester.view.padding = FakeViewPadding(top: statusBar * 2, bottom: keyboard > 0 ? 0 : buttons * 2);
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
    tester.platformDispatcher.textScaleFactorTestValue = text;
  }

  /// Anything you can tap that sits under a bar or the keyboard, and doesn't
  /// scroll out from under it.
  Iterable<String> covered(WidgetTester tester) sync* {
    final low = size.height - (keyboard > 0 ? keyboard : buttons);
    for (final e in find.byWidgetPredicate((w) => w is InkResponse || w is EditableText).evaluate()) {
      if (Scrollable.maybeOf(e) != null) continue;
      final box = e.renderObject! as RenderBox;
      if (!box.hasSize || box.size.isEmpty) continue;
      final r = box.localToGlobal(Offset.zero) & box.size;
      if (!(Offset.zero & size).overlaps(r)) continue;
      if (r.center.dy < statusBar || r.center.dy > low) yield 'something at $r is covered';
    }
  }
}

/// Saves a picture of the page when SHOTS names a folder, to look at by eye.
Future<void> photograph(WidgetTester tester, String name) async {
  final folder = Platform.environment['SHOTS'];
  if (folder == null) return;
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(view.paintBounds);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/${name.replaceAll(RegExp('[ /]'), '_')}.png').writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

/// Where the cut in a black button goes through its words, or where one stands beside
/// another button and has no room for a cut.
List<String> cutWords(WidgetTester tester) {
  final wrong = <String>[];
  for (final e in find.byType(FilledButton).evaluate()) {
    final here = find.byElementPredicate((x) => x == e);
    final shape = tester.widget<Material>(find.descendant(of: here, matching: find.byType(Material)).first).shape;
    final box = tester.getRect(find.descendant(of: here, matching: find.byType(Material)).first);
    final words = find.descendant(of: here, matching: find.byType(RichText)).evaluate().where((t) {
      // Icons are letters too, and the arrow of Settle up is meant to be behind the cut.
      final style = (t.widget as RichText).text.style;
      return !(style?.fontFamily ?? '').contains('Lucide') &&
          (t.widget as RichText).text.toPlainText().trim().isNotEmpty;
    });
    final said = words.map((t) => (t.widget as RichText).text.toPlainText()).join(' ');
    if (shape is! CutPill) {
      if (shape is! StadiumBorder) wrong.add('$said: neither whole nor cut');
      continue;
    }
    final row = e.findAncestorWidgetOfExactType<Row>();
    final others = row?.children.where((w) => w is Expanded && w.child is OutlinedButton) ?? const [];
    if (others.isNotEmpty) wrong.add('$said: cut, though it stands beside another button');
    for (final t in words) {
      final r = tester.getRect(find.byElementPredicate((x) => x == t));
      // The cut leans, so it's nearest to the lower end of the words.
      final cut = box.left + CutPill.middle(box.size) + (box.center.dy - r.bottom) * lean;
      if (r.right > cut - 2) wrong.add('$said: ${(r.right - cut).toStringAsFixed(1)} px into the cut');
    }
  }
  return wrong;
}
