/// Expense dates are calendar days, not moments, so they are stored as
/// `yyyy-MM-dd` text and never shift with the time zone.
library;

const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// What time it is. Tests set it, so they see the same on any day.
DateTime Function() timeNow = DateTime.now;

DateTime today() => dayOf(timeNow());

String dayKey(DateTime d) =>
    '${'${d.year}'.padLeft(4, '0')}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

DateTime parseDay(Object? v) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch('$v');
  if (m == null) return today();
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

/// Whole days from [a] to [b], unaffected by daylight saving.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Same day of the month, [n] months on. The 31st becomes the last day of a
/// shorter month.
DateTime addMonths(DateTime d, int n) {
  final first = DateTime(d.year, d.month + n);
  final last = DateTime(first.year, first.month + 1, 0).day;
  return DateTime(first.year, first.month, d.day > last ? last : d.day);
}

/// `Today`, `Yesterday`, `Mon 21 Dec`, or `21 Dec 2025` for other years.
String friendlyDay(DateTime d, {DateTime? now}) {
  final t = dayOf(now ?? timeNow());
  final diff = daysBetween(d, t);
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff == -1) return 'Tomorrow';
  final base = '${d.day} ${months[d.month - 1]}';
  return d.year == t.year ? base : '$base ${d.year}';
}

/// Always the date itself: `21 Dec`, with the year when it's most of a year away.
String shortDay(DateTime d, {DateTime? now}) {
  final base = '${d.day} ${months[d.month - 1]}';
  return daysBetween(d, now ?? timeNow()).abs() < 300 ? base : '$base ${d.year}';
}

/// For the middle of a sentence: `today`, `yesterday`, `tomorrow` or `on 21 Dec`.
String onDay(DateTime d, {DateTime? now}) {
  final day = friendlyDay(d, now: now);
  return RegExp(r'^\d').hasMatch(day) ? 'on $day' : day.toLowerCase();
}

/// `just now`, `5 min ago`, `3 h ago`, then the day.
String friendlyTime(DateTime at, {DateTime? now}) {
  final diff = (now ?? timeNow()).difference(at);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24 && dayOf(at) == dayOf(now ?? timeNow())) return '${diff.inHours} h ago';
  return friendlyDay(dayOf(at), now: now);
}

enum Repeat {
  weekly('Every week'),
  fortnightly('Every 2 weeks'),
  monthly('Every month'),
  yearly('Every year');

  const Repeat(this.label);
  final String label;

  static Repeat? parse(Object? v) => values.where((r) => r.name == v).firstOrNull;

  /// The nth time this repeats, counting [start] as 0. Always worked out from
  /// the start date, so a bill on the 31st goes back to the 31st after February.
  DateTime nth(DateTime start, int n) => switch (this) {
    Repeat.weekly => addDays(start, 7 * n),
    Repeat.fortnightly => addDays(start, 14 * n),
    Repeat.monthly => addMonths(start, n),
    Repeat.yearly => addMonths(start, 12 * n),
  };

  /// Every repeat after [after] up to and including [until].
  List<DateTime> due(DateTime start, {required DateTime after, required DateTime until}) {
    final out = <DateTime>[];
    for (var n = 1; n < 1000; n++) {
      final d = nth(start, n);
      if (d.isAfter(until)) break;
      if (d.isAfter(after)) out.add(d);
    }
    return out;
  }

  DateTime next(DateTime start, DateTime from) {
    for (var n = 0; n < 5000; n++) {
      final d = nth(start, n);
      if (!d.isBefore(from)) return d;
    }
    return start;
  }
}
