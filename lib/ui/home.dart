import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../app/state.dart';
import '../core/money.dart';
import '../data/books.dart';
import '../data/models.dart';
import 'balances_tile.dart';
import 'covers.dart';
import 'entry_row.dart' show firstName;
import 'first_look.dart';
import 'friends.dart' show addFriend;
import 'group_bits.dart';
import 'home_opening.dart';
import 'kit.dart';
import 'number_page.dart';
import 'opening.dart';
import 'quick_add_sheet.dart';
import 'seat.dart';
import 'shell.dart';
import 'trip_row.dart';

/// What you owe and what you're owed, at a glance. Phones and the website have
/// the same things on it, laid out for their size.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      Scaffold(body: context.wide ? const HomeOpening(child: _WebHome()) : const _PhoneHome());
}

/// Opens the row of whoever was picked on the seat, or closes it again.
void _openGuest(WidgetRef ref, String key) {
  final now = ref.read(openPersonProvider);
  ref.read(homeKindProvider.notifier).show(Kind.all);
  ref.read(openPersonProvider.notifier).open(now == key ? null : key);
}

/// Nothing written down yet, and everything has loaded. There may be a group already.
final _isNewProvider = Provider<bool>(
  (ref) =>
      !ref.watch(loadingProvider) &&
      ref.watch(allLoansProvider).hasValue &&
      ref.watch(booksProvider).every((b) => b.entries.isEmpty) &&
      ref.watch(privateBooksProvider).isEmpty,
);

/// Nothing is open with anybody, so there's nothing to list. While personal debts are hidden
/// that can't be said, and their switch is needed to show them again.
final _isEvenProvider = Provider<bool>(
  (ref) =>
      !ref.watch(loadingProvider) &&
      !ref.watch(_isNewProvider) &&
      ref.watch(showPrivateProvider) &&
      Kind.values.every((k) {
        final s = ref.watch(standingsProvider(k));
        return s.isEmpty && s.missing.isEmpty;
      }),
);

// ---- phone -----------------------------------------------------------------

class _PhoneHome extends ConsumerWidget {
  const _PhoneHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final room = MediaQuery.paddingOf(context);
    final isNew = ref.watch(_isNewProvider), even = ref.watch(_isEvenProvider);
    final bills = ref.watch(latestBillsProvider(ref.watch(homeKindProvider))).take(4).toList();
    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final side = math.max(_PhonePicture._margin, (box.maxWidth - 560) / 2);
            return ListView(
              padding: EdgeInsets.fromLTRB(side, room.top + 10, side, room.bottom + 14),
              children: [
                const _PhonePicture(),
                for (final (g, r) in ref.watch(pendingRequestsProvider))
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: RequestCard(group: g, request: r),
                  ),
                const NumberNews(),
                if (isNew)
                  const _PhoneStart()
                else ...[
                  const Padding(padding: EdgeInsets.fromLTRB(12, 16, 12, 12), child: Headline()),
                  AnimatedSize(
                    duration: Motion.of(context, leaving: even),
                    curve: Motion.curve,
                    alignment: Alignment.topCenter,
                    child: _Goes(
                      gone: even,
                      child: Panel(
                        padding: const EdgeInsets.all(8),
                        child: Reveal(
                          loading: ref.watch(loadingProvider),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [KindSwitch(), SizedBox(height: 18), BalancesTile()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const _SignInNudge(),
                if (bills.isNotEmpty) ...[
                  const SectionTitle('Latest bills'),
                  Panel.rows([for (final (b, e) in bills) _BillRow(b, e)]),
                ],
              ],
            );
          },
        ),
        // Keeps the clock and battery readable once the page scrolls under them.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: room.top,
          child: ColoredBox(color: c.canvas.withValues(alpha: 0.94)),
        ),
      ],
    );
  }
}

class _PhonePicture extends ConsumerWidget {
  const _PhonePicture();

  /// From the picture's edge to the name, and from the edge of the phone to the picture.
  static const _inset = 9.0, _margin = 10.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Me me = ref.watch(meProvider);
    final name = ref.watch(profileProvider).value?.name ?? me.name;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = (w * 0.578).clamp(180.0, 300.0);
        final scale = h / 214;
        // As much page after the name as there is before it, measured at the middle of the name.
        const high = 58.0, middle = 23.0;
        final room = _inset + Wordmark.usualSize.width + _inset + _margin - (high / 2 - middle) * lean;
        return SizedBox(
          height: h,
          child: Stack(
            children: [
              Positioned.fill(
                child: CutPicture(
                  room: Size(room, high),
                  page: context.c.canvas,
                  child: ColoredBox(
                    color: SeatScene.wall,
                    child: Stack(
                      children: [
                        Positioned(
                          left: w / 2 - 307 * scale,
                          top: -8 * scale,
                          width: 640 * scale,
                          height: 640 * scale / SeatScene.shape,
                          child: SeatScene(
                            guests: ref.watch(seatGuestsProvider),
                            onOpen: (key) => _openGuest(ref, key),
                            seen: Rect.fromLTWH(307 * scale - w / 2, 8 * scale, w, h),
                            tagsBelow: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: _inset,
                top: 0,
                height: 2 * middle,
                child: Center(child: Wordmark()),
              ),
              Positioned(
                right: 10,
                top: 10,
                child: Tooltip(
                  message: 'Settings',
                  child: Semantics(
                    button: true,
                    label: 'Settings',
                    child: PressPicture(
                      onTap: () => context.push('/settings'),
                      child: DecoratedBox(
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Avatar(name, photoUrl: me.photoUrl, size: 42),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---- website ---------------------------------------------------------------

class _WebHome extends ConsumerStatefulWidget {
  const _WebHome();

  static const _edge = 20.0, _left = 510.0, _gap = 18.0, _bar = 58.0, _card = 200.0;

  @override
  ConsumerState<_WebHome> createState() => _WebHomeState();
}

class _WebHomeState extends ConsumerState<_WebHome> {
  static const _edge = _WebHome._edge, _left = _WebHome._left, _gap = _WebHome._gap;
  static const _bar = _WebHome._bar, _card = _WebHome._card;

  /// Where the pointer is, from -1 to 1 both ways. The picture leans after it.
  final _pointer = ValueNotifier(Offset.zero);

  @override
  void dispose() {
    _pointer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final full = math.min(box.maxWidth, siteWidth) - _edge * 2;
      // The first screen. A smaller window scrolls instead of squeezing it.
      final screen = math.max(690.0, box.maxHeight);
      final high = screen - _edge * 2;
      final right = full - _left - _gap;
      // Whether there's room for the photos to reach into the big picture.
      final roomy = right >= 600;
      final cards = (screen * 0.221).clamp(140.0, 190.0);
      final bills = ref
          .watch(latestBillsProvider(ref.watch(homeKindProvider)))
          .take(
            screen < 740
                ? 1
                : screen < 850
                ? 2
                : 3,
          )
          .toList();
      return MouseRegion(
        opaque: false,
        onHover: (e) => _pointer.value = Offset(
          e.localPosition.dx / box.maxWidth * 2 - 1,
          e.localPosition.dy / box.maxHeight * 2 - 1,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: _edge, horizontal: (box.maxWidth - full) / 2),
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _left,
                    child: Section(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: high),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // The bar unrolls from the logo.
                                Enter(
                                  (t) => Pose(fade: span(t, 420, 160)),
                                  child: Uncover(
                                    covered: (t) => EdgeInsets.only(
                                      right: 0.89 * (1 - span(t, 850, 620, const Cubic(0.7, 0, 0.15, 1))),
                                    ),
                                    child: const SiteBar(path: '/'),
                                  ),
                                ),
                                SizedBox(height: 18 + cards + (screen * 0.044).clamp(18.0, 38.0)),
                                const Headline(),
                                if (ref.watch(_isNewProvider))
                                  Padding(
                                    padding: const EdgeInsets.only(top: 22),
                                    child: FirstBills(height: (screen * 0.3 - 112).clamp(94.0, 124.0)),
                                  ),
                                for (final (g, r) in ref.watch(pendingRequestsProvider).take(1))
                                  Padding(
                                    padding: const EdgeInsets.only(top: 16),
                                    child: Enter(
                                      arrive(const Pose(x: -30, fade: 0), at: 2000, ms: 700, curve: Spring.soft),
                                      child: RequestCard(group: g, request: r),
                                    ),
                                  ),
                                Enter(
                                  arrive(const Pose(x: -30, fade: 0), at: 2000, ms: 700, curve: Spring.soft),
                                  child: const NumberNews(most: 1, gap: 16),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 16),
                                Enter(arrive(const Pose(y: 14, fade: 0), at: 2200), child: const _SignInNudge()),
                                if (bills.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  // Prints out like a receipt.
                                  Uncover(
                                    covered: (t) => EdgeInsets.only(bottom: 1 - (span(t, 1700, 700) * 11).floor() / 11),
                                    radius: corner,
                                    child: Panel.rows([
                                      for (final (i, (b, e)) in bills.indexed) _BillRow(b, e, nth: i),
                                    ]),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                // Stretches out of its button, then types an example.
                                Enter(
                                  (t) => Pose(fade: span(t, 1980, 150)),
                                  child: Uncover(
                                    covered: (t) => EdgeInsets.only(
                                      left: 0.74 * (1 - span(t, 1980, 760, const Cubic(0.6, 0, 0.15, 1))),
                                    ),
                                    child: const AddField(),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: Section(
                      child: _Studio(
                        screen: screen,
                        high: high,
                        wide: right,
                        cards: cards,
                        roomy: roomy,
                        pointer: _pointer,
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                top: _bar + 18,
                height: cards,
                child: Section(
                  child: RepaintBoundary(
                    child: TripRow(count: roomy ? 3 : 2, width: roomy ? _card : (_left - 12) / 2),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Overshoots a little before it stops.
double _back(double x) => 1 + 2.2 * math.pow(x - 1, 3) + 1.2 * math.pow(x - 1, 2);

/// The big picture, with who owes what on a tile in front of it.
class _Studio extends ConsumerWidget {
  const _Studio({
    required this.screen,
    required this.high,
    required this.wide,
    required this.cards,
    required this.roomy,
    required this.pointer,
  });
  final double screen, high, wide, cards;
  final bool roomy;
  final ValueListenable<Offset> pointer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owe = ref.watch(standingsProvider(Kind.all)).owe;
    final here = ref.watch(standingsProvider(ref.watch(homeKindProvider))).owe;
    final loading = ref.watch(loadingProvider);
    final isNew = ref.watch(_isNewProvider), even = ref.watch(_isEvenProvider);
    final slice = roomy ? ref.watch(_sliceProvider) : null;
    final rows = screen < 800
        ? 2
        : screen < 900
        ? 3
        : 4;
    // Two cards for someone new, otherwise the switch and everyone below it. It's as tall as
    // the longest of its lists, so it stays where it is when the switch moves.
    double people(int all) => 29 + (all > rows + 1 ? rows * 54.0 + 48 : all * 54);
    double list(Kind kind) {
      // Room for the grey rows until it's all there.
      if (loading) return math.max(people(rows), 190);
      final now = ref.watch(standingsProvider(kind));
      final sides = [
        for (final n in [now.owe.length, now.owed.length])
          if (n > 0) people(n),
      ];
      final all = sides.isEmpty
          ? 40.0
          : roomy
          ? sides.reduce(math.max)
          // Below each other, with a line between.
          : sides.reduce((a, b) => a + 31 + b);
      return all + (kind == Kind.personal ? 54 : 0);
    }

    final tile = isNew ? (roomy ? 124.0 : 270.0) : 104 + Kind.values.map(list).reduce(math.max);
    // Where it starts. It goes on below the window when there's too much for it.
    final least = roomy ? 230.0 : 312.0;
    final top = even ? high : math.max(least, high - 16 - tile);
    // The less there is to list, the more room the seat has.
    final size = math.max(
      roomy ? math.max(high * 0.9, (wide + 20) / SeatScene.shape) : 480.0,
      [(top - 30) / 0.56, high * 1.1, wide * 1.35].reduce(math.min),
    );
    const reach = _WebHome._card * 3 + 12 * 2 + 14 - _WebHome._left - _WebHome._gap;

    void settle() {
      final kind = ref.read(homeKindProvider.notifier);
      if (here.isEmpty) kind.show(Kind.all);
      ref.read(openPersonProvider.notifier).open((here.isEmpty ? owe : here).first.key);
    }

    final picture = TweenAnimationBuilder(
      tween: Tween<double>(end: size),
      duration: Motion.of(context),
      curve: Motion.curve,
      child: const Positioned.fill(child: Lamp()),
      builder: (context, tall, lamp) {
        // A little larger than the frame, so there's room to lean.
        final scene =
            Offset((wide - tall * SeatScene.shape) / 2, roomy ? -7 : -14) & Size(tall * SeatScene.shape, tall);
        return ColoredBox(
          color: SeatScene.wall,
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: scene,
                child: _Lean(
                  pointer: pointer,
                  child: SeatScene(
                    guests: ref.watch(seatGuestsProvider),
                    onOpen: (key) => _openGuest(ref, key),
                    fades: true,
                    seen: Rect.fromLTWH(0, 0, wide, top).shift(-scene.topLeft),
                    avoid: [
                      if (owe.isNotEmpty) Rect.fromLTWH(wide - 190, 0, 190, 70).shift(-scene.topLeft),
                      if (roomy) Rect.fromLTWH(0, _WebHome._bar + 6, reach, 24 + cards).shift(-scene.topLeft),
                    ],
                  ),
                ),
              ),
              lamp!,
            ],
          ),
        );
      },
    );

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: high),
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AtTime<(double, double)>(
                // It makes room for the photos and the button as they arrive.
                pick: (t) => (_back(span(t, 2400, 340)), _back(span(t, 900, 520))),
                builder: (_, room) => Notched(
                  radius: 34,
                  rooms: (s) {
                    final (a, b) = room;
                    return [
                      if (owe.isNotEmpty && a >= 0.15)
                        (
                          place: Rect.fromLTRB(s.width - 190 * a, 0, s.width, 70 * a),
                          start: 28 * a,
                          end: 28 * a,
                          inside: 34 * a,
                        ),
                      if (roomy)
                        (
                          place: Rect.fromLTWH(0, _WebHome._bar + 6, reach * b, 24 + cards),
                          start: 26 * b,
                          end: 28 * b,
                          inside: 34 * b,
                        ),
                    ];
                  },
                  child: picture,
                ),
              ),
            ),
          ),
          if (owe.isNotEmpty)
            Positioned(
              right: 0,
              top: 0,
              child: Enter(
                through(2440, 720, const [
                  (0, Pose(y: -110, turn: 5), fall),
                  (0.4, Pose.still, Curves.easeOut),
                  (0.52, Pose(sx: 1.05, sy: 0.86), Curves.easeOut),
                  (0.74, Pose(y: -9, sx: 0.99, sy: 1.03), Curves.easeIn),
                  (1, Pose.still, Curves.linear),
                ]),
                child: _SettleUp(
                  onPressed: settle,
                  arrow: (open, color) => Enter(
                    through(3200, 520, const [
                      (0, Pose.still, Curves.easeInOut),
                      (0.4, Pose(x: 9), Curves.easeInOut),
                      (1, Pose.still, Curves.linear),
                    ]),
                    child: OpeningArrow(open: open, color: color, size: 20, tail: true),
                  ),
                ),
              ),
            ),
          if (slice case (final e, final share)?)
            Positioned(
              left: 0,
              // Its end is pinned to your slice, however long the bill's name is.
              width: wide / 2 - size * SeatScene.shape * 0.056,
              top: size * 0.445,
              child: Align(
                alignment: Alignment.centerRight,
                child: IgnorePointer(
                  child: Enter(
                    arrive(const Pose.scaled(0, turn: -14), at: 3080, ms: 640, curve: Spring.pop),
                    origin: const Alignment(1, 1.2),
                    child: _SlicePin(e, share),
                  ),
                ),
              ),
            ),
          _Goes(
            gone: even,
            child: Enter(
              arrive(const Pose(y: 1.18), at: 1060, ms: 900, curve: Spring.soft),
              unit: high - top + 40,
              child: TweenAnimationBuilder(
                tween: Tween<double>(end: tile),
                duration: Motion.of(context),
                curve: Motion.curve,
                builder: (_, tile, child) => Padding(
                  padding: EdgeInsets.fromLTRB(16, math.max(least, high - 16 - tile), 16, 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: tile),
                    child: child,
                  ),
                ),
                child: Panel(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  child: Reveal(
                    loading: loading,
                    child: isNew
                        ? _Start(ways: roomy ? 3 : 2)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Uncover(
                                covered: (t) => EdgeInsets.symmetric(
                                  horizontal: 0.5 * (1 - span(t, 1380, 560, const Cubic(0.7, 0, 0.15, 1))),
                                ),
                                radius: 32,
                                child: const KindSwitch(),
                              ),
                              const SizedBox(height: 18),
                              BalancesTile(columns: roomy, cap: rows),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fades out once there's nothing to show in it, and back in when there is.
class _Goes extends StatelessWidget {
  const _Goes({required this.gone, required this.child});
  final bool gone;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context),
    reverseDuration: Motion.of(context, leaving: true),
    switchInCurve: Motion.curve,
    switchOutCurve: Motion.back,
    layoutBuilder: (now, before) => Stack(alignment: Alignment.topCenter, children: [...before, ?now]),
    child: gone ? const SizedBox(width: double.infinity) : child,
  );
}

/// The button in the corner. Its arrow opens up when it's pointed at.
class _SettleUp extends StatefulWidget {
  const _SettleUp({required this.onPressed, required this.arrow});
  final VoidCallback onPressed;
  final Widget Function(bool open, Color color) arrow;

  @override
  State<_SettleUp> createState() => _SettleUpState();
}

class _SettleUpState extends State<_SettleUp> {
  bool _near = false;

  @override
  Widget build(BuildContext context) => FilledButton(
    // The arrow is what's behind the cut.
    style: FilledButton.styleFrom(
      minimumSize: const Size(178, 58),
      padding: const EdgeInsets.fromLTRB(28, 0, 17, 0),
      textStyle: Type.button.copyWith(fontSize: 17),
    ),
    onHover: (on) => setState(() => _near = on),
    onPressed: widget.onPressed,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [const Text('Settle up'), const SizedBox(width: 32), widget.arrow(_near, context.c.onInk)],
    ),
  );
}

/// Moves the picture a few pixels against the pointer, for some depth.
class _Lean extends StatelessWidget {
  const _Lean({required this.pointer, required this.child});
  final ValueListenable<Offset> pointer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return ValueListenableBuilder(
      valueListenable: pointer,
      child: child,
      builder: (_, at, child) => TweenAnimationBuilder<Offset>(
        tween: Tween(end: Offset(at.dx.clamp(-1, 1) * -9, at.dy.clamp(-1, 1) * -6)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        child: RepaintBoundary(child: child),
        builder: (_, by, child) => Transform.translate(offset: by, child: child),
      ),
    );
  }
}

/// The newest bill you're in, and your share of it.
final _sliceProvider = Provider<(Entry, int)?>((ref) {
  for (final (b, e) in ref.watch(latestBillsProvider(Kind.all))) {
    final share = e.owed[b.meId] ?? 0;
    if (share > 0) return (e, share);
  }
  return null;
});

/// Your share of the newest bill, for a few seconds: when Home opens, and when a bill is new.
class _SlicePin extends StatefulWidget {
  const _SlicePin(this.entry, this.share);
  final Entry entry;
  final int share;

  @override
  State<_SlicePin> createState() => _SlicePinState();
}

class _SlicePinState extends State<_SlicePin> {
  static const _stays = Duration(seconds: 5);

  /// The bill that has been shown, so coming back to Home doesn't show it again.
  static String? _seen;

  late bool _here = widget.entry.id != _seen;
  ValueListenable<double>? _clock;
  Timer? _leaves;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clock = Opening.of(context);
    if (clock == _clock) return;
    _clock?.removeListener(_look);
    _clock = clock..addListener(_look);
    _look();
  }

  @override
  void didUpdateWidget(_SlicePin old) {
    super.didUpdateWidget(old);
    if (old.entry.id == widget.entry.id) return;
    _leaves?.cancel();
    _leaves = null;
    _here = true;
    _look();
  }

  /// It's a part of the opening, so its time starts when that is over.
  void _look() {
    if (_clock!.value < openingLength) {
      _leaves?.cancel();
      _leaves = null;
      if (!_here) setState(() => _here = true);
    } else if (_here) {
      _leaves ??= Timer(_stays, () {
        _leaves = null;
        _seen = widget.entry.id;
        setState(() => _here = false);
      });
    }
  }

  @override
  void dispose() {
    _clock?.removeListener(_look);
    _leaves?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry, money = formatMoney(widget.share, e.currency);
    return AnimatedSwitcher(
      duration: Motion.of(context),
      reverseDuration: Motion.of(context),
      child: _here
          ? PicturePin(
              'Your share',
              key: ValueKey(e.id),
              about: e.title,
              amount: money,
              said: 'Your share of ${e.title}, $money',
              sign: BillPic.entry(e, size: 32),
            )
          : const SizedBox.shrink(),
    );
  }
}

// ---- both ------------------------------------------------------------------

/// Where you stand, in one sentence.
class Headline extends ConsumerWidget {
  const Headline({super.key});

  /// A part says which one it is, so nobody takes it for everything.
  static const _where = {Kind.groups: 'in groups', Kind.solo: 'outside groups', Kind.personal: 'personally'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = Type.headline.copyWith(color: context.c.ink);
    // Big letters are for amounts, words are smaller.
    final plain = (Type.wide ? Type.title : Type.heading).copyWith(color: context.c.ink);
    final kind = ref.watch(homeKindProvider);
    final now = ref.watch(standingsProvider(kind));
    final cur = ref.watch(currencyProvider);
    final net = now.net, where = _where[kind];
    Widget fit(Widget child) =>
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: child);

    final Widget words;
    // The same words, for when they rise letter by letter.
    final List<String> lines;
    String? said;
    final only = ref.watch(loadingProvider)
        ? 'Adding it all up'
        : ref.watch(_isNewProvider)
        ? 'Add your first bill'
        : net != 0
        ? null
        : now.isEmpty
        ? ['All settled', ?where].join(' ')
        : 'Even ${where ?? 'overall'}';
    if (only != null) {
      lines = [only];
      words = ref.watch(loadingProvider)
          ? Shimmer(
              light: context.c.surface.withValues(alpha: 0.75),
              child: Text(only, style: plain),
            )
          : Text(only, style: plain);
    } else {
      final start = net < 0 ? 'You owe' : 'You get', tail = where == null ? '' : ' $where';
      lines = [start, '${formatMoney(net.abs(), cur)}$tail'];
      if (where == null) said = '${lines.join(' ')} overall';
      words = Type.wide
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ChangingText(start, style: style),
                fit(RollingMoney(net.abs(), cur, style: style, after: tail)),
              ],
            )
          : RollingMoney(net.abs(), cur, style: style, before: '$start ', after: tail);
    }
    if (Type.wide) {
      return Semantics(
        header: true,
        liveRegion: true,
        label: said,
        excludeSemantics: said != null,
        child: AtTime<bool>(
          pick: (t) => t < 3300,
          builder: (_, rising) => !rising
              ? words
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, line) in lines.indexed)
                      fit(RisingText(line, style: only == null ? style : plain, at: 1220 + i * 200, wheels: i > 0)),
                  ],
                ),
        ),
      );
    }
    return Semantics(header: true, liveRegion: true, label: said, excludeSemantics: said != null, child: fit(words));
  }
}

class _BillRow extends ConsumerWidget {
  const _BillRow(this.book, this.e, {this.nth = 0});
  final GroupBook book;
  final Entry e;
  final int nth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = book.group;
    final by = paidBy(g, e.paid, book.meId), money = formatMoney(e.amount, e.currency);
    void open() => context.push('/groups/${g.id}/e/${e.id}');
    return Said(
      label: '${e.title}, $money, paid by ${by == 'You' ? 'you' : by}${g.isDirect ? '' : ' in ${g.name}'}',
      onTap: open,
      child: RowTile(
        leading: Enter(
          arrive(
            const Pose.scaled(0.6, y: -34, turn: -26, fade: 0),
            at: 1880 + nth * 190,
            ms: 620,
            curve: Spring.pop,
            fadeIn: 160,
          ),
          child: BillPic.entry(e, size: Type.wide ? 34 : 38),
        ),
        title: e.title,
        // Between two people it says who the other one is.
        subtitle: !g.isDirect
            ? '$by, ${g.name}'
            : by == 'You'
            ? 'You, with ${firstName(g, g.members.keys.firstWhere((id) => id != book.meId, orElse: () => ''))}'
            : by,
        dense: Type.wide,
        trailing: Enter(
          arrive(const Pose(x: 14, fade: 0), at: 1970 + nth * 190, ms: 380),
          child: Text(money, style: Type.amount),
        ),
        onTap: open,
      ),
    );
  }
}

/// What someone new can do on a phone, mostly in pictures: get a group, and below that the
/// first bill.
class _PhoneStart extends ConsumerWidget {
  const _PhoneStart();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(recentGroupsProvider).where((g) => !g.isDirect).take(2).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Semantics(
            header: true,
            child: Text(switch (groups.length) {
              0 => 'Start with a group',
              1 => 'Your group',
              _ => 'Your groups',
            }, style: Type.heading.copyWith(color: context.c.ink)),
          ),
        ),
        if (groups.isEmpty)
          const StartPhotos(height: 132)
        else
          Row(
            children: [
              for (final (i, g) in groups.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: SizedBox(height: 150, child: CoverCard(g))),
              ],
            ],
          ),
        const SectionTitle('Add your first bill'),
        const FirstBills(),
        const SizedBox(height: 14),
        Panel.rows([
          RowTile(
            leading: const BillPic.of('lock', size: 44),
            title: 'Note a personal debt',
            subtitle: 'Only you see it',
            chevron: true,
            onTap: () => context.push('/private/add'),
          ),
        ]),
      ],
    );
  }
}

/// What else someone new can do on the website, below the seat. The left side has the
/// pictures of bills, and [TripRow] the ways to get a group.
class _Start extends ConsumerWidget {
  const _Start({required this.ways});

  /// How many of those [TripRow] has room for.
  final int ways;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = [
      StartCard(
        picture: FacePair(size: 46, rim: context.c.sunken),
        label: 'Add a friend',
        onTap: () => addFriend(context, ref),
      ),
      StartCard(
        picture: const BillPic.of('lock', size: 48),
        label: 'Note a personal debt',
        note: 'Only you see it',
        onTap: () => context.push('/private/add'),
      ),
      if (ref.watch(groupsProvider).isEmpty)
        for (final way in startWays.skip(ways))
          StartCard(
            picture: IconBadge(way.icon, background: context.c.surface),
            label: way.label,
            onTap: () => context.push(way.to),
          ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < 240 * cards.length
            ? Column(
                children: [
                  for (final (i, card) in cards.indexed) ...[if (i > 0) const SizedBox(height: 10), card],
                ],
              )
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, card) in cards.indexed) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: card),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

/// Suggests signing in once there is something worth keeping.
class _SignInNudge extends ConsumerWidget {
  const _SignInNudge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Me me = ref.watch(meProvider);
    if (!me.guest || ref.watch(cloudProvider) == null) return const SizedBox.shrink();
    if (ref.watch(groupsProvider).isEmpty && ref.watch(loansProvider).isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        color: context.c.sunken,
        child: RowTile(
          leading: Icon(LucideIcons.cloudOff, size: 20, color: context.c.muted),
          title: 'Saved on this device only',
          titleStyle: Type.small,
          dense: true,
          trailing: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(64, 42)),
            onPressed: () => context.push('/settings'),
            child: const Text('Sign in'),
          ),
        ),
      ),
    );
  }
}
