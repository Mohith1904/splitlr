/// How everything except the website's opening moves: quick to start and soft to
/// stop, out of whatever was pressed, and back the same way in less time.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

abstract final class Motion {
  static const enter = Duration(milliseconds: 270);
  static const leave = Duration(milliseconds: 160);

  /// Never the same speed all the way.
  static const curve = Cubic(0.16, 1, 0.3, 1);
  static const back = FlippedCurve(curve);

  static const sheet = AnimationStyle(duration: enter, reverseDuration: leave, curve: curve, reverseCurve: back);

  /// How long something takes here, or no time at all for people who asked for
  /// less movement.
  static Duration of(BuildContext context, {bool leaving = false}) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : leaving
      ? leave
      : enter;

  /// How far [animation] has come, eased whichever way it runs.
  static double at(Animation<double> animation) => switch (animation.status) {
    AnimationStatus.reverse => back.transform(animation.value),
    _ => curve.transform(animation.value),
  };
}

/// Remembers what was pressed last, so whatever that opens can come out of it.
class PressWatcher extends StatefulWidget {
  const PressWatcher({super.key, required this.child});
  final Widget child;

  static Offset? _at;
  static final _since = Stopwatch();

  /// The middle of what was pressed, by hand or with the keyboard.
  static Offset? get origin {
    if (_at != null && _since.elapsedMilliseconds < 1500) return _at;
    final box = FocusManager.instance.primaryFocus;
    return box?.context?.findRenderObject() is RenderBox && box!.rect.shortestSide < 200 ? box.rect.center : null;
  }

  @override
  State<PressWatcher> createState() => _PressWatcherState();
}

class _PressWatcherState extends State<PressWatcher> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
  }

  bool _key(KeyEvent e) {
    if (e is KeyDownEvent) PressWatcher._at = null;
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (e) {
      PressWatcher._at = e.position;
      PressWatcher._since
        ..reset()
        ..start();
    },
    child: widget.child,
  );
}

/// Opens something over the page. It grows out of what was pressed, and goes back
/// into it when it closes.
Future<T?> grow<T>(BuildContext context, WidgetBuilder builder) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _Grown<T>(
      builder,
      from: PressWatcher.origin,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

class _Grown<T> extends RawDialogRoute<T> {
  _Grown(WidgetBuilder builder, {Offset? from, required CapturedThemes themes, required super.barrierLabel})
    : super(
        barrierColor: const Color(0x8A141213),
        transitionDuration: Motion.enter,
        pageBuilder: (_, _, _) => SafeArea(child: themes.wrap(Builder(builder: builder))),
        transitionBuilder: (context, animation, _, child) => _Grow(animation, from: from, child: child),
      );

  @override
  Duration get reverseTransitionDuration => Motion.leave;
}

class _Grow extends StatelessWidget {
  const _Grow(this.animation, {required this.from, required this.child});
  final Animation<double> animation;
  final Offset? from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: animation, child: child);
    final size = MediaQuery.sizeOf(context);
    final from = this.from ?? size.center(Offset.zero);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (_, child) {
        final v = Motion.at(animation);
        return Opacity(
          opacity: math.min(1, animation.value * 2.2),
          child: Transform.scale(
            // It covers the whole window, so this shrinks it towards what was pressed.
            origin: from - size.center(Offset.zero),
            scale: 0.35 + 0.65 * v,
            child: child,
          ),
        );
      },
    );
  }
}

/// One page to the next: a phone's comes in from the side, the website's rises a
/// little. Going back is the same the other way round.
class SoftPages extends PageTransitionsBuilder {
  const SoftPages();

  @override
  Duration get transitionDuration => Motion.enter;

  @override
  Duration get reverseTransitionDuration => Motion.leave;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => SoftPage(animation, secondaryAnimation, child: child);
}

class SoftPage extends StatelessWidget {
  const SoftPage(this.animation, this.next, {super.key, required this.child, this.rise});
  final Animation<double> animation;

  /// Runs while another page comes over this one.
  final Animation<double> next;
  final Widget child;

  /// How far it comes up. By default that's up to the size of the window.
  final double? rise;

  /// The page that goes is out of sight before the one that comes can be read, so
  /// their words never mix.
  static double _shown(Animation<double> a) =>
      ((a.value - (a.status == AnimationStatus.reverse ? 0.45 : 0.12)) / 0.4).clamp(0, 1);

  static double _under(Animation<double> a) =>
      a.status == AnimationStatus.reverse ? 1 - ((a.value - 0.15) / 0.4).clamp(0, 1) : 1 - (a.value * 5).clamp(0, 1);

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final up = rise ?? (context.wide ? 18 : 0);
    return AnimatedBuilder(
      animation: Listenable.merge([animation, next]),
      child: child,
      builder: (_, child) {
        final left = 1 - Motion.at(animation);
        return Opacity(
          opacity: _shown(animation) * _under(next),
          child: FractionalTranslation(
            translation: Offset(up == 0 && rise == null ? left * 0.24 : 0, 0),
            child: Transform.translate(offset: Offset(0, up * left), child: child),
          ),
        );
      },
    );
  }
}
