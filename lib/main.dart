import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/config.dart';
import 'app/router.dart';
import 'app/state.dart';
import 'data/models.dart' show Me;
import 'data/local_store.dart';
import 'data/open_db_io.dart' if (dart.library.js_interop) 'data/open_db_web.dart';
import 'dev/demo.dart';
import 'services/cloud.dart';
import 'services/page.dart';
import 'services/push.dart';
import 'services/reminders.dart';
import 'services/start_times.dart';
import 'ui/focus_ring.dart';
import 'ui/kit.dart' show messengerKey;
import 'ui/lettering.dart';
import 'ui/lock.dart';
import 'ui/motion.dart';
import 'ui/own_pictures.dart';
import 'ui/phone_start.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  StartTimes.note('App runs');
  usePathUrlStrategy();
  // Draws behind the phone's bars on Android 10 to 14 too. Newer ones always do.
  if (!kIsWeb) unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  // Lets the browser tests find buttons and fields by name.
  if (AppConfig.testMode) SemanticsBinding.instance.ensureSemantics();

  LicenseRegistry.addLicense(() async* {
    for (final (what, file) in const [
      ('Eczar, Hanken Grotesk, Archivo and Noto Sans', 'assets/fonts/OFL.txt'),
      ('Lucide icons', 'assets/fonts/LUCIDE.txt'),
      ('Fluent Emoji by Microsoft', 'assets/art/bills/LICENSE.txt'),
      ('Group photos', 'assets/art/covers/SOURCES.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([what], await rootBundle.loadString(file));
    }
  });

  if (kIsWeb) return runApp((await _load()).$1);
  runApp(PhoneStart(load: _load, film: _opening, mayFill: () async => mayFill(await filmSeen(), DateTime.now())));
}

/// What the phone app opens with. Nothing moves for people who asked for less movement or
/// turned it off, nor on links to one place in the app, such as invites.
Future<Film?> _opening() async {
  final phone = WidgetsBinding.instance.platformDispatcher, wishes = phone.accessibilityFeatures;
  if (wishes.disableAnimations || wishes.accessibleNavigation) return null;
  if (phone.defaultRouteName != Navigator.defaultRouteName) return null;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('opening') == false) return null;
  final isIn = prefs.containsKey('account') || prefs.containsKey('guestName');
  return filmNow(seen: await filmSeen(), isIn: isIn, now: DateTime.now());
}

/// Gets everything the app needs, and puts it together. Also tells whether it goes to one
/// place right away, because a reminder was tapped.
Future<(Widget, bool)> _load() async {
  final letters = Lettering.load(wide: _isWide);
  final prefs = await SharedPreferences.getInstance();
  HomePictures.fetch(prefs);
  // None of these needs another, so nobody waits for them one by one.
  final (local, cloud, openFirst, _) = await (
    openLocalDatabase().then(LocalStore.new),
    _signIn(prefs),
    Reminders.start(),
    letters,
  ).wait;

  if (AppConfig.testMode && Uri.base.queryParameters.containsKey('demo')) {
    await seedDemo(local, prefs);
  }
  if (AppConfig.preview) await seedRates(prefs);

  return (
    ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        localStoreProvider.overrideWithValue(local),
        cloudProvider.overrideWithValue(cloud),
      ],
      child: SplitlrApp(openFirst: openFirst),
    ),
    openFirst != null,
  );
}

/// Whether this window gets the website's layout, before there is a page to ask.
bool get _isWide {
  final window = WidgetsBinding.instance.platformDispatcher.implicitView;
  return window != null && window.physicalSize.width / window.devicePixelRatio >= siteFrom;
}

Future<Cloud?> _signIn(SharedPreferences prefs) async {
  if (!AppConfig.hasFirebase) return null;
  final cloud = await FirebaseCloud.start(prefs);
  if (cloud.current != null) StartTimes.note('Sign-in checked');
  return cloud;
}

class SplitlrApp extends ConsumerStatefulWidget {
  const SplitlrApp({super.key, this.openFirst});

  /// Set when tapping a reminder started the app.
  final String? openFirst;

  @override
  ConsumerState<SplitlrApp> createState() => _SplitlrAppState();
}

class _SplitlrAppState extends ConsumerState<SplitlrApp> {
  late final _session = ValueNotifier(ref.read(sessionProvider));
  late final _router = buildRouter(_session, () => ref.read(sessionProvider.notifier));
  late final _life = AppLifecycleListener(onResume: () => ref.read(dayProvider.notifier).look());

  @override
  void initState() {
    super.initState();
    _life;
    _note(_session.value);
    ref.listenManual(loadingProvider, fireImmediately: true, (_, busy) {
      if (!busy) StartTimes.note('Bills there');
    });
    // On wide windows Home does this itself, see lib/ui/home_opening.dart.
    if (front.up && !(kIsWeb && _isWide)) {
      front.hold();
      unawaited(_show());
    }
    void open(String path) => _router.push(path);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Reminders.onOpen = open;
      if (widget.openFirst case final path?) open(path);
      if (Push.canReceive && ref.read(cloudProvider) != null) {
        unawaited(Push.listen(open).catchError((Object _) {}));
        // The phone's address for notifications can change, so renew it.
        final me = ref.read(sessionProvider);
        if (me != null && !me.guest && ref.read(settingsProvider).push) {
          unawaited(
            Push.turnOn(ref.read(storeProvider), me.uid, ref.read(prefsProvider)).catchError((Object _) => false),
          );
        }
      }
    });
  }

  /// Opens the page in front once there's something to see behind it. It never waits long.
  Future<void> _show() async {
    try {
      final loaded = Completer<void>();
      final busy = ref.listenManual(loadingProvider, fireImmediately: true, (_, busy) {
        if (!busy && !loaded.isCompleted) loaded.complete();
      });
      await loaded.future.timeout(const Duration(seconds: 3), onTimeout: () {});
      busy.close();
      // And its pictures, so that faces don't turn up one by one.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final pictures = ownPictures(context);
      HomePictures.remember(ref.read(prefsProvider), pictures.names);
      await pictures.there.timeout(const Duration(seconds: 3), onTimeout: () {});
      StartTimes.note('Pictures there');
    } finally {
      // Whatever goes wrong here must not keep anybody out.
      await front.open();
      StartTimes.note('Home opens');
    }
  }

  /// People with an account hardly ever see all of the opening film. That's decided before
  /// the app runs, so this has to be there already.
  void _note(Me? me) {
    final prefs = ref.read(prefsProvider);
    unawaited(me == null || me.guest ? prefs.remove('account') : prefs.setBool('account', true));
  }

  @override
  void dispose() {
    _life.dispose();
    _router.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, next) {
      _session.value = next;
      _note(next);
    });
    final wide = context.wide;
    if (Type.wide != wide && !Lettering.has(wide: wide)) {
      // Keeps the lettering it has until the other one is there.
      unawaited(Lettering.load(wide: wide).then((_) => mounted ? setState(() {}) : null));
    } else if (Type.wide != wide) {
      // Phones and the website are set in different fonts. Resizing a browser
      // past the point where they change has to reach every word on the page.
      Type.wide = wide;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        void refresh(Element e) {
          e
            ..markNeedsBuild()
            ..visitChildren(refresh);
        }

        if (mounted) this.context.visitChildElements(refresh);
      });
    }
    final look = ref.watch(settingsProvider.select((s) => s.look));
    return MaterialApp.router(
      title: 'Splitlr',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: switch (look) {
        Look.system => ThemeMode.system,
        Look.light => ThemeMode.light,
        Look.dark => ThemeMode.dark,
      },
      routerConfig: _router,
      builder: (context, child) => AnnotatedRegion(
        value: barsFor(Theme.of(context).brightness),
        child: ColoredBox(
          color: context.c.canvas,
          child: FocusRing(
            child: PressWatcher(child: AppLock(child: child ?? const SizedBox.shrink())),
          ),
        ),
      ),
    );
  }
}
