import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/services/film_clip.dart';
import 'package:splitlr/services/page.dart';
import 'package:splitlr/ui/friends.dart';
import 'package:splitlr/ui/own_pictures.dart';
import 'package:splitlr/ui/phone_start.dart';

import 'app.dart';

/// A film that goes on with the test's own clock.
class FakeClip implements FilmClip {
  FakeClip(this.now, {this.works = true});
  final DateTime Function() now;
  final bool works;
  DateTime? started;
  bool closed = false;

  @override
  Future<bool> load() async => works;
  @override
  Widget get view => const ColoredBox(color: Color(0xFF7A9B76), child: SizedBox.expand());
  @override
  Future<void> play() async => started = now();
  @override
  Future<Duration> at() async => now().difference(started!);
  @override
  Future<void> close() async => closed = true;
}

void main() {
  setUpAll(loadFonts);

  test('all of the film is for the first time, and now and then for people who are not in', () {
    final now = DateTime(2026, 12, 25, 12);
    Film film({int? days, required bool isIn}) => filmNow(
      seen: days == null ? null : now.subtract(Duration(days: days, minutes: 1)),
      isIn: isIn,
      now: now,
    );
    expect(film(isIn: false), Film.whole);
    expect(film(isIn: true), Film.whole, reason: 'the data or the cache was cleared');
    expect(
      [for (var d = 0; d < 6; d++) film(days: d, isIn: false) == Film.whole],
      [false, false, false, true, true, true],
    );
    expect([for (var d = 0; d < 60; d++) film(days: d, isIn: true)], everyElement(Film.logo));
    expect(filmNow(seen: now.add(const Duration(hours: 2)), isIn: false, now: now), Film.logo);

    expect(mayFill(null, now), isTrue);
    expect(mayFill(now.subtract(const Duration(hours: 5)), now), isFalse);
    expect(mayFill(now.subtract(const Duration(hours: 25)), now), isTrue);
  });

  late List<FakeClip> clips;
  late int noted;

  /// Opens a made-up app that takes [loads] milliseconds to get ready.
  Future<void> start(
    WidgetTester tester,
    Film? film, {
    int loads = 100,
    bool mayFill = false,
    bool works = true,
    bool direct = false,
    bool silent = false,
  }) async {
    clips = [];
    noted = 0;
    const Phone(Size(392, 852)).apply(tester);
    await tester.pumpWidget(
      PhoneStart(
        load: () async {
          await Future<void>.delayed(Duration(milliseconds: loads));
          return (_App(silent: silent), direct);
        },
        film: () async => film,
        mayFill: () async => mayFill,
        onFilm: () async => noted++,
        clip: () {
          clips.add(FakeClip(tester.binding.clock.now, works: works));
          return clips.last;
        },
      ),
    );
  }

  /// Lets [ms] go by, frame by frame. The film's grain is made outside of the test's time.
  Future<void> wait(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 20) {
      if (t % 200 == 0) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// How long it takes until the page in front is cut open, and until it's gone.
  Future<(int, int)> opens(WidgetTester tester) async {
    int? cut;
    unawaited(front.opened.then((_) => cut = -1));
    for (var t = 0; t < 20000; t += 20) {
      await wait(tester, 20);
      if (cut == -1) cut = t;
      if (!front.up) return (cut!, t);
    }
    throw StateError('It never opened');
  }

  testWidgets('every day only the logo gets its name, and the app is there', (tester) async {
    await start(tester, Film.logo);
    for (final (i, ms) in [0, 120, 80, 80, 100, 120, 160, 160, 160, 80, 80, 80, 80, 100, 160, 200].indexed) {
      await wait(tester, ms);
      await photograph(tester, 'start-day-${'$i'.padLeft(2, '0')}');
    }
    await start(tester, Film.logo);
    await closeApp(tester);
    await start(tester, Film.logo);
    final (cut, gone) = await opens(tester);
    expect(cut, inInclusiveRange(800, 960));
    expect(gone, lessThan(1900));
    expect(clips, isEmpty);
    expect(noted, 0);
    await tester.tap(find.text('Home'));
    await closeApp(tester);
  });

  testWidgets('the first time the film plays, then the same', (tester) async {
    await start(tester, Film.whole, loads: 900);
    await wait(tester, 100);
    await photograph(tester, 'start-film-0');
    await wait(tester, 900);
    await photograph(tester, 'start-film-1');
    expect(clips.single.started, isNotNull);
    expect(noted, 1);
    final (cut, _) = await opens(tester);
    expect(cut + 1000, inInclusiveRange(4700, 5400), reason: 'about four seconds, and the name');
    expect(clips.single.closed, isTrue);
    expect(find.text('Home'), findsOne);
    await closeApp(tester);
  });

  testWidgets('a tap skips it', (tester) async {
    await start(tester, Film.whole);
    await wait(tester, 1000);
    await tester.tapAt(const Offset(200, 400));
    final (cut, _) = await opens(tester);
    expect(cut, lessThan(300));
    expect(clips.single.closed, isTrue);
    await closeApp(tester);
  });

  testWidgets('the film fills the wait when the app takes long, until it is ready', (tester) async {
    await start(tester, Film.logo, loads: 4900, mayFill: true);
    await wait(tester, 2300);
    expect(clips, isEmpty);
    await wait(tester, 800);
    expect((clips.single.started != null, noted), (true, 1));
    final (cut, _) = await opens(tester);
    expect(cut + 3100, inInclusiveRange(4900, 5300));
    expect(clips.single.closed, isTrue);
    await closeApp(tester);

    // Ready just after it began. A flash of it would look like a mistake.
    await start(tester, Film.logo, loads: 2700, mayFill: true);
    final (late, _) = await opens(tester);
    expect(clips.single.started, isNotNull);
    expect(late, inInclusiveRange(2500 + 1400, 2500 + 1900));
    await closeApp(tester);

    // It was already seen today.
    await start(tester, Film.logo, loads: 4500);
    final (later, _) = await opens(tester);
    expect(later, inInclusiveRange(4500, 4700));
    expect(clips, isEmpty);
    await closeApp(tester);
  });

  testWidgets('an app that never says it is ready is shown all the same', (tester) async {
    await start(tester, Film.logo, silent: true);
    final (cut, _) = await opens(tester);
    expect(cut, inInclusiveRange(12000, 13500));
    expect(find.text('Home'), findsOne);
    await closeApp(tester);
  });

  testWidgets('waits for the app after the film too', (tester) async {
    await start(tester, Film.whole, loads: 8000);
    final (cut, _) = await opens(tester);
    expect(cut, inInclusiveRange(8000, 8200));
    expect(clips.length, 1);
    await closeApp(tester);
  });

  testWidgets('goes on without the film on a phone that cannot play it', (tester) async {
    await start(tester, Film.whole, works: false);
    final (cut, _) = await opens(tester);
    expect(cut, lessThan(1100));
    expect((clips.single.closed, noted), (true, 0));
    await closeApp(tester);
  });

  testWidgets('nothing moves for people who asked for that, and a tapped reminder goes straight there', (tester) async {
    await start(tester, null);
    final (cut, gone) = await opens(tester);
    expect(cut, lessThan(200));
    expect(gone, lessThan(500));
    await closeApp(tester);

    await start(tester, Film.logo, direct: true);
    expect((await opens(tester)).$1, lessThan(400));
    await closeApp(tester);
  });

  testWidgets('opens onto a Home that has its pictures, though it never waits long for them', (tester) async {
    Future<int> open({required int? pictureAfter}) async {
      final pictures = _LatePictures();
      await openApp(
        tester,
        demo: true,
        frames: 0,
        behind: (app) => PhoneStart(
          load: () async => (DefaultAssetBundle(bundle: pictures, child: app), false),
          film: () async => Film.logo,
          mayFill: () async => false,
        ),
      );
      int? cut;
      unawaited(front.opened.then((_) => cut = -1));
      for (var t = 0; t < 8000; t += 20) {
        if (pictureAfter != null && t >= pictureAfter && !pictures.there.isCompleted) pictures.there.complete();
        await wait(tester, 20);
        if (cut == null) continue;
        await wait(tester, 1000);
        expect(front.up, isFalse);
        return t;
      }
      throw StateError('It never opened');
    }

    final soon = await open(pictureAfter: 0);
    expect(soon, lessThan(1400));
    await photograph(tester, 'start-home');
    // It's all there for a finger and for a screen reader.
    expect(find.bySemanticsLabel(RegExp('^All, ')), findsOne);
    await tester.tap(find.text('Friends').first);
    await settle(tester);
    expect(find.byType(FriendsPage), findsOne);
    await closeApp(tester);

    expect(await open(pictureAfter: 2200), inInclusiveRange(2200, 2400));
    await closeApp(tester);
    expect(await open(pictureAfter: null), inInclusiveRange(3000, 3300));
    await closeApp(tester);
  });

  testWidgets('nobody waits for a photo from the internet', (tester) async {
    Future<bool> done(ImageProvider picture) async {
      var there = false;
      await tester.pumpWidget(
        Center(
          key: UniqueKey(),
          child: Image(image: picture, errorBuilder: (_, _, _) => const SizedBox()),
        ),
      );
      unawaited(ownPictures(tester.element(find.byType(Center))).there.then((_) => there = true));
      await settle(tester);
      return there;
    }

    expect(await done(const NetworkImage('https://x/photo')), isTrue);
    expect(await done(ResizeImage(const NetworkImage('https://x/photo'), width: 24)), isTrue);
    expect(await done(_Never()), isFalse);
    tester.takeException();
  });

  testWidgets('can be watched again', (tester) async {
    await start(tester, Film.logo);
    await opens(tester);
    expect(front.up, isFalse);
    front.play(Film.whole);
    await wait(tester, 1000);
    expect((front.up, clips.length), (true, 1));
    final (cut, _) = await opens(tester);
    expect(cut + 1000, greaterThan(4500));
    await closeApp(tester);
    expect(front.up, isFalse);
  });
}

/// Opens the page in front as soon as it's there, like the real one.
class _App extends StatefulWidget {
  const _App({this.silent = false});
  final bool silent;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  @override
  void initState() {
    super.initState();
    if (!widget.silent) unawaited(front.open());
  }

  @override
  Widget build(BuildContext context) => const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: ColoredBox(
      color: Color(0xFFEDEDED),
      child: Center(child: Text('Home')),
    ),
  );
}

/// The app's pictures, but the ones of the seat aren't there before the test says so.
class _LatePictures extends CachingAssetBundle {
  final there = Completer<void>();

  @override
  Future<ByteData> load(String key) async {
    if (key.contains('art/seat/')) await there.future;
    return rootBundle.load(key);
  }
}

/// A picture that never comes.
class _Never extends ImageProvider<_Never> {
  @override
  Future<_Never> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Never key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);
}
