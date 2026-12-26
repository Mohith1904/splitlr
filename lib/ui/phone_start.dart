import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/film_clip.dart';
import '../services/page.dart';
import 'art.dart';
import 'theme.dart';

/// What the phone app opens with: all of the film now and then, otherwise only the logo and
/// the name. [seen] is when the film was last shown here, if ever.
///
/// It's for the first time, which clearing the app's data or its cache brings back, and
/// after that for people who aren't in yet when they haven't seen it for three days. The
/// website has the same rule in web/film.js.
Film filmNow({required DateTime? seen, required bool isIn, required DateTime now}) =>
    seen == null || (!isIn && _isDue(seen, now, 3)) ? Film.whole : Film.logo;

/// Whether the film may fill the wait when the app takes long: once a day at most.
bool mayFill(DateTime? seen, DateTime now) => seen == null || _isDue(seen, now, 1);

bool _isDue(DateTime seen, DateTime now, int days) => now.difference(seen).abs() > Duration(days: days);

/// Runs the app behind the page it opens with.
///
/// Android shows the logo on brown by itself as soon as the app is tapped, and this goes on
/// from there: the name comes out from behind the logo, and the page is cut open along the
/// logo's slash. The app gets ready meanwhile. Now and then the film plays first. A tap
/// skips all of it.
class PhoneStart extends StatefulWidget {
  const PhoneStart({
    super.key,
    required this.load,
    required this.film,
    required this.mayFill,
    this.clip = AndroidFilm.new,
    this.onFilm = noteFilm,
  });

  /// Gets what the app needs, and gives the app. That opens the page once it has something
  /// to show, see [Front.open]. The second part is whether it goes to one place right away.
  final Future<(Widget, bool)> Function() load;

  /// What to open with. Null if nothing should move.
  final Future<Film?> Function() film;
  final Future<bool> Function() mayFill;

  final FilmClip Function() clip;

  /// When all of the film is on.
  final Future<void> Function() onFilm;

  @override
  State<PhoneStart> createState() => _PhoneStartState();
}

class _PhoneStartState extends State<PhoneStart> with TickerProviderStateMixin implements Front {
  /// The logo as Android shows it: 62.4 of the 108 units of its picture, which is 288 wide.
  /// See android/app/src/main/res/drawable/mark.xml.
  static const _shown = 166.4;

  /// How long the name takes, and how long it stands there after that.
  static const _nameTakes = 650, _stands = Duration(milliseconds: 180);

  /// When the film has nothing in it but the logo, right where the page draws it.
  static const _alone = Duration(milliseconds: 4040);

  /// How long the logo stands still for the app, before its name comes all the same.
  static const _still = Duration(milliseconds: 900);

  /// How long the logo waits for the app before the film fills the time, without its name.
  static const _patience = Duration(milliseconds: 1600);

  /// Nothing in front may ever keep people out, whatever happens to the app. Then it opens
  /// all the same.
  static const _rescue = Duration(seconds: 12);

  /// How long it then stays at least, or it would only be a flash.
  static const _least = Duration(milliseconds: 1500);

  late final _name = _clock(_nameTakes), _cut = _clock(800), _breath = _clock(1100);

  /// How far the film, or the app itself, shows through the page.
  late final _through = _clock(260, back: 140);

  late final AppLifecycleListener _life;

  Widget? _app;
  FilmClip? _clip;
  ui.Image? _grain;
  double _logo = _shown;
  bool _up = true, _opens = false;
  var _ready = Completer<void>(), _tapped = Completer<void>(), _opened = Completer<void>();

  AnimationController _clock(int ms, {int? back}) => AnimationController(
    vsync: this,
    duration: Duration(milliseconds: ms),
    reverseDuration: Duration(milliseconds: back ?? ms),
  );

  @override
  void initState() {
    super.initState();
    putInFront(this);
    _life = AppLifecycleListener(onHide: _tap);
    unawaited(_start());
  }

  @override
  void dispose() {
    putInFront(null);
    _life.dispose();
    for (final clock in [_name, _cut, _breath, _through]) {
      clock.dispose();
    }
    _grain?.dispose();
    super.dispose();
  }

  // ---- what happens ----------------------------------------------------------

  Future<void> _start() async {
    final loading = widget.load();
    var there = false;

    /// Puts the app behind the page. That holds everything up for a moment, so it's while the
    /// logo stands still, or while the film plays, which Android does by itself.
    Future<void> put() async {
      final (app, _) = await loading;
      if (!mounted) return;
      if (_app == null) setState(() => _app = app);
      await WidgetsBinding.instance.endOfFrame;
    }

    unawaited(loading.then((it) => it.$2 ? _tap() : null));
    final placed = put();
    final ready = placed.then((_) => _ready.future.timeout(_rescue, onTimeout: () {})).then((_) => there = true);
    final film = await widget.film();
    if (!mounted) return;
    if (film == null) {
      await ready;
      return _open(cut: false);
    }
    // The name comes last. While it does, the app gets its bills and pictures, and by then it
    // mostly has them. The other way round the name would only stand there.
    final enough = Future<void>.delayed(_patience + const Duration(milliseconds: _nameTakes) + _stands);
    await (film == Film.whole ? _play() : Future.any([placed, Future<void>.delayed(_still), _tapped.future]));
    await _sayName();
    await _stand();
    if (!there) {
      unawaited(_breath.repeat(reverse: true));
      await Future.any([ready, enough]);
      if (!there && await widget.mayFill()) {
        await _play(until: ready);
        await _sayName();
        if (!there) unawaited(_breath.repeat(reverse: true));
      }
      await ready;
    }
    await _open();
  }

  /// Shows the film until it's over, someone taps or [until] is done. The page stays as it
  /// is if this phone can't play it, or if there's no need for it by then.
  Future<void> _play({Future<void>? until}) async {
    var needed = true;
    unawaited(until?.then((_) => needed = false));
    // It was drawn for a phone held upright.
    if (_window.width > _window.height) return;
    final clip = widget.clip();
    try {
      if (!await clip.load().timeout(_patience * 2, onTimeout: () => false)) return;
      _grain ??= await _makeGrain();
      if (!mounted || !needed || _tapped.isCompleted) return;
      setState(() => _clip = clip);
      await clip.play();
      if (!await _reaches(clip, const Duration(milliseconds: 1), _patience)) return;
      unawaited(widget.onFilm());
      unawaited(_through.forward());
      final whole = await Future.any([
        _reaches(clip, _alone, _alone * 2),
        _tapped.future.then((_) => false),
        ?until?.then((_) => _reaches(clip, _least, _alone)).then((_) => false),
      ]);
      if (!mounted) return;
      _breath
        ..stop()
        ..value = 0;
      if (whole) _logo = 337.5 / 860 * math.max(_window.width, _window.height / 2);
      _name.value = whole ? 0 : 1;
      await _through.reverse();
    } finally {
      if (mounted) setState(() => _clip = null);
      unawaited(clip.close());
    }
  }

  /// Not known yet in the very first moment, so it's asked for each time.
  Size get _window => View.of(context).physicalSize / View.of(context).devicePixelRatio;

  Future<bool> _reaches(FilmClip clip, Duration goal, Duration within) async {
    const step = Duration(milliseconds: 30);
    for (var waited = Duration.zero; mounted && _clip == clip && waited < within; waited += step) {
      if (await clip.at() >= goal) return true;
      await Future<void>.delayed(step);
    }
    return false;
  }

  Future<void> _sayName() async {
    if (_name.value == 1) return;
    await Future.any([_name.forward(), _tapped.future]);
    if (mounted && _name.value < 1) await _name.animateTo(1, duration: const Duration(milliseconds: 120));
  }

  Future<void> _stand() => Future.any([Future<void>.delayed(_stands), _tapped.future]);

  Future<void> _open({bool cut = true}) async {
    if (!mounted) return;
    // Everything behind it has been drawn once.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _breath.stop();
    setState(() => _opens = true);
    _opened.complete();
    await (cut ? _cut : _through).forward();
    if (mounted) setState(() => _up = false);
  }

  void _tap() => _tapped.isCompleted ? null : _tapped.complete();

  // ---- for the app -----------------------------------------------------------

  @override
  bool get up => _up;

  @override
  bool get over => !_up || (_clip == null && _name.value == 1);

  /// Again, for whoever wants to watch it.
  @override
  void play(Film film) {
    if (_up) return;
    _ready = Completer()..complete();
    _tapped = Completer();
    _opened = Completer();
    for (final clock in [_name, _cut, _breath, _through]) {
      clock.value = 0;
    }
    _logo = _shown;
    setState(() {
      _up = true;
      _opens = false;
    });
    unawaited(() async {
      if (film == Film.whole) await _play();
      await _sayName();
      await _stand();
      await _open();
    }());
  }

  @override
  void hold() {}

  @override
  Future<void> open() {
    if (!_ready.isCompleted) _ready.complete();
    return opened;
  }

  @override
  Future<void> get opened => _opened.future;

  // ---- how it looks ----------------------------------------------------------

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (_app case final app?) ExcludeSemantics(excluding: _up && !_opens, child: app),
        if (_up)
          IgnorePointer(
            ignoring: _opens,
            child: _opens
                ? _page()
                : AnnotatedRegion<SystemUiOverlayStyle>(
                    value: barsFor(Brightness.dark),
                    child: Semantics(
                      container: true,
                      label: 'Opening Splitlr',
                      child: Listener(behavior: HitTestBehavior.opaque, onPointerDown: (_) => _tap(), child: _page()),
                    ),
                  ),
          ),
      ],
    ),
  );

  Widget _page() => Stack(
    fit: StackFit.expand,
    children: [
      if (_clip case final clip?)
        ColoredBox(
          color: _brown,
          child: CustomPaint(
            foregroundPainter: _GrainPainter(_grain!, View.of(context).devicePixelRatio),
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox.fromSize(size: FilmClip.size, child: clip.view),
            ),
          ),
        ),
      FadeTransition(
        opacity: ReverseAnimation(_through),
        child: CustomPaint(painter: _PagePainter(this)),
      ),
    ],
  );
}

const _brown = Color(0xFF54453A), _cream = Color(0xFFF5F1ED);

/// The brown page with the logo and the name, and the cut through it. The measures are the
/// ones of web/film.js and its styles in web/index.html, in units: the shorter side of the
/// page is 860 of them, and the logo and the name are placed from its middle.
class _PagePainter extends CustomPainter {
  _PagePainter(this.page) : super(repaint: Listenable.merge([page._name, page._cut, page._breath]));
  final _PhoneStartState page;

  static const _inOut = Cubic(0.83, 0, 0.17, 1), _out = Cubic(0.22, 1, 0.36, 1), _apart = Cubic(0.78, 0, 0.14, 1);
  static const _slant = 24 * math.pi / 180;

  /// The part of something that starts [after] and [takes] so long, in milliseconds.
  static double _part(double now, double after, double takes) => ((now - after) / takes).clamp(0, 1);

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero), cut = page._cut.value * 952;
    canvas.clipRect(Offset.zero & size);
    if (cut == 0) {
      canvas
        ..drawColor(_brown, BlendMode.srcOver)
        ..translate(middle.dx, middle.dy);
      return _paintLogo(canvas, size);
    }

    final away = size.longestSide * 1.13 * _apart.transform(_part(cut, 162, 790));
    final slash = middle.dy * math.tan(_slant);
    for (final side in const [-1, 1]) {
      // The left one goes a hair over the slash, so there's no gap before they part.
      final edge = side < 0 ? 0.0 : size.width, hair = side < 0 ? 1 : 0;
      canvas
        ..save()
        ..translate(side * away, 0)
        ..clipPath(
          Path()..addPolygon([
            Offset(edge, 0),
            Offset(middle.dx + slash + hair, 0),
            Offset(middle.dx - slash + hair, size.height),
            Offset(edge, size.height),
          ], true),
        )
        ..drawColor(_brown, BlendMode.srcOver)
        ..translate(middle.dx, middle.dy);
      _paintLogo(canvas, size);
      canvas.restore();
    }

    final knife = _part(cut, 15, 405);
    if (knife == 0 || knife == 1) return;
    final falls = const Cubic(0.7, 0, 0.3, 1).transform(_part(knife, 0, 0.55)), fades = _part(knife, 0.55, 0.45);
    final long = size.longestSide * 3;
    canvas
      ..translate(middle.dx, middle.dy)
      ..rotate(_slant)
      ..drawRect(
        Rect.fromCenter(center: Offset(0, long * (falls - 1)), width: 4 + 8 * fades, height: long),
        Paint()..color = _cream.withValues(alpha: 1 - fades),
      );
  }

  void _paintLogo(Canvas canvas, Size size) {
    final u = size.shortestSide / 860, ink = Paint()..color = _cream;
    final now = page._name.value * _PhoneStartState._nameTakes;
    final aside = _inOut.transform(_part(now, 0, 420));

    // The name comes out from under an edge as slanted as the logo, which moves along.
    final edge = (1 - aside) * (page._logo * 0.06 + 224 * u);
    canvas
      ..save()
      ..clipPath(
        Path()..addPolygon([
          Offset(edge - 179.5 * u, -100 * u),
          Offset(size.width, -100 * u),
          Offset(size.width, 100 * u),
          Offset(edge - 268.5 * u, 100 * u),
        ], true),
      );
    for (final (i, letter) in nameLetters.indexed) {
      final out = _out.transform(_part(now, 130 - i * 15, 520 - i * 8));
      canvas
        ..save()
        ..translate((-150.5 - 520 * (1 - out)) * u, 46 * u)
        ..scale(1.3411 * u)
        ..drawPath(letter, ink)
        ..restore();
    }
    canvas.restore();

    final wide = ui.lerpDouble(page._logo, 150 * u, aside)!;
    final breath = const Cubic(0.4, 0, 0.4, 1).transform(page._breath.value) * wide;
    for (final (half, way) in [(MarkPainter.left, -1), (MarkPainter.right, 1)]) {
      canvas
        ..save()
        ..translate(-233 * u * aside + way * breath * 0.0142, way * breath * 0.0063)
        ..scale(wide / 24)
        ..translate(-12, -12)
        ..drawPath(half, ink)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PagePainter old) => true;
}

/// A little grain over the film, so its soft light never breaks up into steps.
class _GrainPainter extends CustomPainter {
  const _GrainPainter(this.tile, this.dots);
  final ui.Image tile;

  /// Pixels per unit of length here.
  final double dots;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ImageShader(
        tile,
        TileMode.repeated,
        TileMode.repeated,
        Matrix4.diagonal3Values(1 / dots, 1 / dots, 1).storage,
      ),
  );

  @override
  bool shouldRepaint(_GrainPainter old) => old.tile != tile || old.dots != dots;
}

Future<ui.Image> _makeGrain() {
  const side = 160, strength = 11;
  final random = math.Random(1), dots = Uint8List(side * side * 4);
  for (var i = 0; i < dots.length; i += 4) {
    dots
      ..fillRange(i, i + 3, random.nextInt(strength + 1))
      ..[i + 3] = strength;
  }
  final made = Completer<ui.Image>();
  ui.decodeImageFromPixels(dots, side, side, ui.PixelFormat.rgba8888, made.complete);
  return made.future;
}
