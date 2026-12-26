import '../data/books.dart';

/// Browsers can't show a reminder while the page is closed, so the Android app
/// does this job.
abstract final class Reminders {
  static void Function(String path)? onOpen;

  static Future<String?> start() async => null;
  static Future<bool> ask() async => false;
  static Future<void> replaceAll(List<Reminder> plan) async {}
}
