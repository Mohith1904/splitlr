import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/core/pictures.dart';
import 'package:splitlr/services/letter_picture.dart';

import 'app.dart';

void main() {
  setUpAll(loadFonts);

  /// A picture of 24 by 24 dots, a little noisy like the ones from the internet.
  Future<Uint8List> dots(void Function(Canvas) draw) async {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder)..scale(24 / 96));
    final image = await recorder.endRecording().toImage(24, 24);
    final all = (await image.toByteData())!.buffer.asUint8List(), random = Random(3);
    return Uint8List.fromList([
      for (final (i, v) in all.indexed) i % 4 == 3 ? v : (v + random.nextInt(9) - 4).clamp(0, 255),
    ]);
  }

  Future<Uint8List> photo(String file) async {
    final data = await rootBundle.load(file);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 24, targetHeight: 24);
    return (await (await codec.getNextFrame()).image.toByteData())!.buffer.asUint8List();
  }

  testWidgets('knows the letters Google draws from photos', (tester) async {
    await tester.runAsync(() async {
      for (final color in const [0xFF78909C, 0xFF004D40, 0xFFEF6C00, 0xFF7B1FA2, 0xFFC2185B, 0xFF0288D1, 0xFF33691E]) {
        for (final letter in ['M', 'W', 'i', 'O', 'Q']) {
          final words = TextPainter(
            text: TextSpan(
              text: letter,
              style: const TextStyle(fontFamily: 'Archivo', fontSize: 58, color: Colors.white),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final picture = await dots((canvas) {
            canvas.drawColor(Color(color), BlendMode.src);
            words.paint(canvas, Offset(48 - words.width / 2, 48 - words.height / 2));
          });
          expect(isLetter(picture), isTrue, reason: '$letter on ${color.toRadixString(16)}');
        }
      }
      // Its older one, a person in two blues.
      final outline = await dots((canvas) {
        final blue = Paint()..color = const Color(0xFF4373DB);
        canvas
          ..drawColor(const Color(0xFFA0C3FF), BlendMode.src)
          ..drawCircle(const Offset(48, 37), 18, blue)
          ..drawRRect(RRect.fromLTRBR(17, 61, 79, 110, const Radius.circular(20)), blue);
      });
      expect(isLetter(outline), isTrue);
      for (final cover in covers) {
        expect(isLetter(await photo('assets/art/covers/$cover.webp')), isFalse, reason: cover);
      }
      for (var figure = 1; figure <= 20; figure++) {
        expect(isLetter(await photo('assets/art/people/$figure.webp')), isFalse, reason: 'figure $figure');
      }
      // A face in front of a plain wall isn't one either.
      final face = await dots((canvas) {
        canvas
          ..drawColor(const Color(0xFF6D8FB5), BlendMode.src)
          ..drawOval(const Rect.fromLTWH(30, 18, 36, 46), Paint()..color = const Color(0xFFB9835E))
          ..drawOval(const Rect.fromLTWH(16, 66, 64, 60), Paint()..color = const Color(0xFFF2F2F2));
      });
      expect(isLetter(face), isFalse);
    });
  });
}
