import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

import 'doc_store.dart';
import 'shrink.dart';

Future<Uint8List> shrinkPhoto(Uint8List input, {bool cover = false}) => compute(_shrink, (input, cover));

Future<Uint8List> _shrink((Uint8List, bool) job) {
  final (input, cover) = job;
  final decoded = img.decodeImage(input);
  if (decoded == null) throw const StoreProblem("That file isn't a photo the app can read.");
  var photo = img.bakeOrientation(decoded);
  return fitPhoto((side, quality) async {
    final longest = photo.width > photo.height ? photo.width : photo.height;
    if (longest > side) {
      photo = photo.width >= photo.height
          ? img.copyResize(photo, width: side, interpolation: img.Interpolation.average)
          : img.copyResize(photo, height: side, interpolation: img.Interpolation.average);
    }
    return img.encodeJpg(photo, quality: quality);
  }, cover: cover);
}
