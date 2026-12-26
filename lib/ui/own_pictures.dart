import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'seat.dart';

/// The pictures that Home had the last time. Getting them is the first thing the app does, so
/// they are mostly there by the time Home asks for them.
abstract final class HomePictures {
  static const _key = 'homePictures';

  static void fetch(SharedPreferences prefs) {
    for (final name in prefs.getStringList(_key) ?? SeatScene.always) {
      final stream = AssetImage(name).resolve(ImageConfiguration(bundle: rootBundle));
      late final ImageStreamListener listener;
      void done() => stream.removeListener(listener);
      listener = ImageStreamListener((picture, _) {
        picture.dispose();
        done();
      }, onError: (_, _) => done());
      stream.addListener(listener);
    }
  }

  static void remember(SharedPreferences prefs, List<String> names) {
    // Other pages have pictures as well, but only Home has the seat.
    if (names.contains(SeatScene.always.first)) unawaited(prefs.setStringList(_key, names));
  }
}

/// Every picture below [context] that comes with the app: what they're called, and when all
/// of them can be drawn. Somebody's photo comes from the internet, so nobody waits for that.
({List<String> names, Future<void> there}) ownPictures(BuildContext context) {
  final all = <ImageProvider>{};
  void look(Element e) {
    if (e.widget case Image(:final image) when _isOwn(image)) all.add(image);
    e.visitChildren(look);
  }

  context.visitChildElements(look);
  return (
    names: [
      for (final p in all)
        if (p case AssetImage(:final assetName)) assetName,
    ],
    there: _all([for (final p in all) precacheImage(p, context, onError: (_, _) {})]),
  );
}

Future<void> _all(List<Future<void>> pictures) async => Future.wait(pictures);

bool _isOwn(ImageProvider p) => switch (p) {
  ResizeImage(:final imageProvider) => _isOwn(imageProvider),
  _ => p is! NetworkImage,
};
