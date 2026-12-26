import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/books.dart';

abstract final class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static String? _scheduled;

  /// Called with a page to open when a reminder is tapped.
  static void Function(String path)? onOpen;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Returns the page to open if tapping a reminder is what started the app.
  static Future<String?> start() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
        onDidReceiveNotificationResponse: (r) {
          if (r.payload case final path?) onOpen?.call(path);
        },
      );
      // Friends' notifications arrive here even when the app isn't running, so
      // it has to exist beforehand.
      await _android?.createNotificationChannel(
        const AndroidNotificationChannel(
          'friends',
          'Friends',
          description: 'When someone changes a group you share',
          importance: Importance.high,
        ),
      );
      _ready = true;
      final from = await _plugin.getNotificationAppLaunchDetails();
      return (from?.didNotificationLaunchApp ?? false) ? from?.notificationResponse?.payload : null;
    } on Object {
      return null; // The app works without reminders.
    }
  }

  /// Asks Android for permission to show notifications, if it hasn't been given.
  static Future<bool> ask() async {
    try {
      return await _android?.requestNotificationsPermission() ?? false;
    } on Object {
      return false;
    }
  }

  static Future<void> replaceAll(List<Reminder> plan) async {
    if (!_ready) return;
    final key = plan.map((r) => '${r.at}|${r.title}|${r.body}').join('\n');
    if (key == _scheduled) return;
    _scheduled = key;
    await _plugin.cancelAllPendingNotifications();
    for (final (i, r) in plan.indexed) {
      await _plugin.zonedSchedule(
        id: i + 1,
        title: r.title,
        body: r.body,
        payload: r.path,
        // An exact moment, so it doesn't matter which time zone it's written in.
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'due',
            'Due dates',
            channelDescription: 'Personal debts that are due soon or late',
            importance: Importance.high,
            priority: Priority.high,
            // Android hides the contents while the phone is locked.
            visibility: NotificationVisibility.private,
            category: AndroidNotificationCategory.reminder,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
