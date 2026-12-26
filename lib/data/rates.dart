import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';

/// Daily exchange rates from frankfurter.dev, which is free and needs no key.
/// Only currency codes and a date are sent. Rates are kept on the device so
/// conversion still works offline.
class Rates {
  Rates(this._prefs, {http.Client? client}) : _http = client ?? http.Client();

  final SharedPreferences _prefs;
  final http.Client _http;

  static String _key(String from, String to, String day) => 'rate:$from:$to:$day';

  /// How many [to] one [from] buys on [day], or null if it can't be found.
  Future<double?> rate(String from, String to, {DateTime? day}) async {
    if (from == to) return 1;
    final d = day == null || day.isAfter(today()) ? today() : day;
    final key = dayKey(d);
    final saved = _prefs.getDouble(_key(from, to, key));
    if (saved != null) return saved;
    try {
      final uri = Uri.https('api.frankfurter.dev', '/v2/rates', {
        'base': from,
        'quotes': to,
        if (key != dayKey(today())) 'date': key,
      });
      final res = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final value = readRate(jsonDecode(res.body), to);
        if (value != null) {
          await _prefs.setDouble(_key(from, to, key), value);
          await _prefs.setDouble(_key(from, to, 'last'), value);
          return value;
        }
      }
    } on Exception catch (_) {
      // Offline or the service is down: fall through to the last known rate.
    }
    return last(from, to);
  }

  /// Most recent rate seen on this device, in either direction.
  double? last(String from, String to) {
    if (from == to) return 1;
    final straight = _prefs.getDouble(_key(from, to, 'last'));
    if (straight != null) return straight;
    final back = _prefs.getDouble(_key(to, from, 'last'));
    return back == null || back == 0 ? null : 1 / back;
  }
}

/// Accepts either shape the service returns: a list of `{quote, rate}` or a
/// `rates` map.
double? readRate(Object? body, String to) {
  if (body is List) {
    for (final row in body) {
      if (row is Map && row['quote'] == to && row['rate'] is num) return (row['rate'] as num).toDouble();
    }
  }
  if (body is Map && body['rates'] is Map && (body['rates'] as Map)[to] is num) {
    return ((body['rates'] as Map)[to] as num).toDouble();
  }
  return null;
}
