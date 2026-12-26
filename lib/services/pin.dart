import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A 4-digit PIN for this device. Only a salted, repeated hash is kept.
class Pin {
  Pin(this._prefs);
  final SharedPreferences _prefs;

  static const length = 4;
  static const _tries = 5;

  bool get isSet => _prefs.getString('pinHash') != null;

  Future<void> set(String pin) async {
    final r = Random.secure();
    final salt = base64Encode([for (var i = 0; i < 16; i++) r.nextInt(256)]);
    await _prefs.setString('pinSalt', salt);
    await _prefs.setString('pinHash', _hash(pin, salt));
    await _reset();
  }

  Future<void> clear() async {
    await _prefs.remove('pinSalt');
    await _prefs.remove('pinHash');
    await _reset();
  }

  Future<void> _reset() async {
    await _prefs.remove('pinTries');
    await _prefs.remove('pinWait');
  }

  /// How long until another try is allowed.
  Duration get wait {
    final until = DateTime.fromMillisecondsSinceEpoch(_prefs.getInt('pinWait') ?? 0);
    final left = until.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Every fifth wrong try adds a wait that doubles: 30 s, 1 min, 2 min...
  Future<bool> check(String pin) async {
    if (wait > Duration.zero) return false;
    if (_hash(pin, _prefs.getString('pinSalt') ?? '') == _prefs.getString('pinHash')) {
      await _reset();
      return true;
    }
    final tries = (_prefs.getInt('pinTries') ?? 0) + 1;
    await _prefs.setInt('pinTries', tries);
    if (tries % _tries == 0) {
      final seconds = 30 * pow(2, min(tries ~/ _tries - 1, 6)).toInt();
      await _prefs.setInt('pinWait', DateTime.now().add(Duration(seconds: seconds)).millisecondsSinceEpoch);
    }
    return false;
  }

  static String _hash(String pin, String salt) {
    final mac = Hmac(sha256, utf8.encode(salt));
    var bytes = mac.convert(utf8.encode(pin)).bytes;
    for (var i = 0; i < 5000; i++) {
      bytes = mac.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }
}
