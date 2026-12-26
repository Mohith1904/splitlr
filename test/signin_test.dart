import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/data/doc_store.dart' show DocStore;
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/main.dart';
import 'package:splitlr/services/cloud.dart';
import 'package:splitlr/ui/kit.dart' show toast;

import 'app.dart';

/// An account service that answers a sign-in the way it's told to.
class FakeCloud implements Cloud {
  FakeCloud(this.answer, {this.current, this.store});
  final Future<Me?> Function() answer;
  final DocStore? store;

  @override
  final Me? current;
  @override
  Future<Me?> signIn() => answer();
  @override
  DocStore storeFor(String uid) => store!;
  @override
  Future<bool> allSynced({Duration wait = Duration.zero}) async => true;
  @override
  Future<void> signOut() async {}
  @override
  Future<String?> idToken() async => null;
}

void main() {
  setUpAll(loadFonts);

  Future<void> press(WidgetTester tester, Future<Me?> Function() answer) async {
    await openApp(tester, cloud: FakeCloud(answer));
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.tap(find.text('Sign in with Google'));
    await settle(tester);
  }

  testWidgets('says so when signing in does not work', (tester) async {
    await press(tester, () async => throw const SignInProblem('Google said no'));
    expect(find.text('Google said no'), findsOne);
    await closeApp(tester);
  });

  testWidgets('the website can tell who has an account before the app runs', (tester) async {
    Future<Object?> noted() async => (await SharedPreferences.getInstance()).get('account');
    Future<DocStore> empty(String name) async =>
        LocalStore((await tester.runAsync(() => newDatabaseFactoryMemory().openDatabase(name)))!);
    const asha = Me(uid: 'asha', name: 'Asha');

    // Without an account, then signing in, then out again.
    await openApp(tester, cloud: FakeCloud(() async => asha, store: await empty('a.db')));
    expect(await noted(), isNull);
    final app = ProviderScope.containerOf(tester.element(find.byType(SplitlrApp)));
    await tester.runAsync(app.read(sessionProvider.notifier).signIn);
    await settle(tester);
    expect(await noted(), isTrue);
    await tester.runAsync(app.read(sessionProvider.notifier).signOut);
    await settle(tester);
    expect(await noted(), isNull);
    await closeApp(tester);

    // Still signed in from last time, and signed out somewhere else.
    await openApp(
      tester,
      cloud: FakeCloud(() async => asha, current: asha, store: await empty('b.db')),
    );
    expect(await noted(), isTrue);
    await closeApp(tester);
    await openApp(tester, cloud: FakeCloud(() async => asha), settings: {'account': true});
    expect(await noted(), isNull);
    await closeApp(tester);
  });

  test('says what is wrong on a phone, even when Google calls it cancelled', () {
    String say(GoogleSignInExceptionCode code, [String? description]) =>
        googleTrouble(GoogleSignInException(code: code, description: description));
    const sha = "Google doesn't know this copy of the app yet. Add its SHA-1 in Firebase.";
    expect(say(.canceled, 'activity is cancelled by the user.'), 'Not signed in');
    expect(say(.canceled), 'Not signed in');
    expect(say(.canceled, '[16] Account reauth failed.'), sha);
    expect(say(.unknownError, '[28444] Developer console is not set up correctly.'), sha);
    expect(
      say(.providerConfigurationError, 'getCredentialAsync no provider dependencies found'),
      'Signing in needs Google Play services, up to date, on this phone.',
    );
    expect(
      say(.unknownError, 'No credential available: No credentials available'),
      'Google found no account on this phone. Add one in its settings first.',
    );
    expect(say(.unknownError, '7: NETWORK_ERROR'), "You're offline. Connect to the internet to sign in.");
    expect(say(.interrupted), "Google sign-in didn't work. Try again.");
  });

  for (final open in [false, true]) {
    testWidgets('a long message stays long enough to read${open ? ', over a sheet too' : ''}', (tester) async {
      await openApp(tester);
      if (open) {
        await tester.tap(find.byTooltip('Add'));
        await settle(tester);
      }
      const short = 'Link copied';
      const long = "This web address isn't allowed to sign in yet. Add it in Firebase under Authentication, Settings.";
      Future<bool> after(String text, double seconds) async {
        toast(text);
        await tester.pump();
        for (var t = 0.0; t < seconds; t += 0.1) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        return find.text(text).evaluate().isNotEmpty;
      }

      expect(await after(short, 2.5), isTrue);
      expect(await after(short, 5), isFalse);
      expect(await after(long, 6), isTrue);
      expect(await after(long, 9), isFalse);
      await closeApp(tester);
    });
  }
}
