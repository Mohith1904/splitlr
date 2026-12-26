import 'dart:math' as math;

import '../app/config.dart';
import '../app/state.dart';
import '../dev/demo.dart';
import 'kit.dart';
import 'seat.dart';

/// Where to go from here: first to your number, if it isn't known yet.
String afterSignIn(Session session, String? next) => !session.asksNumber
    ? next ?? '/'
    : next == null
    ? '/number'
    : '/number?next=${Uri.encodeQueryComponent(next)}';

/// First screen: sign in, or start using the app straight away.
class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key, this.next});

  /// Where to go afterwards, for people arriving from an invite link.
  final String? next;

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _go() => context.go(afterSignIn(ref.read(sessionProvider.notifier), widget.next));

  Future<void> _signIn() async {
    if (await ref.read(sessionProvider.notifier).signIn() && mounted) _go();
  }

  Future<void> _guest() async {
    await ref.read(sessionProvider.notifier).continueAsGuest(_name.text);
    if (mounted) _go();
  }

  Future<void> _sample() async {
    await seedDemo(ref.read(localStoreProvider), ref.read(prefsProvider), more: true);
    ref.invalidate(sessionProvider);
    if (mounted) _go();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hasCloud = ref.watch(cloudProvider) != null, wide = context.wide;
    final invited = widget.next?.startsWith('/join/') ?? false;

    Widget point(String picture, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          BillPic.of(picture, size: 40),
          const SizedBox(width: 14),
          Expanded(child: Text(text, style: Type.strong)),
        ],
      ),
    );

    return FrontPage(
      children: [
        Text(
          invited ? "You're invited to a group" : 'Everyone pays their slice',
          style: Type.headline.copyWith(fontSize: wide ? 42 : 34, height: 1.12),
        ),
        const SizedBox(height: 10),
        Text(
          invited ? 'Sign in to see it' : 'Split bills and see who owes what',
          style: Type.body.copyWith(color: c.muted),
        ),
        const SizedBox(height: 24),
        if (!invited) ...[
          point('dinner', 'Split anything'),
          point('lock', 'Debts only you see'),
          point('trip', 'Works offline'),
          const SizedBox(height: 12),
        ],
        if (hasCloud) ...[
          BusyButton(label: 'Continue with Google', onPressed: _signIn),
          if (!invited) ...[
            const SizedBox(height: 10),
            BusyButton(label: 'Use without an account', outlined: true, onPressed: _guest),
            const SizedBox(height: 10),
            Text('Stays on this device until you sign in', style: Type.small.copyWith(color: c.muted)),
          ],
        ] else ...[
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.givenName],
            decoration: const InputDecoration(labelText: 'Your name'),
            onSubmitted: (_) => _guest(),
          ),
          const SizedBox(height: 12),
          BusyButton(label: 'Start', onPressed: _guest),
          if (AppConfig.preview) ...[
            const SizedBox(height: 10),
            BusyButton(label: 'See an example', outlined: true, onPressed: _sample),
          ],
          const SizedBox(height: 10),
          Text('Saved on this device only', style: Type.small.copyWith(color: c.muted)),
        ],
      ],
    );
  }
}

/// A page before the app itself: friends around their stone, and what there is to do.
class FrontPage extends StatelessWidget {
  const FrontPage({super.key, required this.children});

  /// Below the name of the app.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final wide = context.wide;
    final scene = ClipRRect(
      borderRadius: BorderRadius.circular(34),
      child: ColoredBox(
        color: SeatScene.wall,
        child: LayoutBuilder(
          builder: (context, box) {
            // Fills the space and keeps the friends in view. A phone's is small, so
            // there it comes closer.
            final near = box.maxHeight < 400;
            final high = math.max(box.maxHeight * (near ? 1.72 : 1.06), box.maxWidth / SeatScene.shape);
            final across = high * SeatScene.shape;
            return OverflowBox(
              maxWidth: across,
              maxHeight: high,
              alignment: near ? const Alignment(0.05, -0.86) : const Alignment(-0.1, -0.35),
              child: SeatScene(guests: seatGuests(me: 11)),
            );
          },
        ),
      ),
    );
    final form = Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(wide ? 24 : 20, wide ? 32 : 12, wide ? 24 : 20, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!wide) ...[SizedBox(height: 220, child: scene), const SizedBox(height: 20)],
              const Align(alignment: Alignment.centerLeft, child: Wordmark()),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Expanded(flex: 5, child: form),
                  Expanded(
                    flex: 6,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 20, 20, 20),
                      child: SizedBox.expand(child: scene),
                    ),
                  ),
                ],
              )
            : form,
      ),
    );
  }
}
