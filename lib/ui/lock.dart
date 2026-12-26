import 'dart:async';

import 'package:flutter/services.dart';

import '../app/state.dart';
import '../services/biometrics.dart';
import '../services/page.dart';
import '../services/pin.dart';
import 'kit.dart';

/// Asks for the PIN or fingerprint over whatever is on screen.
Future<bool> unlock(BuildContext context, WidgetRef ref) async {
  if (ref.read(unlockedProvider)) return true;
  return await grow<bool>(
        context,
        (ctx) => Dialog.fullscreen(
          child: LockScreen(onOpen: () => Navigator.pop(ctx, true), onClose: () => Navigator.pop(ctx, false)),
        ),
      ) ??
      false;
}

/// Hides the whole app until it's unlocked, and covers it while it's in the
/// background so nothing shows in the list of recent apps.
class AppLock extends ConsumerStatefulWidget {
  const AppLock({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLock> createState() => _AppLockState();
}

class _AppLockState extends ConsumerState<AppLock> {
  static const _grace = Duration(seconds: 30);
  static const _channel = MethodChannel('splitlr/window');

  late final AppLifecycleListener _life;
  DateTime? _awaySince;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _hideFromRecents(ref.read(settingsProvider).lock);
    _life = AppLifecycleListener(
      onInactive: () => setState(() => _covered = true),
      onHide: () => _awaySince ??= DateTime.now(),
      onResume: () {
        final away = _awaySince;
        _awaySince = null;
        if (away != null && DateTime.now().difference(away) > _grace) {
          ref.read(unlockedProvider.notifier).set(false);
        }
        setState(() => _covered = false);
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(settingsProvider.select((s) => s.lock));
    final signedIn = ref.watch(sessionProvider) != null;
    final open = ref.watch(unlockedProvider);
    ref.listen(settingsProvider.select((s) => s.lock), (_, next) => _hideFromRecents(next));

    final locked = signedIn && scope == LockScope.wholeApp && !open;
    final covered = _covered && signedIn && scope != LockScope.off;
    return Stack(
      children: [
        ExcludeFocus(
          excluding: locked,
          child: ExcludeSemantics(excluding: locked, child: widget.child),
        ),
        if (locked)
          Positioned.fill(
            // Its own navigator, so dialogs and tooltips work above the app.
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const Scaffold(body: LockScreen())),
            ),
          ),
        if (covered)
          Positioned.fill(
            child: ColoredBox(
              color: context.c.canvas,
              child: const Center(child: Mark(size: 56)),
            ),
          ),
      ],
    );
  }

  static void _hideFromRecents(LockScope scope) {
    unawaited(_channel.invokeMethod<void>('hideFromRecents', scope != LockScope.off).catchError((Object _) {}));
  }
}

/// Stands in front of the private pages when only those are locked. What was half written
/// there is still there afterwards.
class PrivateGate extends ConsumerStatefulWidget {
  const PrivateGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<PrivateGate> createState() => _PrivateGateState();
}

class _PrivateGateState extends ConsumerState<PrivateGate> {
  /// Nothing is even built before it was open once.
  bool _seen = false;

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(privateLockedProvider);
    // A sheet or a menu of the page would stay on top of the lock.
    ref.listen(privateLockedProvider, (_, now) {
      if (now) ModalWatcher.closeAll();
    });
    _seen = _seen || !locked;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_seen)
          Offstage(
            key: const ValueKey('page'),
            offstage: locked,
            child: TickerMode(
              enabled: !locked,
              child: ExcludeFocus(excluding: locked, child: widget.child),
            ),
          ),
        if (locked) Scaffold(body: LockScreen(onClose: context.canPop() ? () => goBack(context) : null)),
      ],
    );
  }
}

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key, this.onOpen, this.onClose});
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  late final _pin = Pin(ref.read(prefsProvider));
  String _typed = '';
  String? _problem;
  int _misses = 0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (ref.read(settingsProvider).biometrics) {
      // Not over the opening, where nobody can see yet what it's for.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await front.opened;
        if (mounted) await _finger();
      });
    }
    if (_pin.wait > Duration.zero) _countDown();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _open() {
    ref.read(unlockedProvider.notifier).set(true);
    widget.onOpen?.call();
  }

  Future<void> _finger() async {
    if (await Biometrics.ask('Unlock Splitlr') && mounted) _open();
  }

  Future<void> _digit(String d) async {
    if (_typed.length >= Pin.length || _pin.wait > Duration.zero) return;
    setState(() {
      _typed += d;
      _problem = null;
    });
    if (_typed.length < Pin.length) return;
    final typed = _typed;
    // Let the last dot fill in before the check, which takes a moment.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final ok = await _pin.check(typed);
    if (!mounted) return;
    if (ok) return _open();
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      _typed = '';
      _misses++;
      _problem = 'Wrong PIN';
    });
    if (_pin.wait > Duration.zero) _countDown();
  }

  void _countDown() {
    void show() {
      final left = _pin.wait;
      if (left == Duration.zero) {
        _tick?.cancel();
        setState(() => _problem = null);
      } else {
        setState(() => _problem = 'Wait ${left.inSeconds + 1} seconds');
      }
    }

    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => show());
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? show() : null);
  }

  Future<void> _forgot() async {
    final me = ref.read(meProvider);
    if (me.guest) {
      return grow<void>(
        context,
        (ctx) => AlertDialog(
          title: const Text('Forgot your PIN?'),
          content: const Text(
            "The only way in is to clear the app's storage in your phone's settings. "
            'That erases everything saved on this phone.',
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
        ),
      );
    }
    if (!await confirm(
      context,
      title: 'Forgot your PIN?',
      text: 'Sign in with Google to turn the lock off',
      action: 'Sign in',
    )) {
      return;
    }
    attempt(() async {
      final again = await ref.read(cloudProvider)!.signIn();
      if (again == null) return;
      if (again.uid != me.uid) {
        toast('Sign in as ${me.email ?? me.name}');
        return;
      }
      await _pin.clear();
      await ref.read(settingsProvider.notifier).change((s) => s.copyWith(lock: LockScope.off, biometrics: false));
      _open();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SafeArea(
      child: Stack(
        children: [
          if (widget.onClose != null)
            Positioned(
              left: 4,
              top: 4,
              child: IconButton(icon: const Icon(LucideIcons.x), tooltip: 'Close', onPressed: widget.onClose),
            ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Semantics(header: true, label: 'Enter your PIN', child: const Mark(size: 44)),
                  const SizedBox(height: 24),
                  Shake(turn: _misses, child: PinDots(_typed.length)),
                  SizedBox(
                    height: 44,
                    child: Center(
                      child: Text(_problem ?? '', style: Type.smallStrong.copyWith(color: c.orange)),
                    ),
                  ),
                  PinPad(
                    onDigit: _digit,
                    onBack: () => setState(() => _typed = _typed.isEmpty ? '' : _typed.substring(0, _typed.length - 1)),
                    onFinger: ref.watch(settingsProvider).biometrics ? _finger : null,
                  ),
                  const SizedBox(height: 14),
                  TextButton(onPressed: _forgot, child: const Text('Forgot PIN?')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PinDots extends StatelessWidget {
  const PinDots(this.filled, {super.key});
  final int filled;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$filled of ${Pin.length} digits entered',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < Pin.length; i++)
          Container(
            width: 16,
            height: 16,
            margin: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? context.c.ink : null,
              border: Border.all(color: i < filled ? context.c.ink : context.c.faint, width: 1.6),
            ),
          ),
      ],
    ),
  );
}

/// Large number keys. A real keyboard works too.
class PinPad extends StatelessWidget {
  const PinPad({super.key, required this.onDigit, required this.onBack, this.onFinger});
  final ValueChanged<String> onDigit;
  final VoidCallback onBack;
  final VoidCallback? onFinger;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget key(Widget child, VoidCallback? onTap, String label) => Padding(
      padding: const EdgeInsets.all(6),
      child: SizedBox.square(
        dimension: 72,
        child: onTap == null
            ? null
            : Said(
                label: label,
                onTap: onTap,
                child: Material(
                  color: c.surface,
                  shape: CircleBorder(side: BorderSide(color: c.line)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    child: Center(child: child),
                  ),
                ),
              ),
      ),
    );
    Widget digit(String d) => key(Text(d, style: Type.title), () => onDigit(d), d);

    return Focus(
      autofocus: true,
      onKeyEvent: (_, e) {
        if (e is! KeyDownEvent) return KeyEventResult.ignored;
        if (e.logicalKey == LogicalKeyboardKey.backspace) {
          onBack();
          return KeyEventResult.handled;
        }
        final ch = e.character;
        if (ch == null || !RegExp(r'^\d$').hasMatch(ch)) return KeyEventResult.ignored;
        onDigit(ch);
        return KeyEventResult.handled;
      },
      child: Column(
        children: [
          for (final row in ['123', '456', '789'])
            Row(mainAxisSize: MainAxisSize.min, children: [for (final d in row.split('')) digit(d)]),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              key(const Icon(LucideIcons.fingerprint, size: 28), onFinger, 'Use fingerprint'),
              digit('0'),
              key(const Icon(LucideIcons.delete, size: 24), onBack, 'Delete last digit'),
            ],
          ),
        ],
      ),
    );
  }
}

/// Chooses a new PIN, typed twice. True once it's saved.
Future<bool> setPin(BuildContext context, WidgetRef ref) async {
  final pin = await showSheet<String>(context, (_) => const _NewPin());
  if (pin == null) return false;
  await Pin(ref.read(prefsProvider)).set(pin);
  ref.read(unlockedProvider.notifier).set(true);
  return true;
}

class _NewPin extends StatefulWidget {
  const _NewPin();
  @override
  State<_NewPin> createState() => _NewPinState();
}

class _NewPinState extends State<_NewPin> {
  String? _first;
  String _typed = '';
  bool _differs = false;

  void _digit(String d) {
    if (_typed.length >= Pin.length) return;
    setState(() {
      _typed += d;
      _differs = false;
    });
    if (_typed.length < Pin.length) return;
    if (_first == null) {
      Future<void>.delayed(const Duration(milliseconds: 140), () {
        if (!mounted) return;
        setState(() {
          _first = _typed;
          _typed = '';
        });
      });
    } else if (_first == _typed) {
      Navigator.pop(context, _typed);
    } else {
      setState(() {
        _first = null;
        _typed = '';
        _differs = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    title: _first == null ? 'Choose a PIN' : 'Once more',
    children: [
      const SizedBox(height: 10),
      Center(child: PinDots(_typed.length)),
      SizedBox(
        height: 40,
        child: Center(
          child: Text(
            _differs ? "Those didn't match. Start again." : '',
            style: Type.smallStrong.copyWith(color: context.c.orange),
          ),
        ),
      ),
      Center(
        child: PinPad(
          onDigit: _digit,
          onBack: () => setState(() => _typed = _typed.isEmpty ? '' : _typed.substring(0, _typed.length - 1)),
        ),
      ),
    ],
  );
}
