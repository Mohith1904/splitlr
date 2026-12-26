import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app/state.dart';
import '../services/page.dart';
import '../services/start_times.dart';
import 'kit.dart';
import 'opening.dart';
import 'own_pictures.dart';
import 'seat.dart';

/// Plays the opening over the website's Home, once per visit. Home gets ready behind the
/// film that the website starts with, see [Front]. When that opens, the pieces come in.
/// Any click or key ends it, and nobody who has asked for less movement sees it at all.
class HomeOpening extends ConsumerStatefulWidget {
  const HomeOpening({super.key, required this.child});
  final Widget child;

  /// Phones open quietly.
  static bool plays = kIsWeb;

  /// How many milliseconds a frame can take before the pieces stay where they are.
  @visibleForTesting
  static int slowest = 110;

  /// What's in front of it meanwhile.
  @visibleForTesting
  static Front curtain = front;

  static bool _seen = false;

  /// The next time counts as the first one again.
  static void forget() => _seen = false;

  @override
  ConsumerState<HomeOpening> createState() => _HomeOpeningState();
}

class _HomeOpeningState extends ConsumerState<HomeOpening> with SingleTickerProviderStateMixin {
  /// Where the story is.
  final _clock = ValueNotifier(openingLength);

  /// Putting Home together takes a moment in which nothing else happens, so what's in
  /// front of it comes first.
  bool _built = true;

  /// Where the pieces couldn't keep up, it opens onto a page that is complete.
  bool _able = true;

  late final _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  bool _playing = false, _asked = false, _mayMove = false;
  int _run = 0;
  Timer? _limit;

  /// Story time per real millisecond.
  static final _pace = (openingLength - openingStart) / openingTakes.inMilliseconds;

  /// The longest a frame can take, in milliseconds, before the story waits for it. It
  /// never jumps far ahead, however busy the computer is, and isn't slower than planned on
  /// any that can show it at all.
  static const _patience = 90.0;

  /// The moments that are rehearsed: the fewest that together draw everything the way any
  /// moment of the story does. Found by noting which shaders each one uses, with bills and
  /// without. The most useful ones come first, in case there's no time for all.
  static const _poses = <double>[1770, 2505, 825, 1395, 1920, 1995, 510, 1665, 1065, 1680, openingLength];

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mayMove = !MediaQuery.disableAnimationsOf(context) && !MediaQuery.accessibleNavigationOf(context);
    if (!_mayMove) _end();
    if (_asked) return;
    _asked = true;
    if (HomeOpening.plays && !HomeOpening._seen && _mayMove && ref.read(settingsProvider).opening) unawaited(_start());
  }

  Future<void> _start({bool again = false}) async {
    try {
      await _play(again: again);
    } on Object {
      // Whatever goes wrong with the show, the page behind it opens.
      if (mounted) _end();
      rethrow;
    }
  }

  Future<void> _play({bool again = false}) async {
    final run = ++_run, curtain = HomeOpening.curtain, there = curtain.up;
    bool gone() => !mounted || run != _run;
    HomeOpening._seen = _playing = true;
    _ticker.stop();
    // The website loads behind its film, so that's running already.
    if (!there) curtain.play(again ? Film.short : Film.logo);
    curtain.hold();
    _clock.value = _able ? openingStart : openingLength;
    if (!again) {
      if (!there) {
        _built = false;
        await _frame();
        await _frame();
        if (gone()) return;
        setState(() => _built = true);
      }
      await _ready();
      if (gone()) return;
      // Still nothing after all that: no point in making a show of it.
      if (ref.read(loadingProvider)) return _end();
      StartTimes.note('Pictures there');
      final able = await _rehearse(gone);
      if (gone()) return;
      _able = able;
      _clock.value = able ? openingStart : openingLength;
    }
    StartTimes.note('Ready');
    await curtain.open();
    StartTimes.note('Home opens');
    if (gone()) return;
    if (!_able) return _end();
    _last = Duration.zero;
    unawaited(_ticker.start());
  }

  static Future<void> _frame() {
    WidgetsBinding.instance.scheduleFrame();
    return WidgetsBinding.instance.endOfFrame;
  }

  /// Waits until there is something to show, though never long.
  Future<void> _ready() async {
    final ready = Completer<void>();
    void go() => ready.isCompleted ? null : ready.complete();
    _limit?.cancel();
    _limit = Timer(const Duration(milliseconds: 3500), go);
    unawaited(_prepare().then((_) => go()));
    await ready.future;
    _limit?.cancel();
  }

  Future<void> _prepare() async {
    if (ref.read(loadingProvider)) {
      final loaded = Completer<void>();
      final sub = ref.listenManual(loadingProvider, (_, busy) {
        if (!busy && !loaded.isCompleted) loaded.complete();
      });
      await loaded.future;
      sub.close();
    }
    // Names that are new get their figure first.
    await _frame();
    if (!mounted) return;
    final pictures = ownPictures(context);
    HomePictures.remember(ref.read(prefsProvider), pictures.names);
    await pictures.there;
  }

  /// Runs through the story behind the film, one moment per frame. The first time
  /// anything is drawn, the browser has to make what it needs for it, and that would
  /// otherwise hold up the pieces while they move. It only fills the time that the film
  /// takes anyway: nobody should look at the name just because of this.
  ///
  /// Returns whether this computer is fast enough for them to move at all.
  Future<bool> _rehearse(bool Function() gone) async {
    for (final (i, t) in _poses.indexed) {
      if (i > 1 && HomeOpening.curtain.over) break;
      _clock.value = t;
      await _frame();
      if (gone()) return true;
    }
    // Nothing in the first two is new any more, so they show how long a frame takes.
    final time = Stopwatch()..start();
    for (final i in const [0, 1, 0]) {
      _clock.value = _poses[i];
      await _frame();
      if (gone()) return true;
    }
    return time.elapsedMilliseconds < 3 * HomeOpening.slowest;
  }

  void _tick(Duration now) {
    final ms = (now - _last).inMicroseconds / 1000;
    _last = now;
    _clock.value = math.min(openingLength, _clock.value + math.min(ms, _patience) * _pace);
    if (_clock.value == openingLength) _end();
  }

  void _end() {
    if (!_playing) return;
    _playing = false;
    _run++;
    _ticker.stop();
    _clock.value = openingLength;
    if (!_built) setState(() => _built = true);
    StartTimes.note('All in place');
    unawaited(HomeOpening.curtain.open());
  }

  bool _key(KeyEvent e) {
    if (e is KeyDownEvent) _end();
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _limit?.cancel();
    _ticker.dispose();
    _clock.dispose();
    // Nobody else would open it.
    if (_playing) unawaited(HomeOpening.curtain.open());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _end(),
    child: Opening(
      clock: _clock,
      lands: {for (final (i, g) in ref.watch(seatGuestsProvider).indexed) ?g.key: seatLands[i]},
      again: HomeOpening.plays && _mayMove ? () => _start(again: true) : null,
      child: _built ? widget.child : const SizedBox.expand(),
    ),
  );
}
