import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'doc_store.dart';
import 'shrink.dart';

Future<Uint8List> shrinkPhoto(Uint8List input, {bool cover = false}) async {
  final web.ImageBitmap photo;
  try {
    // Turns it the right way up as well.
    photo = await web.window.createImageBitmap(web.Blob([input.toJS].toJS)).toDart;
  } on Object {
    throw const StoreProblem("That file isn't a photo the app can read.");
  }
  try {
    return await fitPhoto((side, quality) => _draw(photo, side, quality), cover: cover);
  } finally {
    photo.close();
  }
}

Future<Uint8List> _draw(web.ImageBitmap photo, int side, int quality) async {
  final scale = math.min(1, side / math.max(photo.width, photo.height));
  final paper = web.HTMLCanvasElement()
    ..width = math.max(1, (photo.width * scale).round())
    ..height = math.max(1, (photo.height * scale).round());
  paper.context2D
    // A JPEG can't be see-through, and black would swallow what's written on it.
    ..fillStyle = 'white'.toJS
    ..fillRect(0, 0, paper.width, paper.height)
    ..imageSmoothingQuality = 'high'
    ..drawImage(photo, 0, 0, paper.width, paper.height);
  final done = Completer<web.Blob?>();
  paper.toBlob(((web.Blob? out) => done.complete(out)).toJS, 'image/jpeg', (quality / 100).toJS);
  final out = await done.future;
  if (out == null) throw const StoreProblem("That photo is too large. Try a smaller one.");
  return (await out.arrayBuffer().toDart).toDart.asUint8List();
}
