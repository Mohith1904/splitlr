import 'dart:async';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../app/state.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/remind.dart';
import '../core/upi.dart';
import '../data/books.dart';
import '../data/models.dart';
import '../services/pay.dart';
import 'kit.dart';
import 'lock.dart';
import 'mark_paid.dart';
import 'opening.dart';
import 'pay_sheet.dart';
import 'private_actions.dart';
import 'tell.dart';

const kindNames = {Kind.all: 'All', Kind.groups: 'Groups', Kind.solo: 'No group', Kind.personal: 'Personal'};

/// Whose row is open on Home. Closes when the switch moves.
class OpenPerson extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(homeKindProvider);
    return null;
  }

  void toggle(String key) => state = state == key ? null : key;
  void open(String? key) => state = key;
}

final openPersonProvider = NotifierProvider<OpenPerson, String?>(OpenPerson.new);

/// Shows private amounts again, after asking for the PIN if they're locked.
Future<bool> showPrivate(BuildContext context, WidgetRef ref) async {
  if (ref.read(showPrivateProvider)) return true;
  if (ref.read(privateLockedProvider) && !await unlock(context, ref)) return false;
  await ref.read(settingsProvider.notifier).change((s) => s.copyWith(hidePrivate: false));
  return true;
}

/// Everything, bills in groups, bills with one friend, or private debts: how much
/// each comes to, and which one the page shows.
class KindSwitch extends ConsumerWidget {
  const KindSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final now = ref.watch(homeKindProvider);
    final cur = ref.watch(currencyProvider);
    final hidden = !ref.watch(showPrivateProvider);
    final all = {for (final k in Kind.values) k: ref.watch(standingsProvider(k))};

    Future<void> choose(Kind k) async {
      if (k == Kind.personal && hidden && !await showPrivate(context, ref)) return;
      ref.read(homeKindProvider.notifier).show(k);
    }

    Widget words(Kind k, double on) {
      final net = all[k]!.net;
      final tone = Color.lerp(c.muted, c.ink, on)!;
      final amount = k == Kind.personal && hidden
          ? 'Hidden'
          : net == 0
          ? formatMoney(0, cur)
          : formatMoney(wholeMoney(net, cur), cur, plus: true);
      return Semantics(
        label: '${kindNames[k]}, ${amount != 'Hidden' && all[k]!.isEmpty ? 'all settled' : amount}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (k == Kind.personal) ...[
                      Icon(LucideIcons.lock, size: 12, color: tone),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      kindNames[k]!,
                      style: Type.small.copyWith(color: tone, fontWeight: FontWeight.w500, height: 1.2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  amount,
                  style: Type.small.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: net == 0 || k == Kind.personal && hidden ? c.muted : c.forAmount(net),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!largeText(context)) {
      final last = Kind.values.length - 1.0;
      return AtTime<(double, double)?>(
        // During the opening its pill runs back past all four, to show what it does.
        pick: (t) => t >= 2850 || now != Kind.all
            ? null
            : (last * (1 - span(t, 1820, 980, Curves.easeInOutQuart)), span(t, 1640, 190, Curves.easeOutBack)),
        builder: (_, pill) => Segments<Kind>(
          options: [for (final k in Kind.values) (k, kindNames[k]!)],
          value: now,
          pill: pill,
          height: 54,
          color: c.sunken,
          onChanged: choose,
          builder: words,
        ),
      );
    }
    Widget tile(Kind k) => Expanded(
      child: Semantics(
        button: true,
        selected: k == now,
        child: Material(
          color: k == now ? c.lift : c.sunken,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(corner),
            side: k == now ? BorderSide(color: c.ink, width: 1.8) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => choose(k),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: words(k, k == now ? 1 : 0)),
          ),
        ),
      ),
    );
    return Column(
      children: [
        Row(children: [tile(Kind.all), const SizedBox(width: 6), tile(Kind.groups)]),
        const SizedBox(height: 6),
        Row(children: [tile(Kind.solo), const SizedBox(width: 6), tile(Kind.personal)]),
      ],
    );
  }
}

/// Rounded to whole rupees, for a figure you only glance at.
int wholeMoney(int minor, String currency) {
  final unit = Currency.of(currency).unit;
  return (minor / unit).round() * unit;
}

/// What a person's balance comes to, in its own currency when it has only one.
String standingMoney(Standing s, String currency) =>
    s.currency != null ? formatMoney(s.exact.abs(), s.currency!) : '≈ ${formatMoney(s.total.abs(), currency)}';

/// What there is to say about a balance, in a few words, and whether it's late. Null
/// when there is only where it comes from, see [standingPlaces].
(String, bool late)? standingNote(Standing s) {
  final due = s.hasPrivate ? s.private?.nextDue?.$1.event.due : null;
  final late = due != null && due.isBefore(today());
  final only = s.parts.length == 1 ? s.parts.single : null;
  if (due != null && (late || only != null)) return (dueText(due), late);
  if (only?.private case final b?) {
    final open = [for (final sum in b.byCurrency.values) ...sum.open];
    final note = open.length != 1
        ? ''
        : b.loans.firstWhereOrNull((l) => l.id == open.single.event.id)?.note?.trim() ?? '';
    return (note.isEmpty ? partName(only!) : note.split('\n').first, false);
  }
  // Something that costs money, or is about to, matters more than where it's from.
  if (_interestNote(s) case final words?) return (words, false);
  if (only != null && only.kind == Kind.solo) {
    final bills = _openBills(only.book!);
    return (
      switch (bills.length) {
        0 => kindNames[Kind.solo]!,
        1 => bills.single.title,
        final n => '$n bills',
      },
      false,
    );
  }
  return null;
}

/// The bills behind what is open between two people: those since it was last nothing.
List<Entry> _openBills(GroupBook b) {
  var sum = 0;
  final out = <Entry>[];
  for (final e in b.entries.reversed) {
    sum += convertMinor(e.line.net[b.meId] ?? 0, e.currency, b.group.currency, e.rate);
    if (e.isExpense) out.add(e);
    if (sum == 0) out.clear();
  }
  return out;
}

/// Where a balance comes from: `Goa trip, Flat 402`, or `Goa trip +2` when there are
/// more. The [short] one is for narrow columns, the one said [aloud] has no sign in it.
String standingPlaces(Standing s, {bool short = false, bool aloud = false}) {
  final names = [for (final p in s.parts) partName(p)], more = names.length - 1;
  if (names.length <= (short ? 1 : 2)) return names.join(', ');
  return aloud ? '${names.first} and $more more' : '${names.first} +$more';
}

/// What stands under someone's name, for a screen reader: `3 days late, only you see
/// this`.
String standingSaid(Standing s) => [
  standingNote(s)?.$1 ?? standingPlaces(s, aloud: true),
  if (s.hasPrivate) standingIsSecret(s) ? 'only you see this' : 'private',
].join(', ');

/// Interest that comes on top of this, or off it if it goes the other way. Or free time
/// that ends within ten days.
String? _interestNote(Standing s) {
  final sums = [
    for (final MapEntry(key: cur, value: v) in s.interests.entries)
      '${v.sign == s.side ? '+' : '\u2212'} ${formatMoney(v.abs(), cur)}',
  ];
  if (sums.isNotEmpty) return '${sums.join(' ')} interest';
  // What is left has none, or only what is evened out by other interest.
  for (final p in s.parts.where((p) => p.book != null && p.amount.sign == s.side && p.interest == 0)) {
    final from = p.amount < 0 ? p.book!.meId : p.memberId;
    final free = p.book!.interest.open[from]?.firstOrNull?.terms?.freeUntil;
    if (free == null || daysBetween(today(), free) > 10) continue;
    if (p.book!.interestNote(from, extra: 0) case final note?) return note;
  }
  return null;
}

/// Whether what [standingNote] says about someone is for your eyes only.
bool standingIsSecret(Standing s) =>
    s.hasPrivate && (s.parts.length == 1 || (s.private?.nextDue?.$1.event.due?.isBefore(today()) ?? false));

String partName(StandingPart p) => switch (p.kind) {
  Kind.groups => p.book!.group.name,
  final k => kindNames[k]!,
};

/// Everyone you owe, then everyone who owes you, biggest first. Tapping a name
/// opens the rest under it.
class BalancesTile extends ConsumerStatefulWidget {
  const BalancesTile({super.key, this.columns = false, this.cap = 4});

  /// Side by side, on the website.
  final bool columns;

  /// How many people each list starts with.
  final int cap;

  @override
  ConsumerState<BalancesTile> createState() => _BalancesTileState();
}

class _BalancesTileState extends ConsumerState<BalancesTile> {
  final _all = <bool>{};

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final kind = ref.watch(homeKindProvider);
    final cur = ref.watch(currencyProvider);
    final now = ref.watch(standingsProvider(kind));
    final open = ref.watch(openPersonProvider);

    Widget list(bool owe) {
      final people = owe ? now.owe : now.owed;
      // Never hides just one person behind a button as tall as they are.
      final long = people.length > widget.cap + 1;
      // Someone picked on the seat shows even if the list is cut short before them.
      final far = people.indexWhere((s) => s.key == open) >= widget.cap;
      final all = far || _all.contains(owe), more = people.length - widget.cap;
      final shown = long && !all ? people.take(widget.cap).toList() : people;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Enter(
            arrive(const Pose(y: 16, fade: 0), at: owe ? 1700 : 1790, ms: 480),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(owe ? 'You owe' : 'You get', style: Type.strong.copyWith(height: 1.2)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: AtTime<bool>(
                        pick: (t) => t < 3300,
                        builder: (_, counting) {
                          final total = owe ? now.oweTotal : now.owedTotal;
                          final style = Type.amountBig.copyWith(color: c.forAmount(owe ? -total : total));
                          return counting
                              ? _Counting(total, cur, style)
                              : RollingMoney(total, cur, style: style, end: true);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final (i, s) in shown.indexed)
            _PersonRow(
              s,
              key: ValueKey(s.key),
              // Rows whose owner isn't on the seat follow once everyone is there.
              arrives: Opening.landsOf(context)[s.key] ?? 2300 + (i + (owe ? 0 : 1)) * 110,
              open: open == s.key,
              onTap: () => ref.read(openPersonProvider.notifier).toggle(s.key),
            ),
          if (long)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Enter(
                arrive(const Pose(fade: 0), at: 2760, ms: 400),
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: c.muted,
                    overlayColor: Colors.transparent,
                    textStyle: Type.smallStrong,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () {
                    if (far) ref.read(openPersonProvider.notifier).open(null);
                    setState(() => all ? _all.remove(owe) : _all.add(owe));
                  },
                  iconAlignment: IconAlignment.end,
                  icon: _Turning(open: all),
                  label: Text(all ? 'Less' : '$more more', semanticsLabel: all ? 'Show fewer' : 'Show $more more'),
                ),
              ),
            ),
        ],
      );
    }

    final left = now.missing.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Text('${now.missing.join(', ')} not counted yet', style: Type.small.copyWith(color: c.muted)),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Only what there is: no list without people.
        if (now.isEmpty)
          Enter(
            arrive(const Pose(y: 10, fade: 0), at: 1700),
            child: const Padding(padding: EdgeInsets.fromLTRB(12, 2, 12, 14), child: SettledWords()),
          )
        else if (widget.columns)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Section(child: list(true))),
              const SizedBox(width: 26),
              Expanded(child: Section(child: list(false))),
            ],
          )
        else ...[
          if (now.owe.isNotEmpty) list(true),
          if (now.owe.isNotEmpty && now.owed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
              child: ColoredBox(color: c.ink.withValues(alpha: 0.16), child: const SizedBox(height: 1)),
            ),
          if (now.owed.isNotEmpty) list(false),
        ],
        ?left,
        if (kind == Kind.personal) const _PersonalFoot(),
      ],
    );
  }
}

/// Under the private debts: where to add one, and a way to put them out of sight.
class _PersonalFoot extends ConsumerWidget {
  const _PersonalFoot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final style = TextButton.styleFrom(
      textStyle: Type.smallStrong,
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        children: [
          TextButton(style: style, onPressed: () => context.push('/private/add'), child: const Text('Add one')),
          TextButton(style: style, onPressed: () => context.push('/private'), child: const Text('See all')),
          TextButton.icon(
            style: style.copyWith(foregroundColor: WidgetStatePropertyAll(c.muted)),
            onPressed: () => ref.read(settingsProvider.notifier).change((s) => s.copyWith(hidePrivate: true)),
            icon: const Icon(LucideIcons.eyeOff, size: 17),
            label: const Text('Hide', semanticsLabel: 'Hide personal debts from Home'),
          ),
        ],
      ),
    );
  }
}

/// An amount whose digits change one after the other.
class RollingMoney extends StatelessWidget {
  const RollingMoney(
    this.minor,
    this.currency, {
    super.key,
    this.style,
    this.after = '',
    this.before = '',
    this.end = false,
  });
  final int minor;
  final String currency;
  final TextStyle? style;
  final String before, after;
  final bool end;

  @override
  Widget build(BuildContext context) =>
      ChangingText('$before${formatMoney(minor, currency)}$after', style: style, end: end);
}

/// A total counting up during the opening. It has the width it will end with from
/// the start, so nothing around it has to make room.
class _Counting extends StatelessWidget {
  const _Counting(this.total, this.currency, this.style);
  final int total;
  final String currency;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _CountPainter(
        Opening.of(context),
        (share) => formatMoney(wholeMoney((total * share).round(), currency), currency),
        DefaultTextStyle.of(context).style.merge(style),
        MediaQuery.textScalerOf(context),
      ),
      child: Opacity(opacity: 0, child: Text(formatMoney(total, currency), style: style)),
    ),
  );
}

class _CountPainter extends CustomPainter {
  _CountPainter(this.clock, this.words, this.style, this.scaler) : super(repaint: clock);
  final ValueListenable<double> clock;
  final String Function(double share) words;
  final TextStyle style;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final text = TextPainter(
      text: TextSpan(text: words(span(clock.value, 1700, 1600, Curves.easeOutCubic)), style: style),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
    )..layout();
    text
      ..paint(canvas, Offset(size.width - text.width, 0))
      ..dispose();
  }

  @override
  bool shouldRepaint(_CountPainter old) => old.clock != clock || old.style != style || old.scaler != scaler;
}

class _PersonRow extends ConsumerStatefulWidget {
  const _PersonRow(this.s, {super.key, required this.open, required this.onTap, required this.arrives});
  final Standing s;
  final bool open;

  /// When it comes in during the opening.
  final double arrives;
  final VoidCallback onTap;

  @override
  ConsumerState<_PersonRow> createState() => _PersonRowState();
}

class _PersonRowState extends ConsumerState<_PersonRow> {
  bool _paid = false;
  Timer? _then, _show;

  @override
  void dispose() {
    _then?.cancel();
    _show?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(_PersonRow old) {
    super.didUpdateWidget(old);
    if (widget.open && !old.open) _show = Timer(Motion.of(context) + const Duration(milliseconds: 60), _bringUp);
  }

  /// What opened may lie behind the bar at the bottom.
  void _bringUp() {
    final scroll = mounted ? Scrollable.maybeOf(context)?.position : null;
    final box = mounted ? context.findRenderObject() : null;
    if (scroll == null || box is! RenderBox) return;
    final low = box.localToGlobal(Offset(0, box.size.height)).dy;
    // The bar counts as padding here already.
    final end = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).bottom - 8;
    if (low <= end) return;
    unawaited(
      scroll.animateTo(
        math.min(scroll.pixels + low - end, scroll.maxScrollExtent),
        duration: Motion.enter,
        curve: Motion.curve,
      ),
    );
  }

  /// Shows the tick for a moment before the row leaves the list.
  void _markPaid(String money, {bool all = false}) {
    if (_paid) return;
    setState(() => _paid = true);
    final still = MediaQuery.disableAnimationsOf(context);
    _then = Timer(Duration(milliseconds: still ? 0 : 480), () {
      if (!mounted) return;
      attempt(() async {
        try {
          await markPaid(context, widget.s, money, all: all);
        } finally {
          if (mounted) setState(() => _paid = false);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = widget.s;
    final at = widget.arrives;
    final size = Type.wide ? 40.0 : 46.0;
    final inset = 12 + size + 14;
    final cur = ref.watch(currencyProvider);
    final money = standingMoney(s, cur);
    final about = standingNote(s), late = about?.$2 ?? false;
    final big = largeText(context);
    final amount = Text(money, style: Type.amount.copyWith(color: s.side < 0 ? c.orange : c.jade));

    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.name, style: Type.strong.copyWith(height: 1.2), maxLines: big ? 2 : 1, overflow: TextOverflow.ellipsis),
        Text.rich(
          TextSpan(
            children: [
              if (standingIsSecret(s)) _lock(late ? c.orange : c.muted),
              TextSpan(text: about?.$1 ?? standingPlaces(s, short: Type.wide)),
            ],
          ),
          style: Type.small.copyWith(color: late ? c.orange : c.muted, fontWeight: late ? FontWeight.w500 : null),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (big) amount,
      ],
    );

    return AnimatedOpacity(
      opacity: _paid ? 0.45 : 1,
      duration: Motion.of(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Said(
            expanded: widget.open,
            label: '${s.name}, ${s.side < 0 ? 'you owe' : 'owes you'} $money, ${standingSaid(s)}',
            onTap: widget.onTap,
            child: Material(
              color: widget.open ? c.sunken : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: widget.onTap,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: Type.wide ? 54 : 66),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Row(
                      children: [
                        Enter(
                          arrive(const Pose.scaled(0, turn: -40), at: at - 60, ms: 560, curve: Spring.pop),
                          child: Avatar(s.name, photoUrl: s.photoUrl, size: size),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Enter(arrive(const Pose(x: -16, fade: 0), at: at + 40, ms: 420), child: words),
                        ),
                        const SizedBox(width: 10),
                        if (!big) Enter(arrive(const Pose(x: 18, fade: 0), at: at + 90, ms: 420), child: amount),
                        const SizedBox(width: 12),
                        Enter(
                          arrive(const Pose(fade: 0), at: at + 150, ms: 300),
                          child: _Turning(open: widget.open),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: Motion.of(context, leaving: !widget.open),
            curve: Motion.curve,
            alignment: Alignment.topCenter,
            child: widget.open
                ? Padding(
                    // The link at the end brings room below it along.
                    padding: EdgeInsets.fromLTRB(big ? 12 : inset, 6, 12, 4),
                    child: _Details(s, money: money, paid: _paid, onPaid: _markPaid),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// The small lock in front of what only you see.
WidgetSpan _lock(Color color) => WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: Padding(
    padding: const EdgeInsets.only(right: 4),
    child: Icon(LucideIcons.lock, size: 13, color: color),
  ),
);

/// An arrow that points up while what's under it is open.
class _Turning extends StatelessWidget {
  const _Turning({required this.open});
  final bool open;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: open ? 0.5 : 0,
    duration: Motion.of(context, leaving: !open),
    curve: Motion.curve,
    child: Icon(LucideIcons.chevronDown, size: 17, color: context.c.muted.withValues(alpha: 0.7)),
  );
}

/// Pays them back, see [payStanding].
class PayButton extends StatelessWidget {
  const PayButton(this.s, {super.key, this.style, this.onPaid});
  final Standing s;
  final ButtonStyle? style;

  /// Marks it as paid, for a row that has a way of its own to do that.
  final void Function(String money, {bool all})? onPaid;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: style,
    onPressed: () => payStanding(context, s, onPaid: onPaid),
    child: hasPayApps
        ? Semantics(label: 'Pay by UPI', excludeSemantics: true, child: const OneLine('Pay'))
        : const OneLine('Show QR'),
  );
}

/// Asks for the money back.
class RemindButton extends ConsumerWidget {
  const RemindButton(this.s, {super.key, this.style});
  final Standing s;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FilledButton(
    style: style,
    onPressed: () => remindStanding(context, ref, s),
    child: Semantics(label: 'Send a reminder', excludeSemantics: true, child: const OneLine('Remind')),
  );
}

/// What of [s] can be paid by UPI: only what you owe in rupees. Null if that is nothing.
Standing? _inRupees(Standing s) {
  if (s.currency == 'INR') return s.whole < 0 ? s : null;
  final parts = [
    for (final p in s.parts)
      if (p.currency == 'INR') p,
  ];
  final rest = Standing(
    key: s.key,
    name: s.name,
    parts: parts,
    total: parts.fold(0, (a, p) => a + p.amount),
    friend: s.friend,
    private: s.private,
  );
  return parts.isNotEmpty && rest.whole < 0 ? rest : null;
}

/// Whether there is something to pay by UPI, and a way: their ID, or a number on a phone
/// that has payment apps.
bool canPayStanding(Standing s) =>
    (s.upiId != null || hasPayApps && upiNumber(s.person?.phone) != null) && _inRupees(s) != null;

/// Opens a payment app, or shows a code to scan, and records it once you say it's paid.
Future<void> payStanding(BuildContext context, Standing s, {void Function(String money, {bool all})? onPaid}) async {
  final rupees = _inRupees(s);
  if (rupees == null) return;
  final amount = -rupees.whole, money = formatMoney(amount, 'INR');
  final paid = await paySheet(context, name: s.name, upiId: s.upiId, phone: s.person?.phone, amount: amount);
  if (!paid || !context.mounted) return;
  if (onPaid != null && rupees == s) return onPaid(money, all: true);
  attempt(() => markPaid(context, rupees, money, all: true));
}

/// A message asking for the money back, for you to send yourself.
Future<void> remindStanding(BuildContext context, WidgetRef ref, Standing s) async {
  final only = s.parts.length == 1 ? s.parts.single : null;
  if (only?.private case final book?) return remindSheet(context, ref, book);
  final owed = {
    for (final e in s.sums.entries)
      if (e.value > 0) e.key: e.value,
  };
  final first = s.currency == null ? owed.entries.firstOrNull : null;
  // Someone who isn't here yet gets a link to look at it, if there is one quickly.
  final outside = s.parts
      .where((p) => p.amount > 0 && !(p.book?.group.members[p.memberId]?.joined ?? true))
      .firstOrNull
      ?.book
      ?.group;
  final link = outside == null
      ? null
      : await linkInto(ProviderScope.containerOf(context), outside, wait: const Duration(seconds: 2));
  if (!context.mounted) return;
  return messageSheet(
    context,
    phone: s.person?.phone,
    text: reminderText(
      link: link,
      name: s.name,
      // What you owe in interest yourself comes off without a word.
      amount: first != null
          ? first.value
          : s.currency == null
          ? s.total
          : s.interest < 0 && s.whole > 0
          ? s.whole
          : s.exact,
      currency: first?.key ?? s.currency ?? ref.read(currencyProvider),
      also: first == null ? const {} : ({...owed}..remove(first.key)),
      reason: only?.kind == Kind.groups ? partName(only!) : null,
      interest: math.max(0, s.interest),
      terms: only?.book?.interest.open[only.memberId]?.firstOrNull?.terms,
      upiId: ref.read(profileProvider).value?.upiId,
    ),
  );
}

/// How a balance adds up, and what to do about it.
class _Details extends ConsumerWidget {
  const _Details(this.s, {required this.money, required this.paid, required this.onPaid});
  final Standing s;
  final String money;
  final bool paid;
  final void Function(String money, {bool all}) onPaid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final first = s.name.split(' ').first;
    final owe = s.side < 0;
    final person = s.person;
    final upi = s.upiId;
    final quiet = Type.small.copyWith(color: c.muted, fontSize: 14.5);
    final link = TextButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 40),
      textStyle: Type.smallStrong.copyWith(fontSize: 14.5),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );

    final done = FilledButton.styleFrom(
      shape: const StadiumBorder(),
      minimumSize: const Size(64, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: Type.button.copyWith(fontSize: 15.5),
    );
    final quietButton = OutlinedButton.styleFrom(
      minimumSize: const Size(64, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: Type.button.copyWith(fontSize: 15.5),
    );
    final settle = Swap(
      child: Row(
        key: ValueKey(paid),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (paid) ...[const Icon(LucideIcons.check, size: 18), const SizedBox(width: 6)],
          Flexible(
            child: OneLine(
              owe
                  ? paid
                        ? 'Paid'
                        : "I've paid"
                  : paid
                  ? 'Got it'
                  : 'They paid',
            ),
          ),
        ],
      ),
    );
    final canPay = owe && canPayStanding(s);
    void mark() => onPaid(money);
    final buttons = [
      if (canPay) PayButton(s, style: done, onPaid: onPaid) else if (!owe) RemindButton(s, style: done),
      if (canPay || !owe)
        OutlinedButton(style: quietButton, onPressed: mark, child: settle)
      else
        FilledButton(style: done, onPressed: mark, child: settle),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.parts.length > 1)
          for (final p in s.parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (p.kind == Kind.personal) _lock(c.muted),
                          TextSpan(
                            text: partName(p),
                            semanticsLabel: p.kind == Kind.personal ? 'Personal, only you see this' : null,
                          ),
                        ],
                      ),
                      style: quiet,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    // Only worth a sign when some go the other way.
                    formatMoney(
                      s.parts.every((q) => q.amount.sign == p.amount.sign) ? p.amount.abs() : p.amount,
                      p.currency,
                      plus: true,
                    ).replaceFirst(s.parts.every((q) => q.amount.sign == p.amount.sign) ? '+' : '\u0000', ''),
                    style: quiet,
                  ),
                ],
              ),
            ),
        if (owe && upi != null)
          Row(
            children: [
              Expanded(
                child: Text(upi, style: quiet, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              CopyWord(upi, style: link),
            ],
          )
        else if (owe && person != null && s.currency == 'INR')
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: link.copyWith(foregroundBuilder: alwaysLined),
              onPressed: () => editPersonSheet(context, person),
              child: Text('Add UPI ID', semanticsLabel: "Add $first's UPI ID"),
            ),
          ),
        const SizedBox(height: 4),
        if (largeText(context))
          for (final b in buttons) Padding(padding: const EdgeInsets.only(top: 8), child: b)
        else
          Row(
            children: [
              for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: b)],
            ],
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: TextButton.icon(
              style: link.copyWith(foregroundColor: WidgetStatePropertyAll(c.muted)),
              onPressed: () => context.push('/people/${s.key}'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(LucideIcons.chevronRight, size: 16),
              label: Text('See all', semanticsLabel: 'Everything with $first'),
            ),
          ),
        ),
      ],
    );
  }
}
