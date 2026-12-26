/// What answers the mouse and the finger. Nothing gets a shape it didn't have before:
/// tiles, rows and pills light up inside their own, words get a line under them, and
/// signs make a small move that says what they do.
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'motion.dart';
import 'theme.dart';

bool _near(Set<WidgetState> on) =>
    !on.contains(WidgetState.disabled) && (on.contains(WidgetState.hovered) || on.contains(WidgetState.pressed));

/// For buttons that are only words. The theme uses it for all of them.
Widget lineUnder(BuildContext context, Set<WidgetState> on, Widget? child) =>
    Lined(near: _near(on), down: on.contains(WidgetState.pressed), child: child!);

/// The same for words that nobody would press without a line: `Copy`, `Add UPI ID`.
Widget alwaysLined(BuildContext context, Set<WidgetState> on, Widget? child) =>
    Lined(near: _near(on), down: on.contains(WidgetState.pressed), always: true, child: child!);

/// Leaves it to what's inside.
Widget noLine(BuildContext context, Set<WidgetState> on, Widget? child) => child!;

/// For buttons that are only a sign. The theme uses it for all of them.
Widget signMoves(BuildContext context, Set<WidgetState> on, Widget? child) =>
    _Moving(near: _near(on), down: on.contains(WidgetState.pressed), child: child!);

/// Words with a line that runs out from where they begin while [near], and goes on to
/// their end when it leaves.
class Lined extends StatefulWidget {
  const Lined({super.key, required this.near, required this.child, this.down = false, this.always = false});
  final bool near, down;

  /// A fainter line that's there all the time.
  final bool always;
  final Widget child;

  @override
  State<Lined> createState() => _LinedState();
}

class _LinedState extends State<Lined> with SingleTickerProviderStateMixin {
  // From 0 to 1 the line comes, from 1 to 2 it goes.
  late final _line = AnimationController(vsync: this, upperBound: 2, value: widget.near ? 1 : 0);

  @override
  void didUpdateWidget(Lined old) {
    super.didUpdateWidget(old);
    if (old.near == widget.near) return;
    final time = Motion.of(context, leaving: !widget.near);
    if (widget.near) {
      _line.value = 0;
      _line.animateTo(1, duration: time, curve: Motion.curve);
    } else {
      _line.animateTo(2, duration: time, curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: widget.down ? 0.55 : 1,
    duration: Motion.of(context, leaving: true),
    child: _Line(line: _line, always: widget.always, child: widget.child),
  );
}

class _Line extends SingleChildRenderObjectWidget {
  const _Line({required this.line, required this.always, super.child});
  final Animation<double> line;
  final bool always;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLine(line, always);

  @override
  void updateRenderObject(BuildContext context, _RenderLine box) => box
    ..line = line
    ..always = always;
}

/// Draws the line under every piece of text inside, a little below the letters that hang
/// down, in the colour the words have.
class _RenderLine extends RenderProxyBox {
  _RenderLine(this._line, this._always);

  Animation<double> _line;
  set line(Animation<double> v) {
    if (v == _line) return;
    if (attached) {
      _line.removeListener(markNeedsPaint);
      v.addListener(markNeedsPaint);
    }
    _line = v;
    markNeedsPaint();
  }

  bool _always;
  set always(bool v) {
    if (v == _always) return;
    _always = v;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _line.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _line.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final v = _line.value, from = math.max(0.0, v - 1), to = math.min(1.0, v);
    if (!_always && (to <= from)) return;
    _words(child!, (box, style) {
      final y = box.bottom + (Type.wide ? 1.2 : 0.4);
      void draw(double a, double b, double alpha) {
        if (b - a < 0.5) return;
        context.canvas.drawLine(
          offset + Offset(a, y),
          offset + Offset(b, y),
          Paint()
            ..color = (style?.color ?? const Color(0xFF141213)).withValues(alpha: (style?.color?.a ?? 1) * alpha)
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round,
        );
      }

      // Its ends are round, and nothing may stick out of the button.
      final start = box.left + 0.8, width = box.width - 1.6;
      if (_always) draw(start, start + width, 0.32);
      if (to > from) draw(start + width * from, start + width * to, 1);
    });
  }

  /// Every line of words in [box], measured from here. Signs are letters too, but not of
  /// any alphabet.
  void _words(RenderObject box, void Function(Rect line, TextStyle? style) found) {
    // Words that are on their way out or in, see [Swap].
    if (box is RenderOpacity && box.opacity < 0.5) return;
    if (box is! RenderParagraph) return box.visitChildren((b) => _words(b, found));
    final text = box.text.toPlainText(includeSemanticsLabels: false);
    if (text.trim().isEmpty || text.runes.first >= 0xE000) return;
    final here = box.getTransformTo(this);
    final lines = <Rect>[];
    for (final b in box.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length))) {
      final r = b.toRect();
      if (lines.isNotEmpty && (lines.last.bottom - r.bottom).abs() < 2) {
        lines.last = lines.last.expandToInclude(r);
      } else {
        lines.add(r);
      }
    }
    for (final l in lines) {
      found(MatrixUtils.transformRect(here, l), box.text.style);
    }
  }
}

/// How far the highlight of a row goes beyond the row itself. That way it fills the tile
/// or the sheet from edge to edge and has its corners, instead of being a box in a box.
class RowReach extends InheritedWidget {
  const RowReach(this.by, {super.key, required super.child});
  final EdgeInsets by;

  static EdgeInsets of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RowReach>()?.by ?? EdgeInsets.zero;

  @override
  bool updateShouldNotify(RowReach old) => old.by != by;
}

/// What a row that can be pressed is wrapped in. Its [reach] comes from the tile around it
/// if it isn't given.
class RowInk extends StatelessWidget {
  const RowInk({super.key, required this.onTap, required this.child, this.onLongPress, this.onHover, this.reach});
  final VoidCallback? onTap, onLongPress;
  final ValueChanged<bool>? onHover;
  final EdgeInsets? reach;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _Reaching(reach ?? RowReach.of(context), onTap: onTap, onLongPress: onLongPress, onHover: onHover, child: child);
}

class _Reaching extends InkWell {
  const _Reaching(this.reach, {super.onTap, super.onLongPress, super.onHover, super.child});
  final EdgeInsets reach;

  @override
  RectCallback? getRectCallback(RenderBox referenceBox) =>
      reach == EdgeInsets.zero ? null : () => reach.inflateRect(Offset.zero & referenceBox.size);
}

/// A picture that can be pressed. It comes a little closer instead of getting a frame.
class PressPicture extends StatefulWidget {
  const PressPicture({super.key, required this.onTap, required this.child, this.grow = 1.07});
  final VoidCallback? onTap;
  final double grow;
  final Widget child;

  @override
  State<PressPicture> createState() => _PressPictureState();
}

class _PressPictureState extends State<PressPicture> {
  bool _near = false, _down = false;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: widget.onTap,
    onHover: (v) => setState(() => _near = v),
    onHighlightChanged: (v) => setState(() => _down = v),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashFactory: NoSplash.splashFactory,
    child: AnimatedScale(
      scale: _down
          ? 0.94
          : _near
          ? widget.grow
          : 1,
      duration: Motion.of(context, leaving: !_near),
      curve: Motion.curve,
      child: widget.child,
    ),
  );
}

/// Bare words outside of a button that can be pressed, such as the ₹ in an amount.
class PressWords extends StatefulWidget {
  const PressWords({super.key, required this.onTap, required this.child, this.line = true, this.always = false});
  final VoidCallback? onTap;
  final Widget child;

  /// Whether there's a line at all, and whether it's always there.
  final bool line, always;

  @override
  State<PressWords> createState() => _PressWordsState();
}

class _PressWordsState extends State<PressWords> {
  bool _near = false, _down = false;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: widget.onTap,
    onHover: (v) => setState(() => _near = v),
    onHighlightChanged: (v) => setState(() => _down = v),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashFactory: NoSplash.splashFactory,
    child: Lined(
      near: widget.line && widget.onTap != null && (_near || _down),
      down: _down,
      always: widget.always,
      child: widget.child,
    ),
  );
}

/// Something that draws itself differently while the mouse is on it: [builder] gets how much,
/// from 0 to 1.
class PressNear extends StatefulWidget {
  const PressNear({super.key, required this.onTap, required this.builder, this.excludeFromSemantics = false});
  final VoidCallback? onTap;
  final Widget Function(double near) builder;
  final bool excludeFromSemantics;

  @override
  State<PressNear> createState() => _PressNearState();
}

class _PressNearState extends State<PressNear> {
  bool _near = false;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: widget.onTap,
    onHover: (v) => setState(() => _near = v),
    excludeFromSemantics: widget.excludeFromSemantics,
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashFactory: NoSplash.splashFactory,
    child: TweenAnimationBuilder(
      tween: Tween<double>(end: _near ? 1 : 0),
      duration: Motion.of(context, leaving: !_near),
      builder: (_, near, _) => widget.builder(near),
    ),
  );
}

/// The sign that takes something chosen away again, inside of a chip. That comes with a
/// round highlight of its own, see [quietChip].
class TakeAway extends StatefulWidget {
  const TakeAway({super.key, this.color});
  final Color? color;

  @override
  State<TakeAway> createState() => _TakeAwayState();
}

class _TakeAwayState extends State<TakeAway> {
  bool _near = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _near = true),
    onExit: (_) => setState(() => _near = false),
    child: _Moving(
      near: _near,
      down: false,
      child: Icon(LucideIcons.x, size: 16, color: widget.color),
    ),
  );
}

/// A chip whose [TakeAway] has nothing round behind it.
Widget quietChip(BuildContext context, Widget chip) => Theme(
  data: Theme.of(
    context,
  ).copyWith(hoverColor: Colors.transparent, highlightColor: Colors.transparent, splashFactory: NoSplash.splashFactory),
  child: chip,
);

/// A sign that moves the way it means: back goes back, close turns away, the paper plane
/// takes off. Anything else comes a little closer.
class _Moving extends StatelessWidget {
  const _Moving({required this.near, required this.down, required this.child});
  final bool near, down;
  final Widget child;

  /// Where it goes, how far it turns, and how much it grows.
  static (Offset, double, double) _way(Widget child) => switch (child) {
    Icon(icon: LucideIcons.arrowLeft) => (const Offset(-3.5, 0), 0, 1),
    Icon(icon: LucideIcons.arrowRight || LucideIcons.chevronRight) => (const Offset(3.5, 0), 0, 1),
    Icon(icon: LucideIcons.x || LucideIcons.plus) => (Offset.zero, 0.25, 1.14),
    Icon(icon: LucideIcons.sendHorizontal) => (const Offset(3, 0), 0, 1.06),
    Icon(icon: LucideIcons.pencil) => (const Offset(0, -1), -0.035, 1.1),
    Icon(icon: LucideIcons.bell || LucideIcons.bellRing) => (Offset.zero, 0.04, 1.1),
    Icon() => (Offset.zero, 0, 1.16),
    // A picture is larger already.
    _ => (Offset.zero, 0, 1.06),
  };

  @override
  Widget build(BuildContext context) {
    final (go, turn, size) = _way(child);
    return AnimatedScale(
      scale: down ? 0.88 : 1,
      duration: Motion.of(context, leaving: true),
      curve: Motion.curve,
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: near ? 1 : 0),
        duration: Motion.of(context, leaving: !near),
        curve: Motion.curve,
        builder: (_, t, child) => Transform.translate(
          offset: go * t,
          child: Transform.rotate(
            angle: turn * 2 * math.pi * t,
            child: Transform.scale(scale: 1 + (size - 1) * t, child: child),
          ),
        ),
        child: child,
      ),
    );
  }
}
