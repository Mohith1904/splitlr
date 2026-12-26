import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/money.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/services/page.dart';
import 'package:splitlr/ui/art.dart';
import 'package:splitlr/ui/balances_tile.dart';
import 'package:splitlr/ui/friends.dart';
import 'package:splitlr/ui/home_opening.dart';
import 'package:splitlr/ui/opening.dart';
import 'package:splitlr/ui/seat.dart';

import 'app.dart';

const laptop = Phone(Size(1280, 860), bars: false);

/// Stands in for the page in front of the website, web/film.js.
class Curtain implements Front {
  Curtain({this.up = true});

  @override
  bool up;

  /// What it was asked to show, and what it did.
  final films = <Film>[], log = <String>[];

  /// While its film runs, it doesn't open.
  bool runs = false;
  Completer<void>? _opens;

  @override
  void play(Film film) {
    films.add(film);
    up = true;
  }

  /// While its film runs there's time for a rehearsal.
  @override
  bool get over => !up || !runs;

  @override
  void hold() => log.add('hold');

  @override
  Future<void> open() async {
    if (!up) return;
    log.add('open');
    if (runs) await (_opens ??= Completer<void>()).future;
    up = false;
  }

  void finish() {
    runs = false;
    _opens?.complete();
    _opens = null;
  }

  @override
  Future<void> get opened async {}
}

late Curtain curtain;

/// The website's Home with sample data. [run] is how far into the opening to go,
/// or null for past it.
Future<ValueListenable<double>> website(
  WidgetTester tester, {
  double? run = 0,
  Map<String, Object> settings = const {},
}) async {
  await openApp(tester, phone: laptop, demo: true, settings: settings);
  if (run == null) {
    await opened(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await settle(tester);
  } else {
    await until(tester, run);
  }
  return clockOf(tester);
}

/// One frame. The pictures come from real files, so they take real time.
Future<void> frame(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
  await tester.pump(const Duration(milliseconds: 40));
}

/// Lets Home get ready, until nothing is in front of it any more.
Future<void> opened(WidgetTester tester) async {
  for (var i = 0; i < 300 && curtain.up; i++) {
    await frame(tester);
  }
  expect(curtain.up, isFalse);
}

/// Lets the opening go on to [goal], frame by frame, because it never jumps.
Future<void> until(WidgetTester tester, double goal) async {
  await opened(tester);
  for (var i = 0; i < 300 && clockOf(tester).value < goal; i++) {
    await frame(tester);
  }
}

ValueListenable<double> clockOf(WidgetTester tester) => tester.widget<Opening>(find.byType(Opening)).clock;

void main() {
  setUpAll(loadFonts);
  setUp(() {
    HomeOpening.forget();
    HomeOpening.plays = true;
    HomeOpening.curtain = curtain = Curtain();
  });
  tearDown(() {
    HomeOpening.plays = false;
    HomeOpening.curtain = front;
  });

  testWidgets('everything comes in, and ends up where it belongs', (tester) async {
    final clock = await website(tester, run: -50);
    // FILM picks the moments to photograph, together with SHOTS.
    final film = [for (final s in (Platform.environment['FILM'] ?? '').split(',')) ?double.tryParse(s)];
    for (final t in film.isEmpty ? [for (var t = -40.0; t < openingLength; t += 120) t] : film) {
      await until(tester, t);
      if (film.isNotEmpty) await photograph(tester, 'at ${(1000 + t).round().toString().padLeft(4, '0')}');
      expect(tester.takeException(), isNull, reason: 'at $t');
    }
    await until(tester, openingLength);
    await tester.pump(const Duration(seconds: 1));
    expect(clock.value, openingLength);
    if (film.isNotEmpty) await photograph(tester, 'at end');
    for (final e in tester.widgetList<Enter>(find.byType(Enter))) {
      final p = e.moves(openingLength);
      expect((p.x, p.y, p.turn, p.sx, p.sy, p.fade), (0, 0, 0, 1, 1, 1), reason: '${e.child}');
    }
    for (final u in tester.widgetList<Uncover>(find.byType(Uncover))) {
      expect(u.covered(openingLength), EdgeInsets.zero, reason: '${u.child}');
    }
    await closeApp(tester);
  });

  testWidgets('a click ends it, and still does what it was for', (tester) async {
    final clock = await website(tester, run: 1800);
    await tester.tap(find.text('Friends').first);
    expect(clock.value, openingLength);
    await settle(tester);
    expect(find.byType(FriendsPage), findsOneWidget);

    // Once per visit is enough.
    await tester.tap(find.text('Home'));
    await settle(tester);
    expect(clockOf(tester).value, openingLength);

    // Unless you ask for it. Then the end of the film comes first.
    expect(curtain.films, isEmpty);
    curtain.runs = true;
    await tester.tap(find.byType(Wordmark));
    await settle(tester);
    expect(curtain.films, [Film.short]);
    expect(clockOf(tester).value, openingStart);
    curtain.finish();
    await until(tester, 500);
    expect(clockOf(tester).value, inInclusiveRange(500, 600));
    await closeApp(tester);
  });

  testWidgets('any key ends it', (tester) async {
    final clock = await website(tester, run: 900);
    expect(clock.value, inInclusiveRange(900, 1000));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(clock.value, openingLength);
    await tester.pump(const Duration(milliseconds: 40));
    expect(clock.value, openingLength);
    await closeApp(tester);
  });

  testWidgets('Home gets ready behind the film, and starts to move when that opens', (tester) async {
    curtain.runs = true;
    await openApp(tester, phone: laptop, demo: true, frames: 1);
    expect(curtain.log, ['hold']);
    final seen = <double>{};
    for (var i = 0; i < 300 && !curtain.log.contains('open'); i++) {
      await frame(tester);
      seen.add(clockOf(tester).value);
    }
    // All of it has been drawn once, and now nothing of it shows.
    expect(seen.length, greaterThan(10));
    expect(seen, contains(openingLength));
    await settle(tester);
    expect((clockOf(tester).value, curtain.up), (openingStart, true));
    expect(curtain.films, isEmpty);
    expect(find.byType(SeatScene), findsOneWidget);

    curtain.finish();
    await frame(tester);
    await frame(tester);
    expect(clockOf(tester).value, inInclusiveRange(openingStart, 100));
    await until(tester, openingLength);
    expect(clockOf(tester).value, openingLength);
    expect(curtain.log, ['hold', 'open']);
    await closeApp(tester);
  });

  testWidgets('people who come from another page only see the logo first', (tester) async {
    curtain
      ..up = false
      ..runs = true;
    await openApp(tester, phone: laptop, demo: true, frames: 1);
    // It covers the page before Home is put together, which takes a moment.
    expect(curtain.films, [Film.logo]);
    expect(curtain.log, ['hold']);
    for (var i = 0; i < 300 && !curtain.log.contains('open'); i++) {
      await frame(tester);
    }
    expect(find.byType(SeatScene), findsOneWidget);
    curtain.finish();
    await until(tester, openingLength);
    await closeApp(tester);
  });

  testWidgets('leaving while Home gets ready keeps nobody waiting', (tester) async {
    await openApp(tester, phone: laptop, demo: true, frames: 1);
    expect(curtain.up, isTrue);
    expect(curtain.log, ['hold']);
    GoRouter.of(tester.element(find.byType(HomeOpening))).go('/friends');
    await settle(tester);
    expect(find.byType(FriendsPage), findsOneWidget);
    expect(curtain.up, isFalse);
    await closeApp(tester);
  });

  testWidgets('a computer that is too slow only sees the page open', (tester) async {
    HomeOpening.slowest = 0;
    addTearDown(() => HomeOpening.slowest = 110);
    await openApp(tester, phone: laptop, demo: true);
    await opened(tester);
    // Everything is where it belongs already, and stays there.
    for (var i = 0; i < 10; i++) {
      expect(clockOf(tester).value, openingLength);
      await frame(tester);
    }
    // The same when it is played again.
    await tester.tap(find.byType(Wordmark));
    await opened(tester);
    await frame(tester);
    expect(clockOf(tester).value, openingLength);
    await closeApp(tester);
  });

  testWidgets('a frame that takes long holds the story up, it never jumps', (tester) async {
    final clock = await website(tester, run: 300);
    // As planned while there are eleven frames a second, so only few computers see it slower.
    for (final (ms, most) in [(16, 20), (40, 50), (90, 110), (700, 110), (3000, 110)]) {
      final before = clock.value;
      await tester.pump(Duration(milliseconds: ms));
      expect(clock.value - before, inInclusiveRange(most * 0.9, most), reason: '$ms ms');
    }
    await closeApp(tester);
  });

  testWidgets('what moves is not built again, and nothing is left of it afterwards', (tester) async {
    final clock = ValueNotifier(0.0);
    var builds = 0;
    final child = Builder(
      builder: (_) {
        builds++;
        return const SizedBox.square(dimension: 100, child: ColoredBox(color: Colors.white));
      },
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Opening(
          clock: clock,
          child: Center(
            child: Enter(arrive(const Pose(x: 200, fade: 0), at: 100, ms: 100, curve: Curves.linear), child: child),
          ),
        ),
      ),
    );
    final box = tester.renderObject<RenderBox>(find.byType(SizedBox));
    final home = tester.getTopLeft(find.byType(Enter));
    double away() => box.localToGlobal(Offset.zero).dx - home.dx;
    expect(tester.layers.whereType<OpacityLayer>(), isEmpty);
    expect(away(), 200);

    clock.value = 150;
    await tester.pump();
    expect(away(), 100);
    expect(tester.renderObject(find.byType(Enter)).isRepaintBoundary, isTrue);
    expect(tester.layers.whereType<OpacityLayer>().single.alpha, 128);
    // The layer it fades in is about as large as it is itself.
    final room = tester.layers.whereType<ClipRectLayer>().single.clipRect!;
    expect(room.size, const Size(180, 180));

    clock.value = 200;
    await tester.pump();
    expect(away(), 0);
    expect(tester.layers.whereType<OpacityLayer>(), isEmpty);
    expect(tester.renderObject(find.byType(Enter)).isRepaintBoundary, isFalse);
    expect(builds, 1);
    clock.dispose();
  });

  testWidgets('it can be turned off', (tester) async {
    await openApp(tester, phone: laptop, demo: true, settings: {'opening': false});
    expect(clockOf(tester).value, openingLength);
    expect([...curtain.films, ...curtain.log], isEmpty);
    await closeApp(tester);
  });

  testWidgets('it stays away from people who asked for less movement', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    await openApp(tester, phone: laptop, demo: true);
    expect(clockOf(tester).value, openingLength);
    // The logo is a plain link home for them.
    await tester.tap(find.byType(Wordmark));
    await tester.pump();
    expect(clockOf(tester).value, openingLength);
    expect([...curtain.films, ...curtain.log], isEmpty);
    await closeApp(tester);
  });

  testWidgets('phones open quietly', (tester) async {
    await openApp(tester, demo: true);
    expect([...curtain.films, ...curtain.log], isEmpty);
    expect(find.byType(Opening), findsNothing);
    expect(find.byType(SeatScene), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('your share of the newest bill shows for a few seconds, once', (tester) async {
    await website(tester, run: null);
    final app = ProviderScope.containerOf(tester.element(find.byType(SeatScene)));
    final (b, e) = app.read(latestBillsProvider(Kind.all)).firstWhere((it) => (it.$2.owed[it.$1.meId] ?? 0) > 0);
    final pin = find.byType(PicturePin);
    expect(find.descendant(of: pin, matching: find.text(e.title)), findsOne);
    expect(tester.widget<PicturePin>(pin).amount, formatMoney(e.owed[b.meId]!, e.currency));
    await photograph(tester, 'share');
    await tester.pump(const Duration(seconds: 3));
    expect(pin, findsOne);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(pin, findsNothing);
    await photograph(tester, 'share gone');

    // Not again when you come back.
    final router = GoRouter.of(tester.element(find.byType(SeatScene)));
    router.go('/friends');
    await settle(tester);
    router.go('/');
    await settle(tester);
    expect(find.byType(SeatScene), findsOne);
    expect(pin, findsNothing);

    // A new bill has something new to say.
    final long = Entry(
      id: 'new',
      groupId: b.group.id,
      kind: EntryKind.expense,
      title: 'A bill with quite a long name',
      amount: e.amount,
      currency: e.currency,
      date: today(),
      paid: e.paid,
      owed: e.owed,
      split: e.split,
    );
    await tester.runAsync(() => app.read(ledgerProvider).saveEntry(b.group, long));
    await settle(tester);
    expect(find.descendant(of: pin, matching: find.text('A bill with quite a long name')), findsOne);
    await photograph(tester, 'share new');
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 400));
    expect(pin, findsNothing);
    await closeApp(tester);
  });

  testWidgets('friends on the seat say what is between you, and open their row', (tester) async {
    await website(tester, run: null);
    final app = ProviderScope.containerOf(tester.element(find.byType(SeatScene)));
    final guests = app.read(seatGuestsProvider);
    // The odd paisa of a bill can go to anyone, so amounts are taken as they are.
    final all = app.read(standingsProvider(Kind.all));
    String owed(String name) => standingMoney(all.owed.firstWhere((s) => s.name.startsWith(name)), 'INR');
    expect(guests.map((g) => g.said).toSet(), {
      'You',
      'Ravi owes you ${owed('Ravi')}',
      'Arjun owes you ${owed('Arjun')}',
      'Priya owes you ${owed('Priya')}',
      'You owe Meena ${standingMoney(all.owe.single, 'INR')}',
    });

    Offset feetOf(int place) => tester.getCenter(
      find.byWidgetPredicate(
        (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.contains('/$place-'),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    for (var place = 0; place < 5; place++) {
      await mouse.moveTo(feetOf(place));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(PicturePin), findsNWidgets(2), reason: 'place $place');
      // Only the name and the amount to look at, the whole sentence to listen to.
      final pin = tester.widget<PicturePin>(find.widgetWithText(PicturePin, guests[place].tag!));
      expect(pin.said, guests[place].said);
      // The whole tag shows, clear of the button and the photos.
      final tag = tester.getRect(find.widgetWithText(PicturePin, guests[place].tag!));
      final button = tester.getRect(find.widgetWithText(FilledButton, 'Settle up'));
      expect(tag.overlaps(button), isFalse, reason: guests[place].tag);
    }
    await mouse.moveTo(const Offset(100, 560));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(PicturePin), findsOneWidget);

    expect(find.text("I've paid"), findsNothing);
    final meena = guests.indexWhere((g) => g.tag!.contains('Meena'));
    await tester.tapAt(feetOf(meena), kind: PointerDeviceKind.mouse);
    await settle(tester);
    expect(app.read(openPersonProvider), guests[meena].key);
    expect(find.text("I've paid"), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('paying someone back can be undone', (tester) async {
    await website(tester, run: null);
    final app = ProviderScope.containerOf(tester.element(find.byType(SeatScene)));
    (int, int) sums() {
      final s = app.read(standingsProvider(Kind.all));
      return (s.oweTotal, s.owedTotal);
    }

    final before = sums();
    app.read(openPersonProvider.notifier).open(app.read(standingsProvider(Kind.all)).owe.single.key);
    await settle(tester);
    await tester.tap(find.text("I've paid"));
    await settle(tester);
    await settle(tester);
    expect(sums(), (0, before.$2));
    expect(find.text('All settled'), findsWidgets);
    // Nobody to settle up with, so the button goes too.
    expect(find.text('Settle up'), findsNothing);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(sums(), before);
    expect(find.text('Settle up'), findsOneWidget);
    await closeApp(tester);
  });

  group('places on the seat', () {
    test('you sit in front, the biggest balances nearest to you', () {
      final all = seatGuests(
        me: 5,
        friends: const [
          SeatGuest(9, key: 'a'),
          SeatGuest(1, key: 'b'),
          SeatGuest(1, key: 'c'),
        ],
      );
      expect(all.map((g) => g.key), [null, 'a', 'c', null, 'b']);
      expect(all.map((g) => g.figure), [5, 9, 1, 8, 1]);
    });

    test('empty places get figures nobody uses', () {
      final all = seatGuests(me: 1, friends: const [SeatGuest(8, key: 'a')]);
      expect(all.map((g) => g.figure).toSet(), hasLength(5));
      expect(all.where((g) => g.key == null && g.tag == null), hasLength(3));
    });
  });
}
