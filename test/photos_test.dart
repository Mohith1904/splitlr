import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:splitlr/data/shrink.dart';

void main() {
  test('a photo is tried at a lower quality first, then smaller', () async {
    final tried = <(int, int)>[];
    Future<List<int>> make(int side, int quality) async {
      tried.add((side, quality));
      return List.filled(side < 1000 ? 1000 : maxPhotoBytes + 1, 0);
    }

    expect(await fitPhoto(make, cover: false), hasLength(1000));
    expect(tried, [(1600, 72), (1600, 60), (1600, 48), (1200, 60), (1200, 48), (900, 60)]);
  });

  test('it stops at a size where bills are still readable', () async {
    var last = 0;
    await fitPhoto((side, _) async => List.filled(maxPhotoBytes + (last = side), 0), cover: true);
    expect(last, inInclusiveRange(480, 640));
  });

  test('big photos come out small enough, whatever is on them', () async {
    final random = math.Random(4);
    final photo = img.Image(width: 2600, height: 1800);
    // Noise is the hardest thing there is to keep small.
    for (final p in photo) {
      p.setRgb(random.nextInt(256), random.nextInt(256), random.nextInt(256));
    }
    final out = await shrinkPhoto(Uint8List.fromList(img.encodeJpg(photo, quality: 90)));
    expect(out.length, lessThanOrEqualTo(maxPhotoBytes));
    final small = img.decodeJpg(out)!;
    expect(small.width, lessThanOrEqualTo(1600));
    expect(small.width / small.height, closeTo(2600 / 1800, 0.01));
  });

  test('something else is turned down in plain words', () {
    expect(shrinkPhoto(Uint8List.fromList([1, 2, 3])), throwsA(isA<Object>()));
  });
}
