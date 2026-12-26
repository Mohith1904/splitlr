import 'dart:math' as math;

import '../core/dates.dart';
import '../core/money.dart';
import 'charts.dart';
import 'kit.dart';

/// One step of a [BalanceLine]: what changed on a day, and where it left things.
class BalanceStep {
  const BalanceStep(this.date, this.before, this.after, {this.way = const []});
  final DateTime date;

  /// With the interest up to that day.
  final int before, after;

  /// How it came to [before] since the last step, at a few days spread out evenly.
  final List<int> way;

  int get change => after - before;
}

/// What is between two people over time, in one line: up when you lent, down when
/// it came back, and slowly up with interest. Green while they owe you, rust while you
/// owe them.
class BalanceLine extends StatelessWidget {
  const BalanceLine(this.steps, this.currency, {super.key, this.end, this.height = 120});

  /// As many as are drawn on the widest screen.
  static const most = 8;

  /// Oldest first.
  final List<BalanceStep> steps;

  /// Today, if interest has moved it since the last one.
  final BalanceStep? end;
  final String currency;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    String said(BalanceStep s) =>
        '${s.date.day} ${monthNames[s.date.month - 1]}: ${formatMoney(s.after.abs(), currency)}'
        '${s.after < 0 ? ', you owe' : ''}';
    final now = end != null && end!.after != steps.last.after
        ? '. Today: ${formatMoney(end!.after.abs(), currency)}'
        : '';
    return Semantics(
      label: 'How it went. ${steps.map(said).join('. ')}$now',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          // As many as have room for their words, the latest ones.
          final room = (box.maxWidth / MediaQuery.textScalerOf(context).scale(74)).floor().clamp(1, most);
          final skip = steps.length > room ? steps.length - room : 0;
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Motion.of(context) * 2,
            curve: Motion.curve,
            builder: (context, shown, _) => CustomPaint(
              size: Size(box.maxWidth, MediaQuery.textScalerOf(context).scale(height)),
              painter: _Line(
                steps.sublist(skip),
                end,
                skip == 0 ? 0 : steps[skip - 1].after,
                currency,
                c,
                MediaQuery.textScalerOf(context),
                shown,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Line extends CustomPainter {
  const _Line(this.steps, this.end, this.before, this.currency, this.c, this.scaler, this.shown);
  final List<BalanceStep> steps;
  final BalanceStep? end;

  /// Where it stood before the first one that is drawn.
  final int before;
  final String currency;
  final Palette c;
  final TextScaler scaler;
  final double shown;

  @override
  void paint(Canvas canvas, Size size) {
    final small = Type.tiny.copyWith(color: c.muted, height: 1.2);
    final strong = Type.tiny.copyWith(color: c.ink, fontWeight: FontWeight.w600, height: 1.2);
    TextPainter words(String text, TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final line = words('0', strong).height;

    final all = [
      before,
      for (final s in [...steps, ?end]) ...[...s.way, s.before, s.after],
      0,
    ];
    final high = all.reduce((a, b) => a > b ? a : b), low = all.reduce((a, b) => a < b ? a : b);
    // Room for the words above and below, and for the days at the bottom.
    final top = line + 6, bottom = size.height - line - 8 - (low < 0 ? line + 4 : 0);
    double y(int v) => high == low ? bottom : bottom - (v - low) / (high - low) * (bottom - top);

    // By day, but never closer together than their words need.
    final first = steps.first.date, days = daysBetween(first, today()).clamp(1, 100000);
    final gap = steps.length < 2 ? 0.0 : (size.width - 60) / steps.length;
    final xs = <double>[];
    for (final (i, s) in steps.indexed) {
      final wish = 8 + (size.width - 76) * daysBetween(first, s.date) / days;
      final least = i == 0 ? 8.0 : xs.last + gap;
      final most = size.width - 60 - (steps.length - 1 - i) * gap;
      xs.add(wish.clamp(least, most < least ? least : most));
    }

    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, 4 + (size.width - 4) * shown, size.height));
    var at = before, x = 0.0;
    // Every point of it, for the words to keep clear of.
    final course = <Offset>[];
    // Along to the next step, up with whatever interest came on top on the way.
    void run(double to, List<int> way) {
      // In two parts if that turned it around.
      final parts = [
        [(x, at)],
      ];
      for (final (i, v) in way.indexed) {
        final next = x + (to - x) * (i + 1) / way.length;
        final (from, was) = parts.last.last;
        if (was.sign * v.sign < 0) {
          final zero = from + (next - from) * was / (was - v);
          parts.last.add((zero, 0));
          parts.add([(zero, 0)]);
        }
        parts.last.add((next, v));
      }
      for (final part in parts) {
        final side = part.map((p) => p.$2.sign).firstWhere((s) => s != 0, orElse: () => 0);
        final color = side < 0 ? c.orange : c.jade;
        final line = [for (final (at, v) in part) Offset(at, y(v))];
        course.addAll(line);
        canvas.drawPath(
          Path()..addPolygon([Offset(line.first.dx, y(0)), ...line, Offset(line.last.dx, y(0))], true),
          Paint()..color = color.withValues(alpha: 0.1),
        );
        // In one go, or there would be a knot at every point.
        if (side != 0 || x > 0) canvas.drawPath(Path()..addPolygon(line, false), _pen(side == 0 ? c.faint : color));
      }
      x = to;
    }

    for (final (i, s) in steps.indexed) {
      if (i > 0 || before != 0) run(xs[i], [...s.way, s.before]);
      x = xs[i];
      _stroke(
        canvas,
        Offset(x, y(s.before)),
        Offset(x, y(s.after)),
        (s.after == 0 ? s.before : s.after) < 0 ? c.orange : c.jade,
      );
      at = s.after;
    }
    run(size.width, [...?end?.way, end?.before ?? at]);
    canvas.restore();

    if (shown < 0.6) return;
    var last = -100.0;
    for (final (i, s) in steps.indexed) {
      final up = s.change > 0;
      final whole = formatMoney(s.change.abs(), currency);
      final sum = whole.length <= 8 ? whole : compactMoney(s.change.abs(), currency);
      final change = words('${up ? '+' : '\u2212'}$sum', strong);
      final day = words('${s.date.day} ${months[s.date.month - 1]}', small);
      final right = i + 1 < xs.length ? xs[i + 1] : size.width;
      final wish = math.max(0.0, math.min(xs[i] + 7, size.width - change.width));
      final left = wish + change.width > right + 10 ? right - change.width - 2 : wish;
      // Above the line when it went up, inside the step when it went down. Clear of it
      // where interest takes it up or down below the words.
      final near = [y(s.after), ..._between(course, left, left + change.width)];
      final under = near.reduce(math.max) + 5;
      // Down to nothing there is no room below, only the days.
      final above = up || under + line > size.height - line;
      change.paint(canvas, Offset(left, above ? near.reduce(math.min) - line - 4 : under));
      final place = math.max(0.0, math.min(xs[i] - 5, size.width - day.width));
      if (place > last + 6) {
        day.paint(canvas, Offset(place, size.height - line));
        last = place + day.width;
      }
    }
  }

  /// How high [course] is from [left] to [right].
  static Iterable<double> _between(List<Offset> course, double left, double right) sync* {
    for (final (i, b) in course.indexed.skip(1)) {
      final a = course[i - 1];
      if (b.dx <= a.dx || b.dx < left || a.dx > right) continue;
      for (final x in [math.max(a.dx, left), math.min(b.dx, right)]) {
        yield a.dy + (b.dy - a.dy) * (x - a.dx) / (b.dx - a.dx);
      }
    }
  }

  void _stroke(Canvas canvas, Offset a, Offset b, Color color) => canvas.drawLine(a, b, _pen(color));

  Paint _pen(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  bool shouldRepaint(_Line old) => old.shown != shown || old.steps != steps || old.c != c || old.scaler != scaler;
}
