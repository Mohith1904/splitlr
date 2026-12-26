import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../core/bill_reader.dart';
import 'pictures.dart';

const canScan = true;

/// Uses Google's on-device text recognition. The photo never leaves the phone.
Future<List<String>> readLines(Picture picture) async {
  final reader = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final found = await reader.processImage(InputImage.fromFilePath(picture.path));
    return joinRows([
      for (final block in found.blocks)
        for (final line in block.lines)
          TextPiece(
            line.text,
            line.boundingBox.left,
            line.boundingBox.top,
            line.boundingBox.right,
            line.boundingBox.bottom,
          ),
    ]);
  } finally {
    await reader.close();
  }
}
