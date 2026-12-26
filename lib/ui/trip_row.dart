import 'dart:math' as math;

import '../app/state.dart';
import '../core/money.dart';
import '../data/models.dart';
import 'covers.dart';
import 'first_look.dart';
import 'kit.dart';
import 'opening.dart';

/// The groups used last, as photos in a row on the website's Home, or ways to
/// start one. The photo you point at comes along with the pointer, gets wider and
/// shows its last bills, while the others step aside.
class TripRow extends ConsumerStatefulWidget {
  const TripRow({super.key, required this.count, required this.width, this.gap = 12});
  final int count;

  /// How wide each one is while nobody points at them.
  final double width, gap;

  @override
  ConsumerState<TripRow> createState() => _TripRowState();
}

/// Moves a value to its goal like a spring: quick to start, soft to stop.
class _Pull {
  _Pull([this.x = 0]);
  double x, v = 0;

  /// Returns whether it's still on its way.
  bool to(double goal, double dt, {double stiff = 230, double damp = 21}) {
    v = (v + (goal - x) * stiff * dt) * math.exp(-damp * dt);
    x += v * dt;
    if ((goal - x).abs() + v.abs() * 0.02 > 0.002) return true;
    x = goal;
    v = 0;
    return false;
  }
}

class _Tile {
  _Tile(double width) : w = _Pull(width);

  /// Where the pointer is on it, from 0 to 1 both ways.
  Offset at = const Offset(0.5, 0.5);
  bool over = false;
  Duration since = Duration.zero;

  final _Pull w, x = _Pull(), y = _Pull(), size = _Pull(1), turn = _Pull(), lift = _Pull();
  final _Pull lookX = _Pull(), lookY = _Pull();
  final bills = [_Pull(), _Pull()];
}

class _TripRowState extends ConsumerState<TripRow> with SingleTickerProviderStateMixin {
  late List<_Tile> _tiles = _fresh();
  late final _ticker = createTicker(_tick);
  final _frame = ValueNotifier(0);
  Duration _last = Duration.zero, _now = Duration.zero;

  /// Whether the pointer is on the round button.
  bool _all = false;

  List<_Tile> _fresh() => [for (var i = 0; i < widget.count; i++) _Tile(widget.width)];

  @override
  void didUpdateWidget(TripRow old) {
    super.didUpdateWidget(old);
    if (old.count != widget.count || old.width != widget.width) {
      _ticker.stop();
      _tiles = _fresh();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _point(int i, Offset? at) {
    if (MediaQuery.disableAnimationsOf(context) || Opening.of(context).value < openingLength) return;
    final t = _tiles[i];
    if (at == null) {
      t.over = false;
    } else {
      if (!t.over) t.since = _ticker.isActive ? _now : Duration.zero;
      // Only ever one at a time, however fast the pointer goes.
      for (final o in _tiles) {
        o.over = o == t;
      }
      t.at = Offset(at.dx.clamp(0, 1), at.dy.clamp(0, 1));
    }
    _wake();
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 1 / 60 : math.min(0.032, (now - _last).inMicroseconds / 1e6);
    _last = _now = now;
    final on = _tiles.indexWhere((t) => t.over);
    final w = widget.width, n = _tiles.length;
    final wide = w * (n > 2 ? 1.44 : 1.3), narrow = (w * n - wide) / (n - 1);
    var moving = false;
    void go(_Pull p, double goal, {double stiff = 230, double damp = 21}) =>
        moving = p.to(goal, dt, stiff: stiff, damp: damp) || moving;

    for (final (i, t) in _tiles.indexed) {
      final side = on < 0 || t.over ? 0 : (i - on).sign, far = (i - on).abs() > 1;
      // Back to normal is quicker than away from it.
      final home = on < 0;
      go(
        t.w,
        home
            ? w
            : t.over
            ? wide
            : narrow,
        stiff: home ? 380 : 240,
        damp: home ? 30 : 24,
      );
      go(t.x, t.over ? (t.at.dx - 0.5) * 54 : side * (far ? 6 : 11), stiff: home ? 380 : 230, damp: home ? 28 : 21);
      go(t.y, t.over ? (t.at.dy - 0.5) * 46 : 0, stiff: home ? 380 : 230, damp: home ? 28 : 21);
      go(
        t.size,
        t.over
            ? 1.045
            : side != 0
            ? 0.96
            : 1,
      );
      go(t.turn, side * 1.7);
      go(t.lift, t.over ? 1 : 0);
      go(t.lookX, t.over ? 0.5 - t.at.dx : 0);
      go(t.lookY, t.over ? 0.5 - t.at.dy : 0);
      for (final (k, b) in t.bills.indexed) {
        final out = t.over && now - t.since > Duration(milliseconds: 90 + k * 60);
        go(b, out ? 1 : 0, stiff: out ? 260 : 700, damp: out ? 17 : 40);
        moving = moving || t.over && !out;
      }
    }
    if (!moving) _ticker.stop();
    _frame.value++;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final groups = ref.watch(recentGroupsProvider).where((g) => !g.isDirect).take(widget.count).toList();
    final n = widget.count, gap = widget.gap;
    final cards = [
      for (var i = 0; i < n; i++)
        i < groups.length
            ? _TripTile(groups[i], tile: _tiles[i], frame: _frame, left: i == n - 1, key: ValueKey(groups[i].id))
            // Photos welcome someone new. Next to a group they would only look like another one.
            : groups.isEmpty
            ? _StartTile(startWays[i], tile: _tiles[i], frame: _frame, key: ValueKey(i))
            : _Start(startWays[i - groups.length], key: ValueKey(i)),
    ];
    return SizedBox(
      width: widget.width * n + gap * (n - 1),
      child: AnimatedBuilder(
        animation: _frame,
        builder: (context, _) {
          final order = [for (var i = 0; i < n; i++) i]
            // The one that moves goes over the others.
            ..sort((a, b) => _tiles[a].lift.x.compareTo(_tiles[b].lift.x));
          double from(int i) {
            var x = 0.0;
            for (var k = 0; k < i; k++) {
              x += _tiles[k].w.x + gap;
            }
            return x;
          }

          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (final i in order)
                Positioned(
                  key: ValueKey(i),
                  left: from(i),
                  top: 0,
                  bottom: 0,
                  width: _tiles[i].w.x,
                  // Dealt out of the picture like cards, when the page opens.
                  child: Enter(
                    arrive(
                      Pose.scaled(0.45, x: 640 - i * 150, y: 210 - i * 30, turn: 38 - i * 7),
                      at: 820 + i * 150,
                      ms: 820,
                      curve: const Cubic(0.2, 0.9, 0.25, 1.06),
                      fadeIn: 150,
                    ),
                    // This part stays put and does the listening, so nothing can slip
                    // out from under the pointer.
                    child: MouseRegion(
                      onEnter: (e) => _point(i, _share(e.localPosition, i, context)),
                      onHover: (e) => _point(i, _share(e.localPosition, i, context)),
                      onExit: (_) => _point(i, null),
                      child: _Held(_tiles[i], child: cards[i]),
                    ),
                  ),
                ),
              if (groups.length >= n)
                Positioned(
                  right: widget.width > 220 ? 8 : 0,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Enter(
                      arrive(const Pose.scaled(0), at: 1680, ms: 520, curve: Spring.pop),
                      child: Material(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(20),
                        clipBehavior: Clip.antiAlias,
                        child: Tooltip(
                          message: 'All groups',
                          child: InkWell(
                            onTap: () => context.go('/groups'),
                            onHover: (on) => setState(() => _all = on),
                            child: SizedBox(
                              width: 48,
                              height: 40,
                              child: Center(
                                child: OpeningArrow(open: _all, color: c.ink, size: 20),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Offset _share(Offset p, int i, BuildContext context) {
    final high = (context.findRenderObject()! as RenderBox).size.height;
    return Offset(p.dx / math.max(1, _tiles[i].w.x), p.dy / math.max(1, high));
  }
}

/// Holds a tile where its springs have it.
class _Held extends StatelessWidget {
  const _Held(this.tile, {required this.child});
  final _Tile tile;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = tile, up = t.lift.x.clamp(0.0, 1.2);
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.translationValues(t.x.x, t.y.x, 0)
        ..rotateZ((t.turn.x + t.x.v * 0.009) * math.pi / 180)
        ..scaleByDouble(t.size.x, t.size.x, 1, 1),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: up < 0.01
              ? null
              : [
                  BoxShadow(
                    color: Color.fromRGBO(60, 44, 30, 0.34 * math.min(1, up)),
                    blurRadius: 34 * up,
                    offset: Offset(0, 16 * up),
                  ),
                ],
        ),
        child: child,
      ),
    );
  }
}

class _TripTile extends ConsumerStatefulWidget {
  const _TripTile(this.group, {super.key, required this.tile, required this.frame, required this.left});
  final Group group;
  final _Tile tile;
  final Listenable frame;

  /// Puts the bills on the left, clear of the round button.
  final bool left;

  @override
  ConsumerState<_TripTile> createState() => _TripTileState();
}

/// A photo that lags behind its frame when the pointer moves, for some depth.
class _Deep extends StatelessWidget {
  const _Deep(this.tile, {required this.frame, required this.child});
  final _Tile tile;
  final Listenable frame;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: frame,
    child: Enter(arrive(const Pose.scaled(1.5), at: 900, ms: 1100), child: child),
    builder: (_, child) {
      final size = 1.005 + tile.lift.x * 0.1;
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.translationValues(tile.lookX.x * 16, tile.lookY.x * 12, 0)..scaleByDouble(size, size, 1, 1),
        child: child,
      );
    },
  );
}

class _TripTileState extends ConsumerState<_TripTile> {
  void _open() => context.push('/groups/${widget.group.id}');

  @override
  Widget build(BuildContext context) {
    final g = widget.group, t = widget.tile;
    final book = ref.watch(bookProvider(g.id));
    final bills = [...?book?.entries.where((e) => e.isExpense).take(2)];
    return Said(
      label: coverLabel(book, g),
      onTap: _open,
      child: Press(
        onTap: _open,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: context.c.stage, borderRadius: BorderRadius.circular(26)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _Deep(t, frame: widget.frame, child: FlyingCover(g)),
              const PhotoShade(),
              const WordShade(),
              Positioned(left: 16, right: 12, bottom: 13, child: CoverWords(g, book)),
              for (final (i, e) in bills.indexed)
                Positioned(
                  top: 12.0 + i * 46,
                  left: widget.left ? 12 : null,
                  right: widget.left ? null : 12,
                  child: AnimatedBuilder(
                    animation: widget.frame,
                    child: _BillPill(e),
                    builder: (_, child) {
                      final size = t.bills[i].x;
                      if (size < 0.02) return const SizedBox.shrink();
                      return Transform.scale(
                        alignment: widget.left ? Alignment.centerLeft : Alignment.centerRight,
                        scale: size,
                        child: child,
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BillPill extends StatelessWidget {
  const _BillPill(this.e);
  final Entry e;

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BillPic.entry(e, size: 26),
        const SizedBox(width: 8),
        Text(
          formatMoney(e.amount, e.currency),
          style: Type.small.copyWith(color: const Color(0xFF141213), fontWeight: FontWeight.w500, fontSize: 14.5),
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
        ),
      ],
    ),
  );
}

/// The same as a trip looks, for someone who has none yet.
class _StartTile extends StatelessWidget {
  const _StartTile(this.way, {super.key, required this.tile, required this.frame});
  final StartWay way;
  final _Tile tile;
  final Listenable frame;

  @override
  Widget build(BuildContext context) {
    void open() => context.push(way.to);
    return Said(
      label: way.label,
      onTap: open,
      child: Press(
        onTap: open,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: context.c.stage, borderRadius: BorderRadius.circular(26)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _Deep(tile, frame: frame, child: StartPhoto(way)),
              const PhotoShade(),
              Positioned(left: 14, top: 14, child: PhotoBadge(way.icon)),
              Positioned(
                left: 16,
                right: 12,
                bottom: 14,
                child: Text(way.label, style: Type.strong.copyWith(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Start extends StatelessWidget {
  const _Start(this.way, {super.key});
  final StartWay way;

  @override
  Widget build(BuildContext context) {
    final (:icon, :label, :to, photo: _) = way;
    return Material(
      color: context.c.surface,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(to),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconBadge(icon, size: 40),
              Text(label, style: Type.strong),
            ],
          ),
        ),
      ),
    );
  }
}
