import 'package:flutter/services.dart';

/// Loads the lettering. The website and the phone are set in different fonts, and a
/// browser has to download them first, so each only gets its own.
abstract final class Lettering {
  static const _phone = {
    'Eczar': ['Medium'],
    'Hanken': ['Regular', 'Medium', 'SemiBold', 'Bold'],
  };
  static const _web = {
    'ArchivoWide': ['Medium'],
    'Archivo': ['Regular', 'Medium', 'SemiBold', 'Bold'],
  };

  static final _coming = <bool, Future<void>>{};
  static final _here = <bool>{};

  /// Whether everything for this layout is there.
  static bool has({required bool wide}) => _here.contains(wide);

  static Future<void> load({required bool wide}) => _coming[wide] ??= Future.wait([
    for (final MapEntry(key: family, value: weights) in (wide ? _web : _phone).entries)
      _family(family, weights)
      // Words in another font are better than none at all.
      .catchError((Object _) {}),
  ]).then((_) => _here.add(wide));

  static Future<void> _family(String name, List<String> weights) {
    final font = FontLoader(name);
    for (final w in weights) {
      font.addFont(rootBundle.load('assets/fonts/$name-$w.ttf'));
    }
    return font.load();
  }
}
