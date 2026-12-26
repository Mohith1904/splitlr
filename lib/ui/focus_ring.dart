import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'kit.dart';

/// Draws a line around whatever the keyboard is on, everywhere in the app. The shade
/// that comes with a button is hard to see. It's only there for people who use the keys:
/// a mouse and a finger know where they are.
class FocusRing extends StatefulWidget {
  const FocusRing({super.key, required this.child});
  final Widget child;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  final _place = ValueNotifier<Rect?>(null);
  bool _keys = false, _following = false;
  FocusNode? _last;

  static final _moves = {
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
  };

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
    FocusManager.instance.addListener(_look);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    FocusManager.instance.removeListener(_look);
    _place.dispose();
    super.dispose();
  }

  bool _key(KeyEvent e) {
    if (e is KeyDownEvent && !_keys && _moves.contains(e.logicalKey)) {
      _keys = true;
      _look();
    }
    return false;
  }

  void _pointer() {
    _keys = false;
    _place.value = null;
  }

  void _look() {
    if (!_keys || _following) return;
    _following = true;
    WidgetsBinding.instance
      ..addPostFrameCallback(_follow)
      ..scheduleFrame();
  }

  /// Goes with it when the page scrolls or something moves. Only looks after frames that
  /// are drawn anyway.
  void _follow(Duration _) {
    if (!mounted || !_keys) {
      _following = false;
      return;
    }
    _place.value = _find();
    final node = FocusManager.instance.primaryFocus;
    if (node != _last) {
      _last = node;
      _bringOut(node?.context);
    }
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  /// Out from under the bars that float above a page.
  void _bringOut(BuildContext? around) {
    final at = _place.value, size = context.size;
    if (at == null || size == null || around == null || Scrollable.maybeOf(around) == null) return;
    if (at.top >= 76 && at.bottom <= size.height - 108) return;
    unawaited(Scrollable.ensureVisible(around, alignment: 0.5, duration: Motion.of(context), curve: Motion.curve));
  }

  static Rect? _find() {
    final node = FocusManager.instance.primaryFocus, context = node?.context;
    if (node == null || context == null || node is FocusScopeNode) return null;
    // Boxes to type in have a line of their own, or a cursor.
    if (context.findAncestorWidgetOfExactType<EditableText>() != null) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _pointer(),
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(child: CustomPaint(painter: _RingPainter(_place, context.c.ink, context.c.surface))),
          ),
        ),
      ],
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.place, this.ink, this.under) : super(repaint: place);
  final ValueNotifier<Rect?> place;
  final Color ink, under;

  @override
  void paint(Canvas canvas, Size size) {
    final at = place.value?.inflate(3);
    if (at == null || at.isEmpty) return;
    final shape = RRect.fromRectAndRadius(at, Radius.circular(math.min(at.shortestSide / 2, 26)));
    // A light line on both sides of the dark one, so it shows on black too.
    for (final (color, width) in [(under, 5.0), (ink, 2.0)]) {
      canvas.drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.ink != ink || old.place != place;
}
