import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';
import '../core/ids.dart';
import '../data/doc_store.dart';
import 'cloud.dart';

/// Notifications between friends, passed on by the small free service in the
/// `push` folder. It only ever hears about shared groups: private debts never
/// go through here.
abstract final class Push {
  /// Set when the app was built with the address of the service.
  static bool get available => AppConfig.pushUrl.isNotEmpty;

  /// Browsers send but don't receive.
  static bool get canReceive => available && !kIsWeb;

  static StreamSubscription<String>? _registered;

  static String _device(SharedPreferences prefs) {
    final known = prefs.getString('device');
    if (known != null) return known;
    final id = newId();
    unawaited(prefs.setString('device', id));
    return id;
  }

  /// Registers this phone. Returns false if notifications aren't allowed.
  static Future<bool> turnOn(DocStore store, String uid, SharedPreferences prefs) async {
    final fcm = FirebaseMessaging.instance;
    final answer = await fcm.requestPermission();
    if (answer.authorizationStatus == AuthorizationStatus.denied) return false;
    await _registered?.cancel();
    _registered = fcm.onRegistered.listen(
      (id) => store.commit([
        SetDoc('users/$uid/devices/${_device(prefs)}', {'uid': uid, 'fid': id, 'updatedAt': const ServerNow()}),
      ]),
    );
    await fcm.register();
    return true;
  }

  static Future<void> turnOff(DocStore store, String uid, SharedPreferences prefs) async {
    await _registered?.cancel();
    _registered = null;
    await store.commit([DeleteDoc('users/$uid/devices/${_device(prefs)}')]);
    await FirebaseMessaging.instance.unregister();
  }

  /// Opens the right page when a notification is tapped.
  static Future<void> listen(void Function(String path) open) async {
    void go(RemoteMessage? m) {
      if (m?.data['path'] case final String path) open(path);
    }

    FirebaseMessaging.onMessageOpenedApp.listen(go);
    go(await FirebaseMessaging.instance.getInitialMessage());
  }

  /// Tells the service about a change once it has reached the server, or with
  /// no [activityId], that you've asked to join.
  static Future<void> announce(Cloud cloud, String groupId, {String? activityId}) =>
      _post(cloud, {'group': groupId, 'activity': ?activityId, if (activityId == null) 'asking': true});

  /// Tells the phone of someone who waits at your number that you're here.
  static Future<void> hello(Cloud cloud, String uid) => _post(cloud, {'hello': uid});

  static Future<void> _post(Cloud cloud, Map<String, Object> what) async {
    try {
      if (!await cloud.allSynced(wait: const Duration(minutes: 10))) return;
      final token = await cloud.idToken();
      if (token == null) return;
      await http.post(
        Uri.parse(AppConfig.pushUrl),
        headers: {'authorization': 'Bearer $token', 'content-type': 'application/json'},
        body: jsonEncode(what),
      );
    } on Object {
      // Only the notification is lost. The change itself is saved.
    }
  }
}
