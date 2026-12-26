/// Makes photos small enough to keep. Browsers can do that by themselves; phones
/// need some code for it.
library;

export 'shrink_io.dart' if (dart.library.js_interop) 'shrink_web.dart';

/// Firestore records top out at 1 MB, so aim well under that.
const maxPhotoBytes = 400 * 1024;

/// Tries smaller and smaller until the photo fits. [make] draws it with a longest
/// side of so many pixels, at a quality up to 100. A [cover] is only ever shown
/// small, so it is kept much smaller.
Future<T> fitPhoto<T extends List<int>>(Future<T> Function(int side, int quality) make, {required bool cover}) async {
  final most = cover ? maxPhotoBytes ~/ 2 : maxPhotoBytes;
  var side = cover ? 1000 : 1600;
  var quality = 72;
  while (true) {
    final out = await make(side, quality);
    if (out.length <= most || side <= 640) return out;
    quality -= 12;
    if (quality < 48) {
      quality = 60;
      side = (side * 0.75).round();
    }
  }
}
