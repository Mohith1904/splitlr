import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether there's a photo at an address. For people who never chose one, Google draws the
/// first letter of their name on a plain colour, or an outline. A wooden figure says more.
final isPhotoProvider = FutureProvider.family<bool, String>((ref, url) async {
  final dots = await _small(NetworkImage(url));
  return dots == null || !isLetter(dots);
});

/// Whether to show someone's own photo. Not while that isn't known yet.
bool hasPhoto(WidgetRef ref, String? url) => url != null && (ref.watch(isPhotoProvider(url)).value ?? false);

/// The picture in 24 by 24 dots.
Future<Uint8List?> _small(ImageProvider picture) {
  final done = Completer<Uint8List?>();
  final stream = ResizeImage(picture, width: 24, height: 24).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (info, _) async {
      stream.removeListener(listener);
      final dots = await info.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      info.dispose();
      if (!done.isCompleted) done.complete(dots?.buffer.asUint8List());
    },
    onError: (e, _) {
      stream.removeListener(listener);
      if (!done.isCompleted) done.completeError(e);
    },
  );
  stream.addListener(listener);
  return done.future;
}

/// Whether a picture, as red, green, blue and see-through for each dot, is nothing but a
/// shape of one colour on another: a letter, or the outline of a person.
bool isLetter(Uint8List dots) {
  final all = dots.length ~/ 4;
  int at(int dot, int part) => dots[dot * 4 + part];

  // The colour behind it covers more than half, so it's what is in the middle of all of them.
  final plain = [
    for (var part = 0; part < 3; part++) ([for (var i = 0; i < all; i++) at(i, part)]..sort())[all ~/ 2],
  ];
  int apart(int dot) => [0, 1, 2].fold(0, (sum, part) => sum + (at(dot, part) - plain[part]).abs());
  final others = [
    for (var i = 0; i < all; i++)
      if (apart(i) > 40) i,
  ];
  if (others.isEmpty) return true;
  if (others.length > all * 0.5) return false;

  // The shape is what is furthest from that. Every dot has to be a mix of the two.
  final far = others.reduce((a, b) => apart(b) > apart(a) ? b : a);
  final way = [for (var part = 0; part < 3; part++) at(far, part) - plain[part]];
  final long = way.fold(0, (sum, w) => sum + w * w);
  bool mixed(int dot) {
    final along = [0, 1, 2].fold(0, (sum, part) => sum + (at(dot, part) - plain[part]) * way[part]) / long;
    return [0, 1, 2].every((part) => (plain[part] + way[part] * along.clamp(0, 1) - at(dot, part)).abs() < 20);
  }

  return others.where((dot) => !mixed(dot)).length < all * 0.03;
}
