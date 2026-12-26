import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:qr/qr.dart' as qr;

import 'kit.dart';

/// A QR code, always dark on white so every scanner can read it.
class QrCode extends StatelessWidget {
  const QrCode(this.data, {super.key, this.size = 200});
  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'QR code',
    child: Container(
      // Scanners need a white margin four cells wide.
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: CustomPaint(size: Size.square(size), painter: _QrPainter(data, MediaQuery.devicePixelRatioOf(context))),
    ),
  );
}

/// The code as a picture to send or save, with [title] above it and [below] under it.
Future<Uint8List> qrPicture(String data, {required String title, required String below}) async {
  const wide = 900.0, high = 1100.0, side = 660.0;
  final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
  canvas.drawRect(const Rect.fromLTWH(0, 0, wide, high), Paint()..color = Colors.white);
  void line(String words, double middle, TextStyle style) {
    final text = TextPainter(
      text: TextSpan(
        text: words,
        style: style.copyWith(color: const Color(0xFF141213)),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: wide - 80);
    text.paint(canvas, Offset((wide - text.width) / 2, middle - text.height / 2));
    text.dispose();
  }

  line(title, 104, Type.heading.copyWith(fontSize: 60));
  line(below, high - 84, Type.body.copyWith(fontSize: 38));
  canvas.translate((wide - side) / 2, 210);
  _QrPainter(data, 1).paint(canvas, const Size.square(side));
  final picture = recorder.endRecording();
  final image = await picture.toImage(wide.round(), high.round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data, this.pixelRatio) : image = qr.QrImage(qr.QrCode(payload: qr.QrPayload.fromString(data)));

  final String data;
  final double pixelRatio;
  final qr.QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    final n = image.moduleCount;
    // Whole pixels per cell keeps the edges sharp and leaves no gaps.
    final cell = (size.width * pixelRatio / n).floorToDouble() / pixelRatio;
    final edge = ((size.width - cell * n) / 2 * pixelRatio).roundToDouble() / pixelRatio;
    final paint = Paint()
      ..color = const Color(0xFF17213B)
      ..isAntiAlias = false;
    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        if (!image.isDark(row, col)) continue;
        canvas.drawRect(Rect.fromLTWH(edge + col * cell, edge + row * cell, cell, cell), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data || old.pixelRatio != pixelRatio;
}
