/// Small touches: how amounts, words, icons and messages change where they are.
/// People who asked for less movement get the result without the show.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// One thing to press, as a screen reader says it, instead of the words that are in it.
/// Like [Semantics] without what's inside, but it still knows when the keyboard is on it.
/// Browsers would stay silent there otherwise.
class Said extends StatefulWidget {
  const Said({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.button = true,
    this.selected,
    this.inMutuallyExclusiveGroup,
    this.expanded,
    this.hint,
  });

  /// Null for the words in [child].
  final String? label;
  final String? hint;
  final VoidCallback? onTap;
  final bool button;
  final bool? selected, inMutuallyExclusiveGroup, expanded;
  final Widget child;

  @override
  State<Said> createState() => _SaidState();
}

class _SaidState extends State<Said> {
  final _around = FocusNode(canRequestFocus: false, skipTraversal: true);
  bool _on = false;

  @override
  void dispose() {
    _around.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Said(:label, :onTap) = widget;
    // The words inside bring everything else along.
    if (label == null) {
      return MergeSemantics(
        child: Semantics(
          button: widget.button,
          selected: widget.selected,
          inMutuallyExclusiveGroup: widget.inMutuallyExclusiveGroup,
          expanded: widget.expanded,
          onTap: onTap,
          child: widget.child,
        ),
      );
    }
    return Focus(
      focusNode: _around,
      includeSemantics: false,
      onFocusChange: (on) => setState(() => _on = on),
      child: Semantics(
        label: label,
        hint: widget.hint,
        button: widget.button,
        selected: widget.selected,
        inMutuallyExclusiveGroup: widget.inMutuallyExclusiveGroup,
        expanded: widget.expanded,
        excludeSemantics: true,
        onTap: onTap,
        focusable: onTap == null ? null : true,
        focused: onTap == null ? null : _on,
        onFocus: onTap == null ? null : () => _around.traversalDescendants.firstOrNull?.requestFocus(),
        child: widget.child,
      ),
    );
  }
}

/// Something to press that looks like something else, such as a picture: for fingers, the
/// mouse and the keys.
class Press extends StatelessWidget {
  const Press({super.key, required this.onTap, required this.child, this.onHover});
  final VoidCallback? onTap;
  final ValueChanged<bool>? onHover;
  final Widget child;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    onHover: onHover,
    excludeFromSemantics: true,
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashFactory: NoSplash.splashFactory,
    child: child,
  );
}

/// Comes into focus as [animation] goes from 0 to 1.
class IntoFocus extends StatelessWidget {
  const IntoFocus(this.animation, {super.key, required this.child, this.from = 1, this.rise = 0, this.blur = 5});
  final Animation<double> animation;
  final Widget child;

  /// How large it starts, how far it comes up and how blurred it is at first.
  final double from, rise, blur;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (_, child) {
      final v = animation.value.clamp(0.0, 1.0), left = 1 - v;
      return Opacity(
        opacity: v,
        child: ImageFiltered(
          enabled: left * blur > 0.05,
          imageFilter: ui.ImageFilter.blur(sigmaX: left * blur, sigmaY: left * blur, tileMode: TileMode.decal),
          child: Transform.translate(
            offset: Offset(0, rise * left),
            child: Transform.scale(scale: from + (1 - from) * v, child: child),
          ),
        ),
      );
    },
  );
}

/// One thing turns into another in the same place, like a label once it's done.
/// Give [child] a key that changes with what it shows.
class Swap extends StatelessWidget {
  const Swap({super.key, required this.child, this.icon = false, this.align = Alignment.center});
  final Widget child;

  /// Icons grow into place, words come up a little.
  final bool icon;
  final Alignment align;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context),
    reverseDuration: Motion.of(context, leaving: true),
    switchInCurve: Motion.curve,
    switchOutCurve: Motion.back,
    layoutBuilder: (now, before) => Stack(alignment: align, clipBehavior: Clip.none, children: [...before, ?now]),
    transitionBuilder: (child, a) => IntoFocus(a, from: icon ? 0.5 : 1, rise: icon ? 0 : 6, blur: 4, child: child),
    child: child,
  );
}

/// What was loading takes the place of its grey stand-ins.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.loading, required this.child, this.rows = 4});
  final bool loading;
  final Widget child;
  final int rows;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context),
    reverseDuration: Motion.of(context, leaving: true),
    switchInCurve: Motion.curve,
    switchOutCurve: Motion.back,
    layoutBuilder: (now, before) =>
        Stack(alignment: Alignment.topCenter, clipBehavior: Clip.none, children: [...before, ?now]),
    transitionBuilder: (child, a) => IntoFocus(a, blur: 7, child: child),
    child: loading ? Loading(key: const ValueKey('loading'), rows: rows) : child,
  );
}

// ---- text that changes in place ----------------------------------------------

/// A line whose letters and digits change one after the other. Those that stay
/// the same slide to their new place.
class ChangingText extends StatefulWidget {
  const ChangingText(this.text, {super.key, this.style, this.end = false});
  final String text;
  final TextStyle? style;

  /// Lined up on the right, like amounts in a column.
  final bool end;

  @override
  State<ChangingText> createState() => _ChangingTextState();
}

class _ChangingTextState extends State<ChangingText> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this)..addStatusListener((_) => setState(() {}));
  String _before = '';

  @override
  void didUpdateWidget(ChangingText old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    if (MediaQuery.disableAnimationsOf(context)) return _clock.reset();
    _before = old.text;
    _clock.duration = Duration(milliseconds: _TurnPainter.length(_before, widget.text).round());
    unawaited(_clock.forward(from: 0));
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final real = Text(widget.text, style: widget.style, maxLines: 1, softWrap: false);
    if (!_clock.isAnimating) return real;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Opacity(opacity: 0, alwaysIncludeSemantics: true, child: real),
        Positioned.fill(
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: _TurnPainter(
                _clock,
                _before,
                widget.text,
                DefaultTextStyle.of(context).style.merge(widget.style),
                MediaQuery.textScalerOf(context),
                widget.end,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TurnPainter extends CustomPainter {
  _TurnPainter(this.clock, this.before, this.after, this.style, this.scaler, this.end) : super(repaint: clock);
  final Animation<double> clock;
  final String before, after;
  final TextStyle style;
  final TextScaler scaler;
  final bool end;

  static const _in = 270.0, _out = 150.0;

  /// Letters both have at the start and at the end.
  static (int, int) _same(String a, String b) {
    final short = math.min(a.length, b.length);
    var start = 0;
    while (start < short && a[start] == b[start]) {
      start++;
    }
    var tail = 0;
    while (tail < short - start && a[a.length - 1 - tail] == b[b.length - 1 - tail]) {
      tail++;
    }
    return (start, tail);
  }

  /// The wait between one letter and the next. Long lines don't take longer.
  static double _step(int letters) => letters < 2 ? 0 : math.min(26, 150 / letters);

  static double length(String a, String b) {
    final (start, tail) = _same(a, b);
    final n = math.max(a.length, b.length) - start - tail;
    return _in + 40 + _step(n) * n;
  }

  TextPainter _text(String s) => TextPainter(
    text: TextSpan(text: s, style: style),
    textScaler: scaler,
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final a = _text(before), b = _text(after);
    final (start, tail) = _same(before, after);
    final t = clock.value * length(before, after);
    final step = _step(math.max(before.length, after.length) - start - tail);
    double x(TextPainter p, int i) =>
        p.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dx + (end ? size.width - p.width : 0);

    void letter(String ch, double left, double down, double shown) {
      if (shown <= 0 || ch == ' ') return;
      final glyph = _text(ch), box = Offset(left, down) & glyph.size;
      final blur = (1 - shown) * 3.5;
      if (shown < 1) {
        canvas.saveLayer(
          box.inflate(12),
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, shown)
            ..imageFilter = blur < 0.05
                ? null
                : ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal),
        );
      }
      glyph.paint(canvas, box.topLeft);
      if (shown < 1) canvas.restore();
      glyph.dispose();
    }

    final slide = Motion.curve.transform((t / (_in + 40)).clamp(0, 1));
    for (var i = 0; i < after.length; i++) {
      final fromEnd = after.length - i;
      if (i < start) {
        letter(after[i], ui.lerpDouble(x(a, i), x(b, i), slide)!, 0, 1);
      } else if (fromEnd <= tail) {
        letter(after[i], ui.lerpDouble(x(a, before.length - fromEnd), x(b, i), slide)!, 0, 1);
      } else {
        final v = Motion.curve.transform(((t - 40 - (i - start) * step) / _in).clamp(0, 1));
        letter(after[i], x(b, i), b.height * 0.42 * (1 - v), v);
      }
    }
    for (var i = start; i < before.length - tail; i++) {
      final v = 1 - Curves.easeOut.transform(((t - (i - start) * step) / _out).clamp(0, 1));
      letter(before[i], x(a, i), -a.height * 0.38 * (1 - v), v);
    }
    a.dispose();
    b.dispose();
  }

  @override
  bool shouldRepaint(_TurnPainter old) => old.after != after || old.before != before || old.style != style;
}

// ---- right and wrong ----------------------------------------------------------

/// Shakes when [turn] goes up or [problem] shows up, less with every swing.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.child, this.turn = 0, this.problem});
  final Widget child;
  final int turn;
  final String? problem;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1);

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    final wrong = widget.problem != null && widget.problem != old.problem;
    if ((wrong || widget.turn > old.turn) && !MediaQuery.disableAnimationsOf(context)) {
      unawaited(_clock.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    child: widget.child,
    builder: (_, child) {
      final t = _clock.value;
      return Transform.translate(
        offset: Offset(t == 1 ? 0 : math.sin(t * math.pi * 5) * 9 * math.pow(1 - t, 1.3), 0),
        child: child,
      );
    },
  );
}

/// A round tick that comes into focus and then draws itself.
class SuccessCheck extends StatefulWidget {
  const SuccessCheck({super.key, this.size = 24, required this.color, required this.tick});
  final double size;
  final Color color, tick;

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final _shown = CurvedAnimation(
    parent: _clock,
    curve: const Interval(0, 0.6, curve: Motion.curve),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
    } else if (_clock.isDismissed) {
      unawaited(_clock.forward());
    }
  }

  @override
  void dispose() {
    _shown.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IntoFocus(
    _shown,
    from: 1.6,
    blur: 8,
    child: CustomPaint(size: Size.square(widget.size), painter: _TickPainter(_clock, widget.color, widget.tick)),
  );
}

class _TickPainter extends CustomPainter {
  _TickPainter(this.clock, this.color, this.tick) : super(repaint: clock);
  final Animation<double> clock;
  final Color color, tick;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.drawCircle(size.center(Offset.zero), size.width / 2, Paint()..color = color);
    final path = Path()
      ..moveTo(7 * s, 12.4 * s)
      ..lineTo(10.6 * s, 16 * s)
      ..lineTo(17 * s, 8.8 * s);
    final whole = path.computeMetrics().single;
    final v = Motion.curve.transform(((clock.value - 0.35) / 0.65).clamp(0, 1));
    canvas.drawPath(
      whole.extractPath(0, whole.length * v),
      Paint()
        ..color = tick
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.color != color || old.tick != tick;
}

// ---- waiting --------------------------------------------------------------------

/// A soft light that passes over whatever is still being worked on.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child, required this.light, this.on = true});
  final Widget child;
  final Color light;
  final bool on;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  void _set() {
    final run = widget.on && !MediaQuery.disableAnimationsOf(context);
    if (run && !_clock.isAnimating) unawaited(_clock.repeat());
    if (!run) _clock.reset();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _set();
  }

  @override
  void didUpdateWidget(Shimmer old) {
    super.didUpdateWidget(old);
    _set();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    child: widget.child,
    builder: (_, child) {
      if (!_clock.isAnimating) return child!;
      final at = -0.6 + 2.2 * Curves.easeInOut.transform(_clock.value);
      final none = widget.light.withValues(alpha: 0);
      return ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment(at * 2 - 1.7, -0.3),
          end: Alignment(at * 2 - 0.3, 0.3),
          colors: [none, widget.light, none],
        ).createShader(r),
        child: child,
      );
    },
  );
}

/// Grey stand-ins for rows on their way. Holds back for a moment, so a quick load
/// doesn't flash them.
class Loading extends StatelessWidget {
  const Loading({super.key, this.rows = 4});
  final int rows;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = Color.lerp(c.sunken, c.ink, 0.06)!;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(height / 2)),
    );
    return Semantics(
      label: 'Loading',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 560),
        curve: const Interval(0.5, 1),
        builder: (_, shown, child) => Opacity(opacity: shown, child: child),
        child: Shimmer(
          light: Color.lerp(tone, c.surface, 0.75)!,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < rows; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
                          child: const SizedBox.square(dimension: 42),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              bar([118.0, 86.0, 104.0][i % 3], 13),
                              const SizedBox(height: 8),
                              bar([74.0, 122.0, 62.0][i % 3], 11),
                            ],
                          ),
                        ),
                        bar(58, 14),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---- the pointer ------------------------------------------------------------------

/// A chevron that opens up and moves on when its row is pointed at.
class OpeningArrow extends StatelessWidget {
  const OpeningArrow({super.key, required this.open, required this.color, this.size = 19, this.tail = false});
  final bool open;
  final Color color;
  final double size;

  /// An arrow with a line behind it, which gets longer.
  final bool tail;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: open ? 1 : 0),
    duration: Motion.of(context, leaving: !open),
    curve: Motion.curve,
    builder: (_, v, _) => CustomPaint(size: Size.square(size), painter: _ArrowPainter(v, color, tail)),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.v, this.color, this.tail);
  final double v;
  final Color color;
  final bool tail;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    // Its tip goes on by a few pixels while its arms fold out.
    final tip = Offset((tail ? 19 : 15) + 3.5 * v, 12) * s;
    final arm = (tail ? 7.0 : 6.0) * s, back = arm * (1 - 0.42 * v), up = arm * (1 + 0.14 * v);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx - back, tip.dy - up)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(tip.dx - back, tip.dy + up),
      paint,
    );
    if (tail) canvas.drawLine(Offset(5 * s, tip.dy), tip, paint);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.v != v || old.color != color;
}

/// Faces standing close together. The one you point at stands up, and its
/// neighbours rise with it.
class CloseFaces extends StatefulWidget {
  const CloseFaces({super.key, required this.faces, required this.names, this.size = 40, this.step = 27});
  final List<Widget> faces;
  final List<String> names;
  final double size, step;

  @override
  State<CloseFaces> createState() => _CloseFacesState();
}

class _CloseFacesState extends State<CloseFaces> {
  int? _on;

  @override
  Widget build(BuildContext context) {
    final n = widget.faces.length, still = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: widget.size + widget.step * (n - 1),
      height: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < n; i++)
            AnimatedPositioned(
              duration: still ? Duration.zero : const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              left: widget.step * i,
              top: switch (_on == null ? 9 : (_on! - i).abs()) {
                0 => -8,
                1 => -4,
                2 => -1,
                _ => 0,
              },
              child: Tooltip(
                message: widget.names[i],
                preferBelow: false,
                child: MouseRegion(
                  onEnter: (_) => setState(() => _on = i),
                  onExit: (_) => _on == i ? setState(() => _on = null) : null,
                  // Reaches down to where it stood, so it can't jump off the pointer.
                  child: Padding(padding: const EdgeInsets.only(bottom: 8), child: widget.faces[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---- once in a while ----------------------------------------------------------------

/// The words in a box drop out of it when it's cleared.
class DropOut extends StatefulWidget {
  const DropOut({super.key, required this.child});

  /// Has a text box somewhere in it.
  final Widget child;

  @override
  State<DropOut> createState() => DropOutState();
}

class DropOutState extends State<DropOut> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this)..addStatusListener((_) => setState(() {}));
  List<(String, Offset)> _words = const [];
  TextStyle _style = const TextStyle();

  /// Empties [text], and lets go of what was in it.
  void clear(TextEditingController text) {
    final was = text.text;
    text.clear();
    if (MediaQuery.disableAnimationsOf(context)) return;
    EditableTextState? box;
    void find(Element e) => e is StatefulElement && e.state is EditableTextState
        ? box = e.state as EditableTextState
        : e.visitChildren(find);
    context.visitChildElements(find);
    final shown = box;
    if (shown == null) return;
    _style = shown.widget.style;
    final line = TextPainter(
      text: TextSpan(text: was, style: _style),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
    )..layout();
    final start = (context.findRenderObject()! as RenderBox).globalToLocal(
      shown.renderEditable.localToGlobal(
        shown.renderEditable.getLocalRectForCaret(const TextPosition(offset: 0)).topLeft,
      ),
    );
    _words = [
      for (final m in RegExp(r'\S+').allMatches(was))
        (m[0]!, start + Offset(line.getOffsetForCaret(TextPosition(offset: m.start), Rect.zero).dx, 0)),
    ];
    line.dispose();
    _clock.duration = Duration(milliseconds: 340 + 35 * math.min(6, _words.length));
    unawaited(_clock.forward(from: 0));
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _clock.isAnimating
        ? _DropPainter(_clock, _words, _style, MediaQuery.textScalerOf(context), context.c.ink)
        : null,
    child: widget.child,
  );
}

class _DropPainter extends CustomPainter {
  _DropPainter(this.clock, this.words, this.style, this.scaler, this.ink) : super(repaint: clock);
  final AnimationController clock;
  final List<(String, Offset)> words;
  final TextStyle style;
  final TextScaler scaler;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * clock.duration!.inMilliseconds;
    for (final (i, (word, at)) in words.indexed) {
      final v = ((t - 35 * math.min(i, 6)) / 340).clamp(0.0, 1.0);
      final text = TextPainter(
        text: TextSpan(text: word, style: style),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
      )..layout();
      // The box is as far below the words as it is above them.
      final floor = math.min(size.height, at.dy * 2 + text.height);
      if (at.dx + text.width < size.width) {
        final down = Curves.easeIn.transform(v) * (floor - at.dy - text.height * 0.5);
        final box = at + Offset(0, down) & text.size;
        // Its shadow gathers on the bottom edge as it comes down.
        final near = math.sin(v * math.pi);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(box.center.dx, floor - 3), width: text.width * 0.8, height: 5),
          Paint()
            ..color = ink.withValues(alpha: 0.22 * near)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
        );
        final layer = Paint()..color = Color.fromRGBO(0, 0, 0, 1 - v);
        if (v > 0.02) {
          layer.imageFilter = ui.ImageFilter.blur(sigmaX: v * 3, sigmaY: v * 4, tileMode: TileMode.decal);
        }
        canvas
          ..save()
          ..clipRect(Rect.fromLTRB(0, 0, size.width, floor))
          ..saveLayer(box.inflate(14), layer);
        text.paint(canvas, box.topLeft);
        canvas
          ..restore()
          ..restore();
      }
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_DropPainter old) => true;
}

/// Paper rains over the page, and some of it comes to rest on what [landing]
/// finds, such as the message that says why. Only for when something is settled
/// for good, see `whatSettles`.
void celebrate(OverlayState page, {Rect? Function()? landing}) {
  if (!page.mounted || MediaQuery.disableAnimationsOf(page.context)) return;
  late final OverlayEntry rain;
  rain = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: PaperRain(landing: landing, onEnd: () => rain.remove()),
        ),
      ),
    ),
  );
  page.insert(rain);
}

class _Paper {
  _Paper(math.Random r, Size size)
    : x = size.width * (0.12 + 0.76 * r.nextDouble()),
      y = -20 - 260 * r.nextDouble(),
      fall = 190 + 230 * r.nextDouble(),
      sway = 14 + 26 * r.nextDouble(),
      pace = 2.4 + 2.6 * r.nextDouble(),
      phase = r.nextDouble() * 6.3,
      spin = (r.nextDouble() - 0.5) * 9,
      wide = 6 + 5 * r.nextDouble(),
      high = 9 + 6 * r.nextDouble(),
      color = _colors[r.nextInt(_colors.length)];

  /// The colours the little wooden friends wear.
  static const _colors = [
    Color(0xFFC2472C),
    Color(0xFFD9A441),
    Color(0xFF2F6F62),
    Color(0xFF3E5C8A),
    Color(0xFFD98F84),
    Color(0xFF7C8F4E),
  ];

  double x, y, turn = 0;
  final double fall, sway, pace, phase, spin, wide, high;
  final Color color;
  bool landed = false;
}

class PaperRain extends StatefulWidget {
  const PaperRain({super.key, this.landing, required this.onEnd});
  final Rect? Function()? landing;
  final VoidCallback onEnd;

  @override
  State<PaperRain> createState() => _PaperRainState();
}

class _PaperRainState extends State<PaperRain> with SingleTickerProviderStateMixin {
  static const _lasts = 3.4;
  final _frame = ValueNotifier(0.0);
  final _random = math.Random();
  List<_Paper> _papers = const [];
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    unawaited(_ticker.start());
  }

  void _tick(Duration now) {
    final size = MediaQuery.sizeOf(context);
    if (_papers.isEmpty) {
      _papers = [for (var i = 0; i < (size.width * 0.11).clamp(60, 130); i++) _Paper(_random, size)];
    }
    final t = now.inMicroseconds / 1e6, dt = math.min(0.04, (now - _last).inMicroseconds / 1e6);
    _last = now;
    final rest = widget.landing?.call();
    for (final p in _papers) {
      if (p.landed) continue;
      final from = p.y;
      p
        ..y += p.fall * (1 + t * 0.35) * dt
        ..x += math.cos(t * p.pace + p.phase) * p.sway * p.pace * dt
        ..turn += p.spin * dt;
      if (rest != null && from < rest.top && p.y >= rest.top && p.x > rest.left + 14 && p.x < rest.right - 14) {
        p
          ..landed = true
          ..y = rest.top - _random.nextDouble() * 3
          ..turn = (_random.nextDouble() - 0.5) * 0.7 + math.pi / 2;
      }
    }
    _frame.value = t;
    if (t >= _lasts) {
      _ticker.stop();
      widget.onEnd();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _RainPainter(this));
}

class _RainPainter extends CustomPainter {
  _RainPainter(this.s) : super(repaint: s._frame);
  final _PaperRainState s;

  @override
  void paint(Canvas canvas, Size size) {
    final t = s._frame.value;
    final gone = ((t - _PaperRainState._lasts + 0.5) / 0.5).clamp(0.0, 1.0);
    for (final p in s._papers) {
      if (p.y < -20 || p.y > size.height + 20) continue;
      canvas
        ..save()
        ..translate(p.x, p.y)
        ..rotate(p.turn);
      // It flips over as it falls, and lies flat once it's down.
      final flat = p.landed ? 0.42 : math.cos(t * p.pace * 1.7 + p.phase).abs() * 0.85 + 0.15;
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.wide * flat, height: p.high),
            const Radius.circular(1.5),
          ),
          Paint()..color = p.color.withValues(alpha: 1 - gone),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_RainPainter old) => false;
}
