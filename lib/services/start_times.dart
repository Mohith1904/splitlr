import 'page.dart';

/// When each part of the last start was done, in milliseconds since the page or the app was
/// opened. Settings shows them, so a slow start can be asked what it waited for.
abstract final class StartTimes {
  static final _all = <(String, int)>[];

  static List<(String, int)> get all => List.unmodifiable(_all);

  /// Only the first time counts.
  static void note(String what) {
    if (_all.every((t) => t.$1 != what)) _all.add((what, sinceStart));
  }
}
