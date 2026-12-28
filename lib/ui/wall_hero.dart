import 'dart:math' as math;

import '../app/state.dart';
import '../core/figures.dart';
import '../core/money.dart';
import 'figures.dart';
import 'kit.dart';

/// Someone's figure in front of a studio wall, beside the amount between you:
/// a rust wall when you owe them, a green one when they owe you.
class WallHero extends ConsumerWidget {
  const WallHero({
    super.key,
    required this.name,
    required this.tone,
    required this.line,
    required this.amount,
    this.said,
    this.photoUrl,
    this.notes = const [],
    this.lock = false,
    this.buttons = const [],
    this.big = false,
    this.corner,
  });

  final String name;
  final String? photoUrl;

  /// Above zero when they owe you, below when you owe them.
  final int tone;

  /// Over the amount. Empty when the amount says it all.
  final String line;

  /// The [line] in full for a screen reader, where the page's title says who it is.
  final String? said;
  final String amount;
  final List<String> notes;

  /// Only you see this.
  final bool lock;
  final List<Widget> buttons;

  /// For the website.
  final bool big;
  final Widget? corner;

  static final solid = FilledButton.styleFrom(
    shape: const StadiumBorder(),
    backgroundColor: Colors.white,
    foregroundColor: const Color(0xFF141213),
    minimumSize: const Size(64, 50),
    padding: const EdgeInsets.symmetric(horizontal: 18),
  );
  static final clear = OutlinedButton.styleFrom(
    foregroundColor: Colors.white,
    side: const BorderSide(color: Color(0x99FFFFFF), width: 1.5),
    minimumSize: const Size(64, 50),
    padding: const EdgeInsets.symmetric(horizontal: 18),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figure = figureFor(name, ref.watch(figuresProvider)), own = hasPhoto(ref, photoUrl);
    final room = big ? 216.0 : 204.0;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (line.isNotEmpty) ...[
          Text(
            line,
            semanticsLabel: said,
            style: Type.strong.copyWith(color: Colors.white),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
        ],
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(amount, style: Type.huge.copyWith(color: Colors.white, fontSize: 44), maxLines: 1),
        ),
        const SizedBox(height: 4),
        for (final (i, n) in notes.indexed)
          Row(
            children: [
              if (lock && i == 0) ...[
                const Icon(LucideIcons.lock, size: 14, color: Colors.white, semanticLabel: 'Only you see this'),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  n,
                  style: Type.small.copyWith(color: Colors.white.withValues(alpha: 0.9)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      ],
    );
    final who = Tooltip(
      message: 'Change picture',
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        label: 'Change picture',
        onTap: () => chooseFigure(context, ref, name),
        child: Press(
          onTap: () => chooseFigure(context, ref, name),
          child: !own
              ? Image.asset(
                  'assets/art/people/$figure-full.webp',
                  fit: BoxFit.fitHeight,
                  excludeFromSemantics: true,
                  filterQuality: FilterQuality.medium,
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 14, 30),
                  child: Avatar(name, photoUrl: photoUrl, size: 104),
                ),
        ),
      ),
    );

    final scene = ConstrainedBox(
      constraints: BoxConstraints(minHeight: room),
      child: Stack(
        children: [
          Positioned(right: big ? 40 : 8, bottom: 0, height: own ? null : room * (big ? 0.94 : 0.95), child: who),
          Padding(
            padding: big ? const EdgeInsets.fromLTRB(28, 24, 190, 24) : const EdgeInsets.fromLTRB(22, 20, 138, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Read on their own, not as part of the button beside them or a heading below.
                Semantics(container: true, child: words),
                if (big && buttons.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Wrap(spacing: 8, runSpacing: 8, children: buttons),
                ],
              ],
            ),
          ),
          if (corner != null) Positioned(right: 10, top: 10, child: corner!),
        ],
      ),
    );
    return StudioWall(
      tone: tone,
      child: big || buttons.isEmpty
          ? scene
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                scene,
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: largeText(context)
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(height: 8), b],
                          ],
                        )
                      : Row(
                          children: [
                            for (final (i, b) in buttons.indexed) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(child: b),
                            ],
                          ],
                        ),
                ),
              ],
            ),
    );
  }
}

/// A friend there's nothing open with: who it is, and a few quiet words. There's no wall and
/// there are no big letters, because there's nothing to do about it.
class QuietHero extends ConsumerWidget {
  const QuietHero({
    super.key,
    required this.name,
    this.photoUrl,
    this.words = 'All settled',
    this.named = false,
    this.actions = const [],
  });

  final String name;
  final String? photoUrl;

  /// Has a tick in front when it's about being settled.
  final String words;

  /// Whether it says the name as well, on a page without a title.
  final bool named;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = name.split(' ').first;
    void change() => chooseFigure(context, ref, name);
    // With large text they go below.
    final under = largeText(context) && actions.isNotEmpty;
    final who = Row(
      children: [
        Said(
          label: 'Change the picture of $first',
          onTap: change,
          child: Press(
            onTap: change,
            child: Avatar(name, photoUrl: photoUrl, size: 52),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          // Read on its own, not as part of the button beside it.
          child: Semantics(
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (named) ...[OneLine(name, style: Type.heading), const SizedBox(height: 2)],
                if (words == 'All settled')
                  SettledWords.said(words, said: named ? null : '$words with $first')
                else
                  Text(
                    words,
                    // The name stands in front of it, or in the page's title.
                    semanticsLabel: named ? null : '$words with $first',
                    style: Type.strong.copyWith(color: context.c.muted),
                  ),
              ],
            ),
          ),
        ),
        if (!under) ...actions,
      ],
    );
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: !under
          ? who
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                who,
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
            ),
    );
  }
}

/// You and a friend in front of the wall, and what is on its way from one to the
/// other: a green wall when it comes to you, a rust one when it's yours to pay.
class PassWall extends ConsumerWidget {
  /// The [amounts] for what is open, to the last unit: one line for each way round, like
  /// `₹700 + \$20`.
  static List<(String, int)> of(Map<String, int> sums) => [
    for (final side in const [1, -1])
      if ([
            for (final e in sums.entries)
              if (e.value.sign == side) formatMoney(e.value.abs(), e.key),
          ]
          case final all when all.isNotEmpty)
        (all.join(' + '), side),
  ];

  const PassWall({
    super.key,
    required this.name,
    required this.tone,
    required this.amounts,
    required this.said,
    this.photoUrl,
    this.notes = const [],
  });

  final String name;
  final String? photoUrl;

  /// Above zero when they owe you, below when you owe them.
  final int tone;

  /// Mostly one. Two when it goes both ways, in different currencies. Each with its
  /// direction: above zero when it comes to you.
  final List<(String, int)> amounts;

  /// All of it in words, for a screen reader.
  final String said;
  final List<String> notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final given = ref.watch(figuresProvider);
    final me = ref.watch(meProvider);
    final mine = ref.watch(profileProvider).value?.name ?? me.name;
    final style = Type.strong.copyWith(color: Colors.white);
    Widget figure(String who, String? photo, double height) => Said(
      label: 'Change the picture of ${who == mine ? 'you' : who}',
      onTap: () => chooseFigure(context, ref, who),
      child: Press(
        onTap: () => chooseFigure(context, ref, who),
        child: !hasPhoto(ref, photo)
            ? Image.asset(
                'assets/art/people/${figureFor(who, given)}-full.webp',
                height: height,
                fit: BoxFit.fitHeight,
                excludeFromSemantics: true,
                filterQuality: FilterQuality.medium,
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 34),
                child: Avatar(who, photoUrl: photo, size: height * 0.5),
              ),
      ),
    );
    final theirWord = Text(name.split(' ').first, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    final yourWord = Text('You', style: style);
    // Whoever pays stands on the left.
    final paying = tone < 0;
    return StudioWall(
      tone: tone,
      child: SizedBox(
        height: largeText(context) ? 262 : 222,
        child: LayoutBuilder(
          builder: (context, box) {
            final side = box.maxWidth > 500 ? 48.0 : 14.0;
            // On a narrow phone they make room for the amount.
            final height = math.min(168.0, box.maxWidth * 0.47), room = side + height * 0.58;
            final them = figure(name, photoUrl, height), you = figure(mine, me.photoUrl, height);
            return Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(left: side, bottom: 0, child: paying ? you : them),
                Positioned(right: side, bottom: 0, child: paying ? them : you),
                Positioned(
                  left: side + 6,
                  top: 16,
                  width: 100,
                  child: ExcludeSemantics(child: paying ? yourWord : theirWord),
                ),
                Positioned(
                  right: side + 6,
                  top: 16,
                  width: 100,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ExcludeSemantics(child: paying ? theirWord : yourWord),
                  ),
                ),
                Positioned(
                  top: 48,
                  left: room,
                  right: room,
                  child: Semantics(
                    label: [said, ...notes].join('. '),
                    excludeSemantics: true,
                    child: Column(
                      children: [
                        for (final (amount, way) in amounts) ...[
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              amount,
                              maxLines: 1,
                              style: Type.huge.copyWith(
                                color: Colors.white,
                                fontSize: amounts.length == 1 ? 36 : 26,
                                height: 1.05,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            // Whoever pays stands on the left, unless both do.
                            child: Transform.flip(
                              flipX: tone == 0 && way < 0,
                              child: const SizedBox(width: 112, height: 12, child: CustomPaint(painter: _LongArrow())),
                            ),
                          ),
                        ],
                        for (final n in notes)
                          Text(
                            n,
                            textAlign: TextAlign.center,
                            style: Type.small.copyWith(color: Colors.white.withValues(alpha: 0.92)),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LongArrow extends CustomPainter {
  const _LongArrow();

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, x = size.width;
    canvas.drawPath(
      Path()
        ..moveTo(0, y)
        ..lineTo(x, y)
        ..moveTo(x - 6, y - 5)
        ..lineTo(x, y)
        ..lineTo(x - 6, y + 5),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LongArrow old) => false;
}
