/// The cut that goes through the logo, for the one thing to press: in the main button of a
/// page, in a message you can do something about, and beside the name on a phone.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// How far the cut goes to the right for each pixel it goes up. See the halves in
/// [MarkPainter].
const lean = 6.514 / 14.631;

/// How wide it's open.
const _open = 5.0;

/// A pill whose end is cut off. A button beside another one stays whole, see [beside].
class CutPill extends OutlinedBorder {
  const CutPill({super.side});

  /// Where the middle of the cut is in a button of this size. The cut leans towards the
  /// words, so where those are large it's nearer to the end.
  static double middle(Size size) =>
      size.width - math.min(size.height * 0.93, math.max(38, 50 - math.max(0, size.height - 54) / 2));

  /// Between the words and the end of the button, for one that is [height] tall.
  static EdgeInsets room(double height, {double before = 26}) => EdgeInsets.fromLTRB(before, 0, height * 0.98 + 9, 0);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final x = rect.left + middle(rect.size), over = rect.height / 2 * lean;
    return Path.combine(
      PathOperation.difference,
      Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2))),
      Path()..addPolygon([
        Offset(x + over, rect.top),
        Offset(x + over + _open, rect.top),
        Offset(x - over + _open, rect.bottom),
        Offset(x - over, rect.bottom),
      ], true),
    );
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  CutPill copyWith({BorderSide? side}) => CutPill(side: side ?? this.side);

  @override
  CutPill scale(double t) => CutPill(side: side.scale(t));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.solid) canvas.drawPath(getOuterPath(rect), side.toPaint());
  }

  @override
  bool operator ==(Object other) => other is CutPill && other.side == side;

  @override
  int get hashCode => side.hashCode;
}

/// For a black button beside another one. The words need the room there, and neither of the
/// two is the one thing to press.
final beside = FilledButton.styleFrom(
  shape: const StadiumBorder(),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

/// One of the two pieces of a message: what it says, or what can be done about it. They
/// stand side by side, and each reaches a little into the other's room.
class CutPiece extends ShapeBorder {
  const CutPiece({required this.last});
  final bool last;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final over = rect.height / 2 * lean, r = math.min(26.0, rect.height / 2);
    final edge = last ? rect.left + _open / 2 : rect.right - _open / 2;
    return last
        ? _soft([
            (Offset(edge + over, rect.top), 1),
            (rect.topRight, r),
            (rect.bottomRight, r),
            (Offset(edge - over, rect.bottom), 1),
          ])
        : _soft([
            (rect.topLeft, r),
            (Offset(edge + over, rect.top), 1),
            (Offset(edge - over, rect.bottom), 1),
            (rect.bottomLeft, r),
          ]);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  CutPiece scale(double t) => this;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  bool operator ==(Object other) => other is CutPiece && other.last == last;

  @override
  int get hashCode => last.hashCode;
}

/// A picture with round corners that leaves [room] for the name at its top left. Its side
/// beside the name leans like the cut. The page's colour is painted over that place, as in
/// `Notched`.
class CutPicture extends StatelessWidget {
  const CutPicture({super.key, required this.room, required this.page, required this.child});

  /// The width is the one half way up.
  final Size room;

  /// The colour around the picture.
  final Color page;
  final Widget child;

  static const radius = 32.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _CutRoom(room, page),
    child: ClipRRect(borderRadius: BorderRadius.circular(radius), child: child),
  );
}

class _CutRoom extends CustomPainter {
  const _CutRoom(this.room, this.color);
  final Size room;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final over = room.height / 2 * lean;
    final picture = _soft([
      (Offset(room.width + over, 0), 12),
      (Offset(size.width, 0), CutPicture.radius),
      (Offset(size.width, size.height), CutPicture.radius),
      (Offset(0, size.height), CutPicture.radius),
      (Offset(0, room.height), 26),
      (Offset(room.width - over, room.height), 12),
    ]);
    // A pixel too far, so that no line of the picture shows at the edge.
    final corner = Path()..addRect(Rect.fromLTRB(-1, -1, room.width + 60, room.height + 60));
    canvas.drawPath(Path.combine(PathOperation.difference, corner, picture), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CutRoom old) => old.room != room || old.color != color;
}

/// A shape with corners that are each as round as they say.
Path _soft(List<(Offset, double)> corners) {
  final path = Path(), n = corners.length;
  for (final (i, (at, round)) in corners.indexed) {
    final before = corners[(i + n - 1) % n].$1 - at, after = corners[(i + 1) % n].$1 - at;
    final u = before / before.distance, v = after / after.distance;
    final half = math.acos((u.dx * v.dx + u.dy * v.dy).clamp(-1.0, 1.0)) / 2;
    final reach = math.min(round / math.tan(half), math.min(before.distance, after.distance) / 2);
    final from = at + u * reach, to = at + v * reach;
    i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
    path.arcToPoint(to, radius: Radius.circular(reach * math.tan(half)), clockwise: u.dx * v.dy - u.dy * v.dx < 0);
  }
  return path..close();
}
