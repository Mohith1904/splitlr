/// What there is to see before there's anything to see: pictures to start with, so that
/// someone new doesn't look at empty boxes.
library;

import 'dart:math' as math;

import 'covers.dart';
import 'kit.dart';
import 'opening.dart';
import 'prefill.dart';

/// A way to get your first group. The photos come with the app.
typedef StartWay = ({IconData icon, String label, String to, String photo});

const startWays = <StartWay>[
  (icon: LucideIcons.plus, label: 'New group', to: '/groups/new', photo: 'canyon'),
  (icon: LucideIcons.logIn, label: 'Join a group', to: '/join', photo: 'coffee'),
  (icon: LucideIcons.fileDown, label: 'Bring from Splitwise', to: '/import', photo: 'dinner'),
];

/// The ways to get a group as photos: side by side, or one below the other on the Groups
/// page of a phone.
class StartPhotos extends StatelessWidget {
  const StartPhotos({super.key, required this.height, this.across = true});
  final double height;
  final bool across;

  @override
  Widget build(BuildContext context) {
    final grown = math.max(1.0, MediaQuery.textScalerOf(context).scale(10) / 10);
    // Their names need the whole width when the text is large.
    final across = this.across && !largeText(context);
    final cards = [
      for (final way in startWays)
        SizedBox(
          height: height + 40 * (grown - 1),
          child: PhotoCard(
            picture: StartPhoto(way),
            label: way.label,
            icon: way.icon,
            onTap: () => context.push(way.to),
            child: Text(
              way.label,
              style: (across && !Type.wide ? Type.smallStrong : Type.strong).copyWith(color: Colors.white),
            ),
          ),
        ),
    ];
    final gap = Type.wide ? 14.0 : 10.0;
    return across
        ? Row(
            children: [
              for (final (i, card) in cards.indexed) ...[if (i > 0) SizedBox(width: gap), Expanded(child: card)],
            ],
          )
        : Column(
            children: [
              for (final (i, card) in cards.indexed) ...[if (i > 0) SizedBox(height: gap), card],
            ],
          );
  }
}

class StartPhoto extends StatelessWidget {
  const StartPhoto(this.way, {super.key});
  final StartWay way;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/art/covers/${way.photo}.webp',
    fit: BoxFit.cover,
    excludeFromSemantics: true,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
  );
}

/// Everyday bills as large pictures. Tapping one starts a bill with that name.
class FirstBills extends StatelessWidget {
  const FirstBills({super.key, this.height = 108});

  /// Of each picture's tile.
  final double height;

  static const _bills = [
    ('Dinner', 'pizza'),
    ('Groceries', 'basket'),
    ('Taxi', 'cab'),
    ('Movie', 'movie'),
    ('Rent', 'rent'),
    ('Coffee', 'coffee'),
  ];

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var row = 0; row < 2; row++) ...[
        if (row > 0) const SizedBox(height: 10),
        Row(
          children: [
            for (final (i, (title, picture)) in _bills.skip(row * 3).take(3).indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Enter(
                  arrive(
                    const Pose.scaled(0.3, y: 36, fade: 0),
                    at: 1650 + (row * 3 + i) * 90,
                    ms: 620,
                    curve: Spring.pop,
                  ),
                  child: _BillTile(title, picture, height),
                ),
              ),
            ],
          ],
        ),
      ],
    ],
  );
}

class _BillTile extends StatefulWidget {
  const _BillTile(this.title, this.picture, this.height);
  final String title, picture;
  final double height;

  @override
  State<_BillTile> createState() => _BillTileState();
}

class _BillTileState extends State<_BillTile> {
  bool _near = false;

  @override
  Widget build(BuildContext context) {
    final time = Motion.of(context, leaving: !_near);
    final grown = math.max(1.0, MediaQuery.textScalerOf(context).scale(10) / 10);
    return Semantics(
      button: true,
      label: 'Add a bill for ${widget.title.toLowerCase()}',
      excludeSemantics: true,
      child: Material(
        color: context.c.surface,
        borderRadius: BorderRadius.circular(corner),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(
            '/add',
            extra: Prefill(title: widget.title, picture: widget.picture),
          ),
          onHover: (on) => setState(() => _near = on),
          child: SizedBox(
            height: widget.height + 20 * (grown - 1),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedRotation(
                  turns: _near ? -0.02 : 0,
                  duration: time,
                  curve: Motion.curve,
                  child: AnimatedScale(
                    scale: _near ? 1.14 : 1,
                    duration: time,
                    curve: Motion.curve,
                    child: BillPic.of(widget.picture, size: 56),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(widget.title, style: Type.smallStrong, maxLines: 1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Something to do next, with a picture beside it.
class StartCard extends StatelessWidget {
  const StartCard({super.key, required this.picture, required this.label, this.note, required this.onTap});
  final Widget picture;
  final String label;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.c.sunken,
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: MergeSemantics(
          child: Row(
            children: [
              SizedBox(height: 56, child: Center(widthFactor: 1, child: picture)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Type.strong),
                    if (note case final note?) Text(note, style: Type.small.copyWith(color: context.c.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Wooden friends in front of the studio wall, who hop when you point at them, and a way to
/// bring your own.
class FriendsWelcome extends StatelessWidget {
  const FriendsWelcome({super.key, required this.onAdd});
  final VoidCallback onAdd;

  /// Who stands where: the figure, the middle of it across the wall, and how far back.
  static const _friends = [(9, 0.32, 1), (4, 0.67, 1), (2, 0.14, 0), (5, 0.5, 0), (17, 0.85, 0)];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final tall = (box.maxWidth * 0.42).clamp(140.0, 190.0);
      return StudioWall(
        tone: 0,
        child: Stack(
          children: [
            const SizedBox(width: double.infinity),
            for (final (i, (figure, across, back)) in _friends.indexed)
              Positioned(
                // The picture of a figure is wider than the figure, for its shadow.
                left: box.maxWidth * across - tall * (1 - back * 0.14) * 0.35,
                bottom: back * tall * 0.13 - tall * 0.02,
                child: _Hopper(
                  after: Duration(milliseconds: 90 * i),
                  child: Image.asset(
                    'assets/art/people/$figure-full.webp',
                    height: tall * (1 - back * 0.14),
                    excludeFromSemantics: true,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(22, 22, 22, tall * 1.16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bring your friends', style: Type.title.copyWith(color: Colors.white)),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF141213),
                      minimumSize: const Size(64, 50),
                    ),
                    onPressed: onAdd,
                    icon: const Icon(LucideIcons.userPlus, size: 18),
                    label: const Text('Add a friend'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Hops into its place, and again whenever it's pointed at or tapped.
class _Hopper extends StatefulWidget {
  const _Hopper({required this.after, required this.child});
  final Duration after;
  final Widget child;

  @override
  State<_Hopper> createState() => _HopperState();
}

class _HopperState extends State<_Hopper> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  bool _asked = false;

  static final _up = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.12).chain(CurveTween(curve: Curves.easeOut)), weight: 38),
    TweenSequenceItem(tween: Tween(begin: 0.12, end: 0.0).chain(CurveTween(curve: Curves.easeIn)), weight: 34),
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 28),
  ]);
  static final _squash = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.05), weight: 38),
    TweenSequenceItem(tween: Tween(begin: 1.05, end: 1.0), weight: 34),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.94), weight: 10),
    TweenSequenceItem(tween: Tween(begin: 0.94, end: 1.0), weight: 18),
  ]);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    if (MediaQuery.disableAnimationsOf(context)) return;
    // One after the other, as if they greet you.
    _clock
      ..duration = const Duration(milliseconds: 520) + widget.after
      ..forward().whenComplete(() => _clock.duration = const Duration(milliseconds: 520));
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _hop() {
    if (_clock.isAnimating || MediaQuery.disableAnimationsOf(context)) return;
    _clock.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => _hop(),
    child: GestureDetector(
      onTap: _hop,
      excludeFromSemantics: true,
      child: AnimatedBuilder(
        animation: _clock,
        child: widget.child,
        builder: (_, child) {
          // The first time it waits for its turn.
          final all = _clock.duration!.inMilliseconds, wait = all - 520;
          final t = ((_clock.value * all - wait) / 520).clamp(0.0, 1.0);
          return FractionalTranslation(
            translation: Offset(0, -_up.transform(t)),
            child: Transform.scale(alignment: const Alignment(0, 0.86), scaleY: _squash.transform(t), child: child),
          );
        },
      ),
    ),
  );
}
