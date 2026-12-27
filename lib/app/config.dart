import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Settings baked in when the app is built, from `splitlr.config.json`.
///
/// None of these are secrets: they identify the Firebase project, and the
/// security rules decide who can read what. With no config file the app still
/// works, keeping everything on the device.
abstract final class AppConfig {
  /// The same as in pubspec.yaml.
  static const version = '1.6.2';

  static const _project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _sender = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _webKey = String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const _webApp = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const _androidKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
  static const _androidApp = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');

  /// OAuth client of type "Web application", used by Google sign-in.
  static const googleClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  /// Address of the Cloudflare Worker that notifies friends. Optional.
  static const pushUrl = String.fromEnvironment('PUSH_URL');

  /// Set only by the automated tests.
  static const emulatorHost = String.fromEnvironment('EMULATOR_HOST');
  static const testMode = bool.fromEnvironment('TEST_MODE');

  /// A copy to look around in. Offers sample data and says what's switched off.
  static const preview = bool.fromEnvironment('PREVIEW');

  static const _origin = String.fromEnvironment('WEB_ORIGIN');

  /// Where the web app lives, used for invite links.
  static String get webOrigin {
    if (_origin.isNotEmpty) return _origin;
    if (kIsWeb) return Uri.base.origin;
    return 'https://$_project.web.app';
  }

  static bool get hasFirebase => _project.isNotEmpty && (kIsWeb ? _webKey : _androidKey).isNotEmpty;

  static FirebaseOptions get firebase => FirebaseOptions(
    apiKey: kIsWeb ? _webKey : _androidKey,
    appId: kIsWeb ? _webApp : _androidApp,
    messagingSenderId: _sender,
    projectId: _project,
    authDomain: '$_project.firebaseapp.com',
  );
}
