import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;

import '../app/state.dart';
import '../core/figures.dart';
import '../data/books.dart';
import '../services/page.dart';
import 'balances_tile.dart';
import 'kit.dart';
import 'opening.dart';

/// Someone sitting on the round seat.
@immutable
class SeatGuest {
  const SeatGuest(this.figure, {this.key, this.name, this.amount, this.side = 0});
  final int figure;

  /// Which friend this is, if it's one of yours.
  final String? key;

  /// What their tag says when you point at them: who it is, and the amount between
  /// you in the colour of its [side].
  final String? name, amount;

  /// Above zero when they owe you, below when you owe them.
  final int side;

  String? get tag => amount == null ? name : '$name $amount';

  /// The tag in words, for a screen reader.
  String? get said => switch (side) {
    < 0 => 'You owe $name $amount',
    > 0 => '$name owes you $amount',
    _ => tag,
  };

  @override
  bool operator ==(Object other) =>
      other is SeatGuest &&
      other.figure == figure &&
      other.key == key &&
      other.name == name &&
      other.amount == amount &&
      other.side == side;

  @override
  int get hashCode => Object.hash(figure, key, name, amount, side);
}

/// You in front, and the four friends with the biggest balances around you.
/// Places nobody has yet are taken by figures none of them use.
final seatGuestsProvider = Provider<List<SeatGuest>>((ref) {
  final all = ref.watch(standingsProvider(Kind.all));
  final figures = ref.watch(figuresProvider);
  final cur = ref.watch(currencyProvider);
  final me = figureFor(ref.watch(profileProvider).value?.name ?? ref.watch(meProvider).name, figures);
  final top = [...all.owe, ...all.owed]..sort((a, b) => b.total.abs().compareTo(a.total.abs()));
  return seatGuests(
    me: me,
    friends: [
      for (final s in top.take(4))
        SeatGuest(
          figureFor(s.name, figures),
          key: s.key,
          name: s.name.split(' ').first,
          amount: standingMoney(s, cur),
          side: s.side,
        ),
    ],
  );
});

/// Puts everyone in a place: yours first, then right, back right, back left and
/// left. The biggest balances get the places nearest the front.
List<SeatGuest> seatGuests({required int me, List<SeatGuest> friends = const []}) {
  const places = [1, 4, 2, 3];
  final used = {me, for (final f in friends) f.figure};
  final spare = [1, 8, 2, 3, 12, 4, 5, 14, 9, 6].where((f) => !used.contains(f)).iterator;
  final out = List.filled(5, SeatGuest(me, name: 'You'));
  for (final (i, place) in places.indexed) {
    out[place] = i < friends.length ? friends[i] : SeatGuest((spare..moveNext()).current);
  }
  return out;
}

// Where everything is in the picture, as shares of its width and height. The
// places go: yours in front, right, back right, back left, left.
const _wedges = [
  Rect.fromLTWH(0.30800, 0.27917, 0.45645, 0.45601),
  Rect.fromLTWH(0.45833, 0.22621, 0.35000, 0.40575),
  Rect.fromLTWH(0.43722, 0.17415, 0.34000, 0.33573),
  Rect.fromLTWH(0.31000, 0.17235, 0.33944, 0.32316),
  Rect.fromLTWH(0.28000, 0.21813, 0.35889, 0.37600),
];
const _shadows = [
  Rect.fromLTWH(0.44222, 0.29354, 0.42222, 0.27648),
  Rect.fromLTWH(0.46833, 0.22801, 0.46000, 0.27020),
  Rect.fromLTWH(0.40667, 0.17774, 0.43389, 0.24686),
  Rect.fromLTWH(0.37278, 0.17325, 0.35444, 0.17953),
  Rect.fromLTWH(0.37944, 0.19390, 0.32167, 0.36086),
];
const _people = [
  Rect.fromLTWH(0.45917, 0.12136, 0.11611, 0.27792),
  Rect.fromLTWH(0.55442, 0.07710, 0.09394, 0.24689),
  Rect.fromLTWH(0.52733, 0.03479, 0.08867, 0.23527),
  Rect.fromLTWH(0.43336, 0.01583, 0.09606, 0.25595),
  Rect.fromLTWH(0.39081, 0.07587, 0.10450, 0.24431),
];

/// The part of a figure's picture that is the figure itself.
const _body = Rect.fromLTWH(0.2368, 0.2222, 0.5263, 0.6945);

/// Everyone behind you, from the back to the front.
const _behind = [3, 2, 4, 1];

/// When each place's guest sets foot on the seat during the opening.
const seatLands = [2220.0, 2055.0, 1816.0, 1538.0, 1934.0];

/// How each of them gets there. Distances are in their own height.
final _entrances = <Moves>[
  _drop(1800, 1000, 6),
  // Tumbles in from the right, like a toy that can't fall over.
  through(1480, 1250, const [
    (0, Pose(x: 4.2, y: 0.55, turn: 200), Cubic(0.3, 0.3, 0.4, 1)),
    (0.46, Pose(turn: 24), Curves.easeInOut),
    (0.62, Pose(turn: -15), Curves.easeInOut),
    (0.76, Pose(turn: 9), Curves.easeInOut),
    (0.88, Pose(turn: -4), Curves.easeInOut),
    (1, Pose.still, Curves.linear),
  ]),
  // Hops across the floor and up.
  through(1060, 1080, const [
    (0, Pose(x: 5, y: 0.7, turn: 10), Curves.easeOut),
    (0.17, Pose(x: 4.1, y: -0.5, turn: 4, sx: 0.95, sy: 1.06), Curves.easeIn),
    (0.33, Pose(x: 3.2, y: 0.55, turn: -6, sx: 1.13, sy: 0.85), Curves.easeOut),
    (0.52, Pose(x: 1.5, y: -1.1, turn: -9, sx: 0.94, sy: 1.08), Curves.easeIn),
    (0.7, Pose.still, Curves.easeOut),
    (0.78, Pose(turn: 3, sx: 1.16, sy: 0.82), Curves.easeOut),
    (0.9, Pose(y: -0.05, turn: -2, sx: 0.97, sy: 1.04), Curves.easeInOut),
    (1, Pose.still, Curves.linear),
  ]),
  _drop(1160, 900, 3.4),
  _spin(1240, 1240),
];

Moves _drop(double at, double ms, double high) => through(at, ms, [
  (0, Pose(y: -high, sx: 0.95, sy: 1.07), fall),
  (0.42, Pose.still, Curves.easeOut),
  (0.52, const Pose(sx: 1.18, sy: 0.8), Curves.easeOut),
  (0.7, const Pose(y: -0.13, sx: 0.93, sy: 1.09), Curves.easeIn),
  (0.85, const Pose(sx: 1.06, sy: 0.94), Curves.easeOut),
  (1, Pose.still, Curves.linear),
]);

/// Comes down turning like a top, then wobbles to a stop.
Moves _spin(double at, double ms) {
  final wobble = through(at + ms * 0.74, ms * 0.26, const [
    (0, Pose.still, Curves.easeOut),
    (0.3, Pose(turn: 6), Curves.easeInOut),
    (0.58, Pose(turn: -4), Curves.easeInOut),
    (0.8, Pose(turn: 1.5), Curves.easeInOut),
    (1, Pose.still, Curves.linear),
  ]);
  return (t) {
    final u = span(t, at, ms * 0.74);
    if (u >= 1) return wobble(t);
    final down = 1 - math.min(1, u / 0.72);
    return Pose(y: -3.3 * math.pow(down, 1.6), sx: math.cos(4 * math.pi * math.pow(down, 1.5)));
  };
}

const _closed = Pose(y: -0.062, sx: 0.985, sy: 0.985);

/// Your slice comes from the front, waits for you, and slides out once you're on
/// it. Distances are in the picture's height.
final Moves _slice = through(980, 2350, const [
  (0, Pose(y: 0.5, sx: 1.24, sy: 1.24), Cubic(0.2, 0.85, 0.3, 1.05)),
  (0.246, _closed, Curves.linear),
  (0.617, _closed, Cubic(0.35, 0, 0.12, 1)),
  (1, Pose.still, Curves.linear),
]);

Moves _slide(double from, double at) => arrive(
  Pose(x: from),
  at: at,
  ms: 640,
  curve: const Cubic(0.2, 0.85, 0.3, 1.05),
);

final _pieces = <int, Moves>{3: _slide(-0.62, 640), 2: _slide(0.62, 720), 4: _slide(-0.68, 800), 1: _slide(0.68, 880)};

/// The whole seat gives a little when its slices meet.
final Moves _bump = through(1540, 360, const [
  (0, Pose.still, Curves.easeOut),
  (0.3, Pose(sx: 1.014, sy: 0.982), Curves.easeInOut),
  (0.66, Pose(sx: 0.997, sy: 1.006), Curves.easeInOut),
  (1, Pose.still, Curves.linear),
]);

/// Friends on a round seat cut like a cake, a slice each, with yours in front.
/// They fidget now and then, and hop when you point at them.
class SeatScene extends StatefulWidget {
  const SeatScene({
    super.key,
    required this.guests,
    this.onOpen,
    this.seen,
    this.avoid = const [],
    this.tagsBelow = false,
    this.fades = false,
  });

  final List<SeatGuest> guests;

  /// Called with a friend's key when they are tapped.
  final ValueChanged<String>? onOpen;

  /// The part of the picture that shows, so tags stay inside.
  final Rect? seen;

  /// Parts of its sides that something else stands in front of.
  final List<Rect> avoid;

  /// Shows tags over the seat instead of over people's heads, where there is no
  /// room above them.
  final bool tagsBelow;

  /// Whether the floor ends in the plain colour of the wall.
  final bool fades;

  static const shape = 1800 / 1114;
  static const wall = Color(0xFF54453A);

  static String _file(String name) => 'assets/art/seat/$name.webp';

  /// The pictures it needs whoever sits on it.
  static final always = [
    for (final n in [
      'bg',
      for (var i = 0; i < 5; i++) ...['w$i', 's$i'],
    ])
      _file(n),
  ];

  /// Gets every picture ready, so nobody turns up late.
  static Future<void> prepare(BuildContext context, List<SeatGuest> guests) => Future.wait([
    for (final n in [
      'bg',
      for (var i = 0; i < 5; i++) ...['w$i', 's$i', '$i-${guests[i].figure}'],
    ])
      precacheImage(AssetImage(_file(n)), context),
  ]);

  @override
  State<SeatScene> createState() => _SeatSceneState();
}

class _SeatSceneState extends State<SeatScene> with TickerProviderStateMixin {
  /// Where there's no opening, your slice slides out the first time only.
  static bool _played = false;

  late final _bodies = [for (var i = 0; i < 5; i++) _Body(this)];
  final _random = math.Random();
  late final _first = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _out = CurvedAnimation(parent: _first, curve: const Cubic(0.3, 0, 0.1, 1));
  Timer? _fidget, _tagEnd;
  int? _tag;
  bool _asked = false, _still = false;

  /// Everyone shows up together, once all the pictures are there.
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_asked) return;
    _asked = true;
    final rests = _played || _still || context.dependOnInheritedWidgetOfExactType<Opening>() != null;
    if (rests) _first.value = 1;
    unawaited(
      SeatScene.prepare(context, widget.guests).then((_) {
        if (!mounted) return;
        setState(() => _ready = true);
        if (rests) return;
        _played = true;
        // As the page opens: neither before anybody can see it, nor after a wait.
        front.opened.then((_) => mounted ? _first.forward() : null);
      }),
    );
    if (!_still) _wait();
  }

  void _wait() {
    _fidget = Timer(Duration(milliseconds: 2800 + _random.nextInt(3400)), () {
      if (!mounted) return;
      if (TickerMode.valuesOf(context).enabled && Opening.of(context).value >= openingLength && _first.isCompleted) {
        switch (_random.nextInt(10)) {
          case < 4:
            _bodies[1 + _random.nextInt(4)].hop(0.16);
          case < 7:
            // Two neighbours lean over to each other.
            _bodies[4].lean(7);
            _bodies[3].lean(-6);
          case < 9:
            _bodies[2].lean(7);
            _bodies[1].lean(-7);
          default:
            _bodies[0].hop(0.14);
        }
      }
      _wait();
    });
  }

  void _point(int place) {
    if (!_still) _bodies[place].hop(0.2, place.isEven ? -4 : 4);
    _tagEnd?.cancel();
    setState(() => _tag = place);
  }

  void _leave(int place) {
    if (_tag == place) setState(() => _tag = null);
  }

  void _tap(int place, bool touch) {
    if (touch) {
      _point(place);
      _tagEnd = Timer(const Duration(milliseconds: 2600), () => mounted ? _leave(place) : null);
    }
    final key = widget.guests[place].key;
    if (key != null) widget.onOpen?.call(key);
  }

  @override
  void dispose() {
    _fidget?.cancel();
    _tagEnd?.cancel();
    for (final b in _bodies) {
      b.dispose();
    }
    _out.dispose();
    _first.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      Rect at(Rect r) =>
          Rect.fromLTWH(r.left * size.width, r.top * size.height, r.width * size.width, r.height * size.height);
      Widget pic(String name) => Image.asset(
        SeatScene._file(name),
        fit: BoxFit.fill,
        excludeFromSemantics: true,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
      );
      Widget wedge(int i) => Positioned.fromRect(
        rect: at(_wedges[i]),
        child: i == 0 ? pic('w0') : Enter(_pieces[i]!, unit: size.width, child: pic('w$i')),
      );
      Widget shadow(int i) => Positioned.fromRect(
        rect: at(_shadows[i]),
        child: Enter(
          (t) => Pose(fade: span(t, seatLands[i] - 70, 250) * _shade(_arrivals[i](t))),
          child: AnimatedBuilder(
            animation: _bodies[i].clock,
            builder: (_, child) => Opacity(opacity: _shade(_bodies[i].pose), child: child),
            child: pic('s$i'),
          ),
        ),
      );
      Widget guest(int i) => Positioned.fromRect(
        rect: at(_people[i]),
        child: _Guest(
          widget.guests[i].figure,
          place: i,
          body: _bodies[i],
          height: size.height * _people[i].height * _body.height,
        ),
      );
      Rect body(int i) {
        final r = at(_people[i]);
        return Rect.fromLTWH(
          r.left + r.width * _body.left,
          r.top + r.height * _body.top,
          r.width * _body.width,
          r.height * _body.height,
        );
      }

      final tag = _tag;
      return AnimatedOpacity(
        opacity: _ready ? 1 : 0,
        // The opening has its own way of showing it.
        duration: Opening.of(context).value < openingLength ? Duration.zero : Motion.of(context),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            pic('bg'),
            if (widget.fades)
              Positioned(
                left: 0,
                right: 0,
                top: size.height * 0.72,
                bottom: -1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [SeatScene.wall.withValues(alpha: 0), SeatScene.wall],
                    ),
                  ),
                ),
              ),
            Enter(
              _bump,
              origin: const Alignment(0, 0.2),
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  for (final i in _behind) wedge(i),
                  for (final i in _behind) shadow(i),
                  for (final i in _behind) guest(i),
                  AnimatedBuilder(
                    animation: _out,
                    builder: (context, child) {
                      final waiting = _out.value < 1 ? Pose.lerp(_closed, Pose.still, _out.value) : null;
                      return _Slice(waiting: waiting, height: size.height, child: child!);
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [wedge(0), shadow(0), guest(0)],
                    ),
                  ),
                ],
              ),
            ),
            const Positioned.fill(child: Slash(at: 2370, middle: Offset(0.517, 0.37))),
            // Areas that stay put, because whoever you point at hops away from under
            // the pointer. The rows below do the same for everyone else.
            for (final i in [..._behind, 0])
              Positioned.fromRect(
                rect: body(i).inflate(4),
                child: ExcludeSemantics(
                  child: MouseRegion(
                    cursor: widget.guests[i].key == null ? MouseCursor.defer : SystemMouseCursors.click,
                    onEnter: (_) => _point(i),
                    onExit: (_) => _leave(i),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) => _tap(i, d.kind != PointerDeviceKind.mouse),
                    ),
                  ),
                ),
              ),
            if (tag != null)
              if (widget.guests[tag] case SeatGuest(:final name?, :final amount, :final side, :final said))
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomSingleChildLayout(
                      delegate: _BesideHead(
                        widget.tagsBelow
                            ? body(tag).bottomCenter + const Offset(0, 44)
                            : body(tag).topCenter - const Offset(0, 12),
                        widget.seen ?? Offset.zero & size,
                        widget.avoid,
                      ),
                      child: PicturePin(name, amount: amount, side: side, said: said, key: ValueKey(tag)),
                    ),
                  ),
                ),
          ],
        ),
      );
    },
  );
}

class _Slice extends StatelessWidget {
  const _Slice({required this.waiting, required this.height, required this.child});

  /// Where it is before it first slides out, if that is still to come.
  final Pose? waiting;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => AtTime<Pose>(
    pick: (t) => waiting ?? _slice(t),
    builder: (_, p) {
      // Closed, its shadow would fall on the slice beside it, so the right part
      // is kept back until it opens.
      final open = 1 - (p.y / _closed.y).clamp(0.0, 1.0);
      return Transform(
        alignment: Alignment.topCenter,
        transform: p.matrix(height),
        child: ClipRect(
          clipper: _KeepLeft(1 - 0.394 * (1 - open)),
          clipBehavior: open >= 1 ? Clip.none : Clip.hardEdge,
          child: child,
        ),
      );
    },
  );
}

class _KeepLeft extends CustomClipper<Rect> {
  const _KeepLeft(this.share);
  final double share;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-size.width, -size.height * 3, size.width * share, size.height * 2);

  @override
  bool shouldReclip(_KeepLeft old) => old.share != share;
}

/// Lets one figure hop and lean.
class _Body {
  _Body(TickerProvider vsync) : _clock = AnimationController(vsync: vsync, value: 1);
  final AnimationController _clock;
  Moves _how = (_) => Pose.still;

  Animation<double> get clock => _clock;
  Pose get pose => _how(_clock.value);

  void hop(double up, [double turn = 0]) {
    _how = through(0, 1, [
      (0, Pose.still, Curves.easeOut),
      (0.16, const Pose(sx: 1.06, sy: 0.92), Curves.easeOut),
      (0.46, Pose(y: -up, turn: turn, sx: 0.97, sy: 1.05), Curves.easeIn),
      (0.74, const Pose(sx: 1.07, sy: 0.91), Curves.easeOut),
      (1, Pose.still, Curves.linear),
    ]);
    _run(560);
  }

  void lean(double turn) {
    if (_clock.isAnimating) return;
    _how = through(0, 1, [
      (0, Pose.still, Curves.easeInOut),
      (0.3, Pose(turn: turn), Curves.linear),
      (0.62, Pose(turn: turn), Curves.easeInOut),
      (1, Pose.still, Curves.linear),
    ]);
    _run(1500);
  }

  void _run(int ms) {
    _clock.duration = Duration(milliseconds: ms);
    unawaited(_clock.forward(from: 0));
  }

  void dispose() => _clock.dispose();
}

/// How someone gets to their place, and that everyone hops when you land.
Moves _comes(int place) {
  final jolt = through(seatLands[0] + 30 + place * 26, 330, [
    (0, Pose.still, Curves.easeInOut),
    (0.4, Pose(y: -0.1, turn: place.isEven ? 2 : -2), Curves.easeInOut),
    (1, Pose.still, Curves.linear),
  ]);
  return (t) => t < seatLands[0] || place == 0 ? _entrances[place](t) : jolt(t);
}

final _arrivals = [for (var i = 0; i < 5; i++) _comes(i)];

/// The shadow at someone's feet, fainter the higher they are.
double _shade(Pose p) => 1 - 0.6 * (-p.y / 0.16).clamp(0, 1);

/// One figure in its place.
class _Guest extends StatelessWidget {
  const _Guest(this.figure, {required this.place, required this.body, required this.height});
  final int figure, place;
  final _Body body;
  final double height;

  static const _feet = Alignment(0, 0.8333);

  @override
  Widget build(BuildContext context) => Enter(
    _arrivals[place],
    unit: height,
    origin: _feet,
    child: AnimatedBuilder(
      animation: body.clock,
      builder: (_, child) => Transform(transform: body.pose.matrix(height), alignment: _feet, child: child),
      // Someone new takes the place once a balance is settled.
      child: AnimatedSwitcher(
        duration: Motion.enter,
        layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
        child: Image.asset(
          SeatScene._file('$place-$figure'),
          key: ValueKey(figure),
          fit: BoxFit.fill,
          excludeFromSemantics: true,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      ),
    ),
  );
}

/// Holds a tag above [head], moved sideways as far as it takes to stay in the
/// part that shows.
class _BesideHead extends SingleChildLayoutDelegate {
  const _BesideHead(this.head, this.seen, this.avoid);
  final Offset head;
  final Rect seen;
  final List<Rect> avoid;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) => BoxConstraints.loose(Size(seen.width - 28, 60));

  @override
  Offset getPositionForChild(Size size, Size child) {
    final top = math.max(seen.top + 12, math.min(seen.bottom - 10 - child.height, head.dy - child.height));
    var left = seen.left + 14, right = seen.right - 14;
    for (final a in avoid) {
      if (a.top > top + child.height + 10 || a.bottom < top - 10) continue;
      a.center.dx < seen.center.dx ? left = math.max(left, a.right + 14) : right = math.min(right, a.left - 14);
    }
    return Offset(math.max(left, math.min(right - child.width, head.dx - child.width / 2)), top);
  }

  @override
  bool shouldRelayout(_BesideHead old) => old.head != head || old.seen != seen || !listEquals(old.avoid, avoid);
}

/// A white tag pinned to the picture: a few words and an amount.
class PicturePin extends StatelessWidget {
  const PicturePin(this.text, {super.key, this.about, this.amount, this.side = 0, this.said, this.sign});
  final String text;

  /// What it's about, on a line of its own above.
  final String? about;
  final String? amount;

  /// Which way the amount goes, for its colour. Black at zero.
  final int side;

  /// The whole tag in words, for a screen reader.
  final String? said;

  /// A picture in place of the dot.
  final Widget? sign;

  static const _ink = Color(0xFF141213);

  @override
  Widget build(BuildContext context) {
    // White in dark mode as well, so its colours are always those of light mode.
    final tone = side == 0 ? _ink : Palette.light.forAmount(side);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.of(context),
      curve: Motion.curve,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.scale(scale: 0.85 + 0.15 * v, child: child),
      ),
      child: Container(
        height: about == null ? 38 : null,
        padding: EdgeInsets.fromLTRB(
          sign == null ? 14 : 9,
          0,
          17,
          0,
        ).add(about == null ? EdgeInsets.zero : const EdgeInsets.fromLTRB(3, 8, 2, 9)),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(19)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            sign ??
                DecoratedBox(
                  decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
                  child: const SizedBox.square(dimension: 7),
                ),
            SizedBox(width: about == null ? 9 : 11),
            Flexible(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Semantics(
                  label: said,
                  excludeSemantics: said != null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (about case final about?)
                        Text(
                          about,
                          style: Type.small.copyWith(color: Palette.light.muted, fontSize: 13.5, height: 1.3),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text.rich(
                        TextSpan(
                          text: text,
                          children: [
                            if (amount != null)
                              TextSpan(
                                text: ' $amount',
                                style: TextStyle(color: tone),
                              ),
                          ],
                        ),
                        style: Type.small.copyWith(
                          color: _ink,
                          fontWeight: FontWeight.w500,
                          fontSize: Type.wide ? 15.5 : 14.5,
                          height: about == null ? null : 1.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
