import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';
import '../core/problem.dart';
import '../data/doc_store.dart';
import '../data/firestore_store.dart';
import '../data/models.dart';

class SignInProblem implements Problem {
  const SignInProblem(this.message);
  @override
  final String message;
  @override
  String toString() => message;
}

/// What to say when Google's window on a phone brings no account back.
///
/// Google also says "cancelled" when it turns the app itself away, so even then
/// there are a few words. Otherwise someone picks their account and sees nothing.
String googleTrouble(GoogleSignInException e) {
  final said = (e.description ?? '').toLowerCase();
  bool has(String words) => said.contains(words);
  if (has('reauth') || has('developer console')) {
    return "Google doesn't know this copy of the app yet. Add its SHA-1 in Firebase.";
  }
  if (has('network')) return _offline;
  return switch (e.code) {
    GoogleSignInExceptionCode.canceled => 'Not signed in',
    GoogleSignInExceptionCode.clientConfigurationError =>
      "Google sign-in isn't set up yet. The web client ID is missing.",
    GoogleSignInExceptionCode.providerConfigurationError =>
      'Signing in needs Google Play services, up to date, on this phone.',
    _ when has('no credential') => 'Google found no account on this phone. Add one in its settings first.',
    _ => "Google sign-in didn't work. Try again.",
  };
}

const _offline = "You're offline. Connect to the internet to sign in.";

/// Everything that talks to Firebase accounts. Null in the app when it was
/// built without a Firebase project.
abstract interface class Cloud {
  Me? get current;

  /// Returns null if the person closed the Google window on the website.
  Future<Me?> signIn();

  DocStore storeFor(String uid);

  /// True once everything written on this device has reached the server.
  Future<bool> allSynced({Duration wait});

  /// Signs out and removes this account's data from the device.
  Future<void> signOut();

  /// Proves who is calling, for the notification service.
  Future<String?> idToken();
}

class FirebaseCloud implements Cloud {
  FirebaseCloud._(this._prefs);

  final SharedPreferences _prefs;
  bool _googleReady = false;

  static Future<FirebaseCloud> start(SharedPreferences prefs) async {
    await Firebase.initializeApp(options: AppConfig.firebase);
    final db = FirebaseFirestore.instance;
    db.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      webPersistentTabManager: WebPersistentMultipleTabManager(),
    );
    if (AppConfig.emulatorHost.isNotEmpty) {
      db.useFirestoreEmulator(AppConfig.emulatorHost, 8080, automaticHostMapping: false);
      await FirebaseAuth.instance.useAuthEmulator(AppConfig.emulatorHost, 9099, automaticHostMapping: false);
    }
    // Waits for the saved sign-in to be read back.
    await FirebaseAuth.instance.authStateChanges().first;
    return FirebaseCloud._(prefs);
  }

  static Me? _me(User? u) => u == null
      ? null
      : Me(
          uid: u.uid,
          name: (u.displayName ?? '').trim().isEmpty ? (u.email ?? 'You').split('@').first : u.displayName!.trim(),
          email: u.email,
          photoUrl: u.photoURL,
        );

  @override
  Me? get current => _me(FirebaseAuth.instance.currentUser);

  @override
  Future<Me?> signIn() async {
    final auth = FirebaseAuth.instance;
    try {
      if (AppConfig.testMode && AppConfig.emulatorHost.isNotEmpty) {
        return _me((await auth.signInWithCredential(_testCredential())).user);
      }
      if (kIsWeb) {
        final google = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
        return _me((await auth.signInWithPopup(google)).user);
      }
      if (!_googleReady) {
        await GoogleSignInPlatform.instance.init(InitParameters(serverClientId: AppConfig.googleClientId));
        _googleReady = true;
      }
      final account = await GoogleSignInPlatform.instance.authenticate(const AuthenticateParameters());
      final credential = GoogleAuthProvider.credential(idToken: account.authenticationTokens.idToken);
      return _me((await auth.signInWithCredential(credential)).user);
    } on GoogleSignInException catch (e) {
      throw SignInProblem(googleTrouble(e));
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'popup-closed-by-user' || 'cancelled-popup-request' || 'web-context-canceled':
          return null;
        case 'popup-blocked':
          throw const SignInProblem('The browser blocked the Google window. Allow pop-ups and try again.');
        case 'network-request-failed':
          throw const SignInProblem(_offline);
        case 'unauthorized-domain':
          throw const SignInProblem(
            "This web address isn't allowed to sign in yet. Add it in Firebase under Authentication, Settings.",
          );
        case 'operation-not-allowed':
          throw const SignInProblem('Turn on Google sign-in in Firebase under Authentication first.');
        default:
          throw SignInProblem("Sign-in didn't work (${e.code}). Try again.");
      }
    }
  }

  /// The auth emulator accepts a made-up Google token, so tests can sign in as
  /// different people without real accounts.
  AuthCredential _testCredential() {
    final who = _prefs.getString('testUser') ?? 'asha';
    return GoogleAuthProvider.credential(
      idToken: jsonEncode({
        'sub': 'google-$who',
        'email': '$who@example.com',
        'email_verified': true,
        'name': '${who[0].toUpperCase()}${who.substring(1)}',
        'picture': ?_prefs.getString('testPicture'),
      }),
    );
  }

  @override
  DocStore storeFor(String uid) => FirestoreStore(FirebaseFirestore.instance, _PrefMarks(_prefs), uid);

  @override
  Future<bool> allSynced({Duration wait = const Duration(seconds: 6)}) async {
    try {
      await FirebaseFirestore.instance.waitForPendingWrites().timeout(wait);
      return true;
    } on Object catch (_) {
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    await _PrefMarks(_prefs).clear();
    await FirebaseAuth.instance.signOut();
    if (!kIsWeb && _googleReady) await GoogleSignInPlatform.instance.signOut(const SignOutParams());
    try {
      await FirebaseFirestore.instance.terminate();
      await FirebaseFirestore.instance.clearPersistence();
    } on FirebaseException catch (_) {
      // Another browser tab still has the data open. It clears when that closes.
    }
  }

  @override
  Future<String?> idToken() async {
    try {
      return await FirebaseAuth.instance.currentUser?.getIdToken();
    } on FirebaseAuthException catch (_) {
      return null;
    }
  }
}

class _PrefMarks implements SyncMarks {
  _PrefMarks(this._prefs);
  final SharedPreferences _prefs;

  @override
  bool has(String key) => _prefs.getBool('synced:$key') ?? false;

  @override
  void add(String key) => unawaited(_prefs.setBool('synced:$key', true));

  Future<void> clear() async {
    for (final k in _prefs.getKeys().where((k) => k.startsWith('synced:')).toList()) {
      await _prefs.remove(k);
    }
  }
}
