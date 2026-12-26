/// The opening of the website's Home. One clock runs all of it, so it can be
/// skipped at any moment, and everything on the page is simply where it belongs
/// once the clock has run out. No other page moves like this.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The story in its own milliseconds, which run a little faster than real ones.
/// It starts when the page in front of it is cut open, and is complete at the end.
///
/// Nothing in it waits for something else to be over: while the page is being cut open the
/// seat comes together, and whoever sits on it is on the way by then.
const openingStart = -60.0, openingLength = 3900.0;
const openingTakes = Duration(milliseconds: 3418);

/// Hands the clock down the page. Where there is none, the opening counts as over.
class Opening extends InheritedWidget {
  const Opening({super.key, required this.clock, this.lands = const {}, this.again, required super.child});

  /// Milliseconds into the story.
  final ValueListenable<double> clock;

  /// When each friend sets foot on the seat, by their key. Their row arrives then.
  final Map<String, double> lands;

  /// Plays it once more, where that makes sense.
  final VoidCallback? again;

  static const _over = AlwaysStoppedAnimation(openingLength);

  static ValueListenable<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Opening>()?.clock ?? _over;

  static Map<String, double> landsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Opening>()?.lands ?? const {};

  static VoidCallback? againOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Opening>()?.again;

  @override
  bool updateShouldNotify(Opening old) => clock != old.clock || again != old.again || !mapEquals(lands, old.lands);
}

/// Settles like something on a spring: [stiff] is how fast, [swing] how much it
/// overshoots on the way.
class Spring extends Curve {
  const Spring(this.stiff, this.swing);
  final double stiff, swing;

  static const pop = Spring(8, 13);
  static const soft = Spring(7.5, 7);

  @override
  double transformInternal(double t) =>
      1 - math.exp(-stiff * t) * (math.cos(swing * t) + stiff / swing * math.sin(swing * t) * 0.6);
}

/// Gravity.
const fall = Cubic(0.5, 0, 0.85, 0.35);
const outQuint = Cubic(0.16, 1, 0.3, 1);

/// How something is held at one moment: moved, turned, stretched, see-through.
@immutable
class Pose {
  const Pose({this.x = 0, this.y = 0, this.turn = 0, this.sx = 1, this.sy = 1, this.fade = 1});

  /// The same size both ways.
  const Pose.scaled(double s, {this.x = 0, this.y = 0, this.turn = 0, this.fade = 1}) : sx = s, sy = s;

  static const still = Pose();

  final double x, y, turn, sx, sy, fade;

  static Pose lerp(Pose a, Pose b, double t) {
    double mix(double p, double q) => p + (q - p) * t;
    return Pose(
      x: mix(a.x, b.x),
      y: mix(a.y, b.y),
      turn: mix(a.turn, b.turn),
      sx: mix(a.sx, b.sx),
      sy: mix(a.sy, b.sy),
      fade: mix(a.fade, b.fade).clamp(0, 1),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Pose &&
      other.x == x &&
      other.y == y &&
      other.turn == turn &&
      other.sx == sx &&
      other.sy == sy &&
      other.fade == fade;

  @override
  int get hashCode => Object.hash(x, y, turn, sx, sy, fade);

  Matrix4 matrix(double unit) => Matrix4.translationValues(x * unit, y * unit, 0)
    ..rotateZ(turn * math.pi / 180)
    // Nothing is ever exactly flat, or it couldn't be drawn.
    ..scaleByDouble(sx.abs() < 0.001 ? 0.001 : sx, sy.abs() < 0.001 ? 0.001 : sy, 1, 1);
}

/// A pose for every moment of the story.
typedef Moves = Pose Function(double t);

double span(double t, double at, double ms, [Curve curve = Curves.linear]) =>
    curve.transform(((t - at) / ms).clamp(0.0, 1.0));

/// Comes from [from] to where it belongs. [fadeIn] makes it appear quickly at the
/// start, whatever the rest of it does.
Moves arrive(Pose from, {required double at, double ms = 600, Curve curve = outQuint, double fadeIn = 0}) => (t) {
  final p = Pose.lerp(from, Pose.still, span(t, at, ms, curve));
  if (fadeIn == 0) return p;
  return Pose(x: p.x, y: p.y, turn: p.turn, sx: p.sx, sy: p.sy, fade: span(t, at, fadeIn));
};

/// Goes from one pose to the next. Each leaves with its own easing.
Moves through(double at, double ms, List<(double at, Pose pose, Curve ease)> keys) => (t) {
  final u = ((t - at) / ms).clamp(0.0, 1.0);
  for (var i = keys.length - 2; i >= 0; i--) {
    final (from, a, ease) = keys[i];
    if (u >= from) {
      final (to, b, _) = keys[i + 1];
      return Pose.lerp(a, b, ease.transform(((u - from) / (to - from)).clamp(0.0, 1.0)));
    }
  }
  return keys.first.$2;
};

/// Moves [child] by the clock.
class Enter extends SingleChildRenderObjectWidget {
  const Enter(this.moves, {super.key, required Widget super.child, this.origin = Alignment.center, this.unit = 1});
  final Moves moves;
  final Alignment origin;

  /// How far 1 is, for moves given in the thing's own size.
  final double unit;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderEnter(Opening.of(context), moves, origin, unit);

  @override
  void updateRenderObject(BuildContext context, covariant RenderEnter renderObject) =>
      renderObject.follow(Opening.of(context), moves, origin, unit);
}

/// Holds something in its pose of the moment. While that changes, only a layer
/// moves: nothing is built, laid out or drawn again. What isn't moving yet, or any
/// more, costs nothing at all.
class RenderEnter extends RenderProxyBox {
  RenderEnter(this._clock, this._moves, this._origin, this._unit) : _pose = _moves(_clock.value);
  ValueListenable<double> _clock;
  Moves _moves;
  Alignment _origin;
  double _unit;
  Pose _pose;
  final _fade = LayerHandle<OpacityLayer>(), _room = LayerHandle<ClipRectLayer>();

  bool get _held => child != null && _pose != Pose.still;
  int get _alpha => (_pose.fade.clamp(0, 1) * 255).round();

  Matrix4 get _matrix {
    final o = _origin.alongSize(size);
    return Matrix4.translationValues(o.dx, o.dy, 0)
      ..multiply(_pose.matrix(_unit))
      ..translateByDouble(-o.dx, -o.dy, 0, 1);
  }

  void follow(ValueListenable<double> clock, Moves moves, Alignment origin, double unit) {
    if (clock != _clock) {
      if (attached) {
        _clock.removeListener(_tick);
        clock.addListener(_tick);
      }
      _clock = clock;
    }
    _moves = moves;
    if (origin != _origin || unit != _unit) {
      _origin = origin;
      _unit = unit;
      if (_held) markNeedsPaint();
    }
    _tick();
  }

  void _tick() {
    final next = _moves(_clock.value);
    if (next == _pose) return;
    final held = _held, alpha = _alpha;
    _pose = next;
    if (held != _held) {
      markNeedsCompositingBitsUpdate();
      markNeedsPaint();
      markNeedsSemanticsUpdate();
    } else if ((alpha > 0, alpha < 255) != (_alpha > 0, _alpha < 255)) {
      markNeedsPaint();
    } else {
      if (alpha != _alpha) _fade.layer?.alpha = _alpha;
      markNeedsCompositedLayerUpdate();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _clock.addListener(_tick);
    _tick();
  }

  @override
  void detach() {
    _clock.removeListener(_tick);
    super.detach();
  }

  @override
  void dispose() {
    _fade.layer = null;
    _room.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => _held;

  @override
  bool get isRepaintBoundary => _held;

  @override
  OffsetLayer updateCompositedLayer({required covariant TransformLayer? oldLayer}) =>
      (oldLayer ?? TransformLayer())..transform = _matrix;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_held && _alpha == 0) return;
    if (!_held || _alpha == 255) {
      _fade.layer = null;
      _room.layer = null;
      return super.paint(context, offset);
    }
    // Fading takes a layer to itself. Without its own bit of room that would be as
    // large as the whole page, for each of the pieces.
    _room.layer = context.pushClipRect(
      true,
      offset,
      (Offset.zero & size).inflate(40),
      (context, offset) => _fade.layer = context.pushOpacity(offset, _alpha, super.paint, oldLayer: _fade.layer),
      oldLayer: _room.layer,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_held) transform.multiply(_matrix);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => _held
      ? result.addWithPaintTransform(
          transform: _matrix,
          position: position,
          hitTest: (result, position) => hitTestChildren(result, position: position),
        )
      : super.hitTest(result, position: position);
}

/// Uncovers [child] from one side. [covered] says how much of each side is still
/// hidden, from 0 to 1.
class Uncover extends StatelessWidget {
  const Uncover({super.key, required this.covered, required this.child, this.radius = 30});
  final EdgeInsets Function(double t) covered;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => AtTime<EdgeInsets>(
    pick: covered,
    builder: (_, e) => ClipRRect(
      clipper: _Covered(e, radius),
      clipBehavior: e == EdgeInsets.zero ? Clip.none : Clip.antiAlias,
      child: child,
    ),
  );
}

class _Covered extends CustomClipper<RRect> {
  const _Covered(this.e, this.radius);
  final EdgeInsets e;
  final double radius;

  @override
  RRect getClip(Size size) => RRect.fromLTRBR(
    size.width * e.left,
    size.height * e.top,
    math.max(size.width * e.left, size.width * (1 - e.right)),
    math.max(size.height * e.top, size.height * (1 - e.bottom)),
    Radius.circular(radius),
  );

  @override
  bool shouldReclip(_Covered old) => old.e != e || old.radius != radius;
}

/// Rebuilds only when what [pick] makes of the time changes. Goes by the page's
/// clock unless it's given one.
class AtTime<T> extends StatefulWidget {
  const AtTime({super.key, this.clock, required this.pick, required this.builder});
  final ValueListenable<double>? clock;
  final T Function(double t) pick;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<AtTime<T>> createState() => _AtTimeState<T>();
}

class _AtTimeState<T> extends State<AtTime<T>> {
  ValueListenable<double>? _clock;
  late T _now;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clock = widget.clock ?? Opening.of(context);
    if (clock == _clock) return;
    _clock?.removeListener(_tick);
    _clock = clock..addListener(_tick);
    _now = widget.pick(clock.value);
  }

  void _tick() {
    final next = widget.pick(_clock!.value);
    if (next != _now) setState(() => _now = next);
  }

  @override
  void didUpdateWidget(AtTime<T> old) {
    super.didUpdateWidget(old);
    _now = widget.pick(_clock!.value);
  }

  @override
  void dispose() {
    _clock?.removeListener(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

/// Words whose letters come up one after another. With [wheels], digits roll like
/// an old counter before they stop.
class RisingText extends StatelessWidget {
  const RisingText(this.text, {super.key, required this.style, required this.at, this.each = 34, this.wheels = false});
  final String text;
  final TextStyle style;
  final double at, each;
  final bool wheels;

  @override
  Widget build(BuildContext context) {
    final clock = Opening.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final real = DefaultTextStyle.of(context).style.merge(style);
    return Semantics(
      label: text,
      child: ExcludeSemantics(child: _RisingLetters(text, real, scaler, clock, at, each, wheels)),
    );
  }
}

class _RisingLetters extends StatefulWidget {
  const _RisingLetters(this.text, this.style, this.scaler, this.clock, this.at, this.each, this.wheels);
  final String text;
  final TextStyle style;
  final TextScaler scaler;
  final ValueListenable<double> clock;
  final double at, each;
  final bool wheels;

  @override
  State<_RisingLetters> createState() => _RisingLettersState();
}

class _RisingLettersState extends State<_RisingLetters> {
  final _letters = <String, TextPainter>{};
  TextPainter? _all;

  TextPainter _paint(String s) => TextPainter(
    text: TextSpan(text: s, style: widget.style),
    textScaler: widget.scaler,
    textDirection: TextDirection.ltr,
  )..layout();

  void _forget() {
    for (final p in [..._letters.values, ?_all]) {
      p.dispose();
    }
    _letters.clear();
    _all = null;
  }

  @override
  void didUpdateWidget(_RisingLetters old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.style != widget.style || old.scaler != widget.scaler) _forget();
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = _all ??= _paint(widget.text);
    return CustomPaint(size: all.size, painter: _LetterPainter(this, widget.clock));
  }
}

class _LetterPainter extends CustomPainter {
  _LetterPainter(this.s, this.clock) : super(repaint: clock);
  final _RisingLettersState s;
  final ValueListenable<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final w = s.widget;
    final t = clock.value;
    var wheel = 0;
    for (var i = 0; i < w.text.length; i++) {
      final ch = w.text[i];
      final digit = w.wheels ? int.tryParse(ch) : null;
      final nth = digit == null ? 0 : wheel++;
      final at = w.at + i * (w.wheels ? 26 : w.each);
      final v = span(t, at, w.wheels ? 520 : 620, w.wheels ? outQuint : Spring.pop);
      final shown = span(t, at, 260);
      if (shown == 0 || ch == ' ') continue;
      final glyph = s._letters[ch] ??= s._paint(ch);
      final x = s._all!.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dx;
      final box = Offset(x, 0) & glyph.size;
      canvas
        ..save()
        ..translate(box.center.dx, box.bottom - box.height * 0.2 + (w.wheels ? 30 : 46) * (1 - v))
        ..rotate(w.wheels ? 0 : 16 * (1 - v) * math.pi / 180)
        ..translate(-box.center.dx, -(box.bottom - box.height * 0.2));
      if (shown < 1) canvas.saveLayer(box.inflate(8), Paint()..color = Color.fromRGBO(0, 0, 0, shown));
      if (digit == null) {
        glyph.paint(canvas, box.topLeft);
      } else {
        // Once round, then on to its own number. The last ones take longest.
        final turned = (10 + digit) * span(t, w.at + nth * 40, 1150 + nth * 190, const Cubic(0.2, 0.7, 0.1, 1));
        canvas
          ..save()
          ..clipRect(Rect.fromLTRB(box.left - 30, box.top, box.right + 30, box.bottom));
        for (final k in [turned.floor(), turned.floor() + 1]) {
          final g = s._letters['${k % 10}'] ??= s._paint('${k % 10}');
          g.paint(canvas, Offset(box.center.dx - g.width / 2, (k - turned) * box.height));
        }
        canvas.restore();
      }
      if (shown < 1) canvas.restore();
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LetterPainter old) => true;
}

/// The logo's slash again, for the moment your slice is cut out.
class Slash extends StatelessWidget {
  const Slash({super.key, required this.at, required this.middle});
  final double at;

  /// Where it goes through, as a share of the picture.
  final Offset middle;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AtTime<bool>(
      pick: (t) => t > at && t < at + 420,
      builder: (context, on) => on
          ? CustomPaint(size: Size.infinite, painter: _SlashPainter(Opening.of(context), at, middle))
          : const SizedBox.shrink(),
    ),
  );
}

class _SlashPainter extends CustomPainter {
  _SlashPainter(this.clock, this.at, this.middle) : super(repaint: clock);
  final ValueListenable<double> clock;
  final double at;
  final Offset middle;

  /// The slash's direction, 24 degrees off straight down.
  static const _along = Offset(-0.407, 0.9135);

  @override
  void paint(Canvas canvas, Size size) {
    final v = span(clock.value, at, 420, const Cubic(0.7, 0, 0.2, 1));
    final from = Offset(size.width * middle.dx, size.height * middle.dy) - _along * size.height * 0.75;
    final away = ((v - 0.5) / 0.5).clamp(0.0, 1.0);
    canvas.drawLine(
      from,
      from + _along * size.height * 1.5 * math.min(1, v / 0.5).toDouble(),
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, 0.95 * (1 - away))
        ..strokeWidth = 5 + 15 * away,
    );
  }

  @override
  bool shouldRepaint(_SlashPainter old) => old.clock != clock || old.at != at || old.middle != middle;
}

/// Darkens what's under it, for a lamp that isn't fully on yet.
class Lamp extends StatelessWidget {
  const Lamp({super.key});

  /// Off, a flicker, then on.
  static double light(double t) {
    final u = ((t - 260) / 900).clamp(0.0, 1.0);
    double leg(double from, double to, double a, double b) => ui.lerpDouble(a, b, (u - from) / (to - from))!;
    if (u < 0.3) return 0.2;
    if (u < 0.36) return leg(0.3, 0.36, 0.2, 0.85);
    if (u < 0.43) return leg(0.36, 0.43, 0.85, 0.4);
    if (u < 0.5) return 0.4;
    return leg(0.5, 1, 0.4, 1);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AtTime<double>(
      pick: (t) => 1 - light(t),
      builder: (_, dark) => dark <= 0
          ? const SizedBox.shrink()
          : ColoredBox(color: Color.fromRGBO(12, 9, 7, dark), child: const SizedBox.expand()),
    ),
  );
}
