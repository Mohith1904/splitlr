/// The logo and the pictures.
library;

import 'package:material_ui/material_ui.dart';

import '../core/pictures.dart';
import '../data/models.dart';
import 'theme.dart';

/// The logo: one coin, cut in two, its halves slid along the cut until they make an S.
class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 26, this.color, this.apart = 0});
  final double size;
  final Color? color;

  /// How far its halves still are from their places. They have arrived at 0.
  final double apart;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: MarkPainter(color ?? context.c.ink, apart));
}

class MarkPainter extends CustomPainter {
  const MarkPainter(this.color, [this.apart = 0]);
  final Color color;
  final double apart;

  // In a square of 24. The gap between them is 1.44.
  static const _round = Radius.circular(8.04);
  static final left = Path()
    ..moveTo(15.966, 1.322)
    ..arcToPoint(const Offset(9.452, 15.953), radius: _round, clockwise: false)
    ..close();
  static final right = Path()
    ..moveTo(14.548, 8.047)
    ..arcToPoint(const Offset(8.034, 22.678), radius: _round)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: color.a * (1 - apart).clamp(0, 1));
    final way = const Offset(8, 18) * apart;
    canvas
      ..scale(size.width / 24)
      ..drawPath(left.shift(-way), paint)
      ..drawPath(right.shift(way), paint);
  }

  @override
  bool shouldRepaint(MarkPainter old) => old.color != color || old.apart != apart;
}

/// The logo with the name beside it. The name is drawn rather than typed, so it's the
/// same on every device, whatever lettering that page uses.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.capitals, this.apart = 0});

  /// How tall the S of the name is.
  final double? capitals;
  final double apart;

  /// How large it comes out where nothing else is said.
  static Size get usualSize => _WordmarkPainter(Colors.black, _usual, 0).size;
  static double get _usual => Type.wide ? 12.9 : 14;

  @override
  Widget build(BuildContext context) {
    final painter = _WordmarkPainter(context.c.ink, capitals ?? _usual, apart);
    return Semantics(
      label: 'Splitlr',
      child: CustomPaint(size: painter.size, painter: painter),
    );
  }
}

class _WordmarkPainter extends CustomPainter {
  const _WordmarkPainter(this.color, this.capitals, this.apart);
  final Color color;
  final double capitals, apart;

  /// The logo without the empty space around it, in its square of 24.
  static const _ink = Rect.fromLTRB(5.33, 0.89, 18.67, 23.11);

  /// How wide the name is, and how tall its S, in the units it's drawn in.
  static const _wide = 320.8, _tall = 68.6;

  double get _mark => capitals * 2.08 / _ink.height;
  double get _name => _ink.width * _mark + capitals * 0.6;
  Size get size => Size(_name + _wide * capitals / _tall, _ink.height * _mark);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(-_ink.left * _mark, -_ink.top * _mark);
    MarkPainter(color, apart).paint(canvas, Size.square(24 * _mark));
    canvas
      ..restore()
      ..translate(_name, (size.height + capitals) / 2)
      ..scale(capitals / _tall)
      ..drawPath(_letters, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WordmarkPainter old) => old.color != color || old.capitals != capitals || old.apart != apart;
}

/// "Splitlr" in the wide lettering of the website, with a round dot like the coin, letter
/// by letter. They stand on 0, so they reach up into the minus.
final nameLetters = [
  _outline(
    'M37.3 1.2Q29.5 1.2 22.7 0.25Q15.9 -0.7 10.8 -3.15Q5.7 -5.6 2.85 -10Q0 -14.4 0 -21.3Q0 -21.5 0 -21.8'
    'Q0 -22.1 0.1 -22.3H15.1Q15 -21.9 14.95 -21.35Q14.9 -20.8 14.9 -20.1Q14.9 -17 17.6 -15.05'
    'Q20.3 -13.1 25.3 -12.2Q30.3 -11.3 37 -11.3Q39.9 -11.3 42.85 -11.55Q45.8 -11.8 48.5 -12.3'
    'Q51.2 -12.8 53.35 -13.7Q55.5 -14.6 56.75 -15.95Q58 -17.3 58 -19.1Q58 -21.7 55.65 -23.25'
    'Q53.3 -24.8 49.3 -25.8Q45.3 -26.8 40.3 -27.5Q35.3 -28.2 29.95 -29.05Q24.6 -29.9 19.6 -31.35'
    'Q14.6 -32.8 10.6 -35.1Q6.6 -37.4 4.25 -41.05Q1.9 -44.7 1.9 -50Q1.9 -54.8 4.2 -58.5Q6.5 -62.2 11 -64.75'
    'Q15.5 -67.3 22.05 -68.6Q28.6 -69.9 37.1 -69.9Q45.7 -69.9 52.1 -68.5Q58.5 -67.1 62.7 -64.5'
    'Q66.9 -61.9 68.95 -58.25Q71 -54.6 71 -50.1V-48.5H56.2V-49.8Q56.2 -52 53.8 -53.7Q51.4 -55.4 47.3 -56.4'
    'Q43.2 -57.4 38 -57.4Q30.8 -57.4 26.3 -56.5Q21.8 -55.6 19.7 -54.05Q17.6 -52.5 17.6 -50.6'
    'Q17.6 -48.3 19.95 -46.9Q22.3 -45.5 26.3 -44.65Q30.3 -43.8 35.3 -43.1Q40.3 -42.4 45.65 -41.5'
    'Q51 -40.6 56 -39.2Q61 -37.8 65 -35.45Q69 -33.1 71.35 -29.55Q73.7 -26 73.7 -20.8Q73.7 -12.8 69.1 -7.95'
    'Q64.5 -3.1 56.3 -0.95Q48.1 1.2 37.3 1.2Z',
  ),
  _outline(
    'M85.8 18.7V-52.7H96.9L98.1 -44.4H98.9Q102.6 -49.6 107.9 -51.75Q113.2 -53.9 119.6 -53.9'
    'Q127.8 -53.9 133.85 -50.9Q139.9 -47.9 143.25 -41.8Q146.6 -35.7 146.6 -26.4Q146.6 -17.1 143.3 -10.95'
    'Q140 -4.8 134.15 -1.8Q128.3 1.2 120.5 1.2Q116.3 1.2 112.5 0.3Q108.7 -0.6 105.6 -2.35Q102.5 -4.1 100.3 -6.7'
    'H99.6V18.7ZM116.3 -10.4Q121.4 -10.4 125 -12.2Q128.6 -14 130.55 -17.4Q132.5 -20.8 132.5 -25.6V-27.1'
    'Q132.5 -32 130.55 -35.4Q128.6 -38.8 124.9 -40.55Q121.2 -42.3 116.1 -42.3Q111 -42.3 107.25 -40.5'
    'Q103.5 -38.7 101.5 -35.25Q99.5 -31.8 99.5 -26.8V-26Q99.5 -22.3 100.65 -19.35Q101.8 -16.4 104 -14.45'
    'Q106.2 -12.5 109.3 -11.45Q112.4 -10.4 116.3 -10.4Z',
  ),
  _outline('M158.3 0V-72.4H172.1V0Z'),
  _outline(
    'M185.9 -52.6L199.7 -52.6L199.7 0L185.9 0ZM184.2 -67.4A8.6 8.6 0 1 1 201.4 -67.4A8.6 8.6 0 1 1 184.2 -67.4Z',
  ),
  _outline(
    'M235.1 1.2Q229.3 1.2 225.7 -0.4Q222.1 -2 220.45 -5.75Q218.8 -9.5 218.8 -16V-42H208.7V-52.7H219.2L222 -68.1'
    'H232.6V-52.7H246.9V-42H232.6V-17Q232.6 -13.3 233.95 -11.4Q235.3 -9.5 240 -9.5H246.9V-0.5Q245.5 0 243.35 0.4'
    'Q241.2 0.8 239 1Q236.8 1.2 235.1 1.2Z',
  ),
  _outline('M258 0V-72.4H271.8V0Z'),
  _outline(
    'M285.6 0V-52.7H296.7L297.7 -43.4H298.5Q299.6 -46.2 301.7 -48.6Q303.8 -51 306.95 -52.45'
    'Q310.1 -53.9 314.1 -53.9Q315.9 -53.9 317.65 -53.65Q319.4 -53.4 320.8 -52.9V-40.8H313.9'
    'Q309.9 -40.8 307.15 -39.45Q304.4 -38.1 302.7 -35.8Q301 -33.5 300.2 -30.75Q299.4 -28 299.4 -25.1V0Z',
  ),
];
final _letters = nameLetters.fold(Path(), (all, letter) => all..addPath(letter, Offset.zero));

/// Turns an outline written the way SVG does into a path. Knows only what the name
/// needs: lines, curves and round arcs, all in absolute places.
Path _outline(String d) {
  final path = Path();
  var at = Offset.zero;
  for (final step in RegExp('([A-Z])([^A-Z]*)').allMatches(d)) {
    final n = [for (final v in RegExp(r'-?[\d.]+').allMatches(step[2]!)) double.parse(v[0]!)];
    switch (step[1]) {
      case 'M':
        at = Offset(n[0], n[1]);
        path.moveTo(at.dx, at.dy);
        // More numbers after a start are lines.
        for (var i = 2; i < n.length; i += 2) {
          at = Offset(n[i], n[i + 1]);
          path.lineTo(at.dx, at.dy);
        }
      case 'L':
        for (var i = 0; i < n.length; i += 2) {
          at = Offset(n[i], n[i + 1]);
          path.lineTo(at.dx, at.dy);
        }
      case 'H':
        at = Offset(n.last, at.dy);
        path.lineTo(at.dx, at.dy);
      case 'V':
        at = Offset(at.dx, n.last);
        path.lineTo(at.dx, at.dy);
      case 'Q':
        for (var i = 0; i < n.length; i += 4) {
          at = Offset(n[i + 2], n[i + 3]);
          path.quadraticBezierTo(n[i], n[i + 1], at.dx, at.dy);
        }
      case 'A':
        at = Offset(n[5], n[6]);
        path.arcToPoint(at, radius: Radius.circular(n[0]), largeArc: n[3] == 1, clockwise: n[4] == 1);
      case 'Z':
        path.close();
    }
  }
  return path;
}

/// Room at the edge of a picture for something beside it. The picture's corners at
/// its two ends are as round as [start] and [end], and its own as [inside].
typedef Room = ({Rect place, double start, double end, double inside});

/// A picture with round corners that leaves [rooms] at its edges. The page's colour
/// is painted over those places. That looks the same as cutting them out, and is far
/// less work for as long as anything in the picture moves.
class Notched extends StatelessWidget {
  const Notched({super.key, required this.rooms, required this.radius, required this.child});
  final List<Room> Function(Size) rooms;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _RoomPainter(rooms, context.c.canvas),
    child: ClipRRect(borderRadius: BorderRadius.circular(radius), child: child),
  );
}

class _RoomPainter extends CustomPainter {
  const _RoomPainter(this.rooms, this.color);
  final List<Room> Function(Size) rooms;
  final Color color;

  static const _up = Offset(0, -1), _down = Offset(0, 1), _left = Offset(-1, 0), _right = Offset(1, 0);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;

    // The bit of page beside a round corner of the picture, at the [tip] where a room
    // ends and the picture goes on [along] its edge. Everything reaches a pixel too
    // far, so no line of the picture shows in between.
    void corner(Offset tip, Offset along, Offset inward, double r) {
      final from = tip + along * r, a = tip + along * r * 0.4477, b = tip + inward * r * 0.4477, to = tip + inward * r;
      final edge = from - inward, back = to - along, out = tip - along - inward;
      canvas.drawPath(
        Path()
          ..moveTo(out.dx, out.dy)
          ..lineTo(edge.dx, edge.dy)
          ..lineTo(from.dx, from.dy)
          ..cubicTo(a.dx, a.dy, b.dx, b.dy, to.dx, to.dy)
          ..lineTo(back.dx, back.dy)
          ..close(),
        paint,
      );
    }

    for (final (:place, :start, :end, :inside) in rooms(size)) {
      if (place.isEmpty) continue;
      final Rect(:left, :top, :right, :bottom) = place;
      final l = left <= 0, t = top <= 0, r = right >= size.width, b = bottom >= size.height;
      Radius own(bool atEdge) => atEdge ? Radius.zero : Radius.circular(inside);
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          l ? left - 1 : left,
          t ? top - 1 : top,
          r ? right + 1 : right,
          b ? bottom + 1 : bottom,
          topLeft: own(l || t),
          topRight: own(r || t),
          bottomLeft: own(l || b),
          bottomRight: own(r || b),
        ),
        paint,
      );
      if (l && !t) corner(place.topLeft, _up, _right, start);
      if (l && !b) corner(place.bottomLeft, _down, _right, end);
      if (r && !t) corner(place.topRight, _up, _left, start);
      if (r && !b) corner(place.bottomRight, _down, _left, end);
      if (t && !l) corner(place.topLeft, _left, _down, start);
      if (t && !r) corner(place.topRight, _right, _down, end);
      if (b && !l) corner(place.bottomLeft, _left, _up, start);
      if (b && !r) corner(place.bottomRight, _right, _up, end);
    }
  }

  @override
  bool shouldRepaint(_RoomPainter old) => true;
}

/// A little picture for a bill or a category.
class BillPic extends StatelessWidget {
  /// What stands for a category in charts and lists.
  BillPic(String category, {super.key, this.size = 38}) : picture = categoryPicture(category);

  /// One picture by name, such as `paid` or `lock`.
  const BillPic.of(this.picture, {super.key, this.size = 38});

  /// The one a bill was saved with. Older bills get one that fits what they're
  /// called.
  BillPic.entry(Entry e, {super.key, this.size = 38})
    : picture = isPicture(e.pic) ? e.pic! : billPicture(e.title, e.category, seed: e.id);

  BillPic.spend(Spend s, {super.key, this.size = 38})
    : picture = isPicture(s.pic) ? s.pic! : billPicture(s.title, s.category, seed: s.id);

  /// For money between two people, from its note. Cash when that says nothing.
  BillPic.loan(String? note, {super.key, String seed = '', this.size = 38})
    : picture = lookAt(note ?? '') == null ? 'cash' : billPicture(note!, 'other', seed: seed);

  final String picture;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/art/bills/$picture.webp',
    width: size,
    height: size,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
  );
}

/// A studio wall in the colour of what's going on, for a figure to stand in
/// front of.
class StudioWall extends StatelessWidget {
  const StudioWall({super.key, required this.tone, required this.child, this.radius = 32});

  /// Above zero when they owe you, below when you owe them.
  final int tone;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final (glow, top, middle, floor, end) = switch (tone.sign) {
      -1 => (0xFF9A5538, 0xFF864328, 0xFF7A3B22, 0xFF642E1A, 0xFF6E3420),
      1 => (0xFF6C7A54, 0xFF5F6D49, 0xFF566442, 0xFF465235, 0xFF4F5C3D),
      _ => (0xFF7D6858, 0xFF6B584A, 0xFF5E4C40, 0xFF493A30, 0xFF54453A),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.6, 0.76, 1],
            colors: [Color(top), Color(middle), Color(floor), Color(end)],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.45, -0.5),
              radius: 1.1,
              colors: [Color(glow), Color(glow).withValues(alpha: 0)],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
