import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../core/dates.dart';
import '../core/interest.dart';
import '../core/money.dart';
import 'group_settings.dart' show SwitchRow;
import 'kit.dart';
import 'parts.dart';

/// Asks until when something is free, and what it costs after that. Null when
/// it's closed without choosing, and a record with null in it for no interest.
///
/// [from] is the day the free time is counted from. [amount] is what someone
/// would owe, for the example. [told] says who will hear about it.
Future<(Terms?,)?> pickTerms(
  BuildContext context, {
  required DateTime from,
  required int amount,
  required String currency,
  Terms? now,
  UsualTerms? usual,
  DateTime? due,
  bool private = false,
  String? told,
}) async {
  final start = usual?.startingOn(from);
  final picked = await showSheet<(_Choice?,)>(
    context,
    (_) => _InterestSheet(
      from: from,
      amount: amount,
      currency: currency,
      due: due,
      private: private,
      now: now,
      note: told,
      first: _Choice(
        until: now?.freeUntil ?? start?.freeUntil ?? due ?? addMonths(from, 1),
        rate: now?.rate ?? start?.rate ?? 2,
        monthly: now?.monthly ?? start?.monthly ?? true,
      ),
    ),
  );
  if (picked == null) return null;
  final c = picked.$1;
  return (c == null ? null : Terms(freeUntil: c.until, rate: c.rate, monthly: c.monthly),);
}

/// The same for all new bills in a group. [open] is how many are there already
/// and not paid, which can have it too, from today on.
Future<(UsualTerms?, bool also)?> pickUsualTerms(
  BuildContext context, {
  required String currency,
  UsualTerms? now,
  int open = 0,
}) async {
  final from = today();
  var also = open > 0;
  final picked = await showSheet<(_Choice?,)>(
    context,
    (_) => _InterestSheet(
      from: from,
      open: open,
      onAlso: (v) => also = v,
      amount: 1000 * Currency.of(currency).unit,
      currency: currency,
      usual: true,
      now: now?.startingOn(from),
      note: 'Everyone is told. Any bill can still be different.',
      first: _Choice(
        until: now?.until ?? addDays(from, now?.freeDays ?? 30),
        oneDay: now?.until != null,
        rate: now?.rate ?? 2,
        monthly: now?.monthly ?? true,
      ),
    ),
  );
  if (picked == null) return null;
  final c = picked.$1;
  return (
    c == null
        ? null
        : c.oneDay
        ? UsualTerms(until: c.until, rate: c.rate, monthly: c.monthly)
        : UsualTerms(freeDays: daysBetween(from, c.until), rate: c.rate, monthly: c.monthly),
    also,
  );
}

class _Choice {
  const _Choice({required this.until, required this.rate, required this.monthly, this.oneDay = false});
  final DateTime until;
  final double rate;
  final bool monthly;

  /// For a group: the same day for every bill, not some days for each.
  final bool oneDay;
}

class _InterestSheet extends StatefulWidget {
  const _InterestSheet({
    required this.from,
    required this.amount,
    required this.currency,
    required this.first,
    this.now,
    this.due,
    this.note,
    this.usual = false,
    this.private = false,
    this.open = 0,
    this.onAlso,
  });
  final DateTime from;
  final int amount;
  final String currency;
  final _Choice first;

  /// What it has already.
  final Terms? now;
  final DateTime? due;
  final String? note;
  final bool usual, private;
  final int open;
  final ValueChanged<bool>? onAlso;

  @override
  State<_InterestSheet> createState() => _InterestSheetState();
}

/// Where the free time ends. In a group that can be one day for all bills.
typedef _End = (DateTime day, bool all);

class _InterestSheetState extends State<_InterestSheet> {
  late _End _end = (widget.first.until, widget.first.oneDay);

  /// What it was before, or a day that was picked. The knob can go back to it.
  late _End _own = _end;
  late double _rate = widget.first.rate;
  late bool _monthly = widget.first.monthly;
  late bool _also = widget.open > 0;

  DateTime get _until => _end.$1;

  /// A month is 30 days when it's counted for each bill on its own.
  DateTime _month(int n) => widget.usual ? addDays(widget.from, 30 * n) : addMonths(widget.from, n);

  /// Everywhere the knob stops, soonest first.
  List<_End> get _ends {
    final from = widget.from, due = widget.due;
    return {
      if (widget.private && !_own.$1.isBefore(from)) (from, false),
      for (final n in const [1, 2]) (addDays(from, 7 * n), false),
      for (final n in const [1, 2, 3]) (_month(n), false),
      if (due != null && due.isAfter(from)) (due, false),
      _own,
    }.toList()..sort((a, b) => a.$1.compareTo(b.$1));
  }

  /// It costs something from the first day on.
  bool _never(_End end) => (widget.private || widget.usual) && !end.$2 && !end.$1.isAfter(widget.from);

  /// `1 month free`
  String _words(_End end) {
    final (day, all) = end;
    if (all) return 'Free until ${shortDay(day)}';
    if (_never(end)) return 'No free time';
    final from = widget.from, days = daysBetween(from, day);
    if (days <= 0) return days == 0 ? 'Free today' : 'Was free';
    if (day == widget.due) return "Free until it's due";
    final months = widget.usual ? days ~/ 30 : (day.year - from.year) * 12 + day.month - from.month;
    final (n, what) = _month(months) == day
        ? (months, 'month')
        : days % 7 == 0
        ? (days ~/ 7, 'week')
        : (days, 'day');
    return '$n $what${n == 1 ? '' : 's'} free';
  }

  String _said(_End end) => end.$2
      ? '${_words(end)} for every bill'
      : _never(end)
      ? _words(end)
      : '${_words(end)}, ${shortDay(end.$1)}';

  /// Once it has started it can only get easier for whoever has to pay, or they
  /// would owe more for days that have gone by.
  bool get _started => !widget.private && !widget.usual && (widget.now?.overOn(today()) ?? false);
  bool get _onlyLess => _started && dayKey(widget.now!.freeUntil) == dayKey(_until);

  double get _limit => Terms.most(monthly: _monthly, private: widget.private);
  double get _most => _onlyLess ? math.min(_per(widget.now!, monthly: _monthly), _limit) : _limit;

  /// Two percent a month is the same as 24 a year.
  double _per(Terms t, {required bool monthly}) {
    if (t.monthly == monthly) return t.rate;
    final rate = ((monthly ? t.rate / 12 : t.rate * 12) * 100).roundToDouble() / 100;
    return rate.clamp(0.01, Terms.most(monthly: monthly, private: widget.private));
  }

  /// People say two percent and mean a month. Only your own notes can have a
  /// yearly rate, for loans that were written down like that.
  bool get _years => widget.private || !widget.first.monthly;

  Future<void> _pickDay() async {
    // Shared bills can only start to cost something from now on.
    final first = widget.private ? widget.from : addDays(today(), 1);
    final d = await pickDate(context, _until.isBefore(first) ? first : _until, first: first);
    if (d != null) setState(() => _end = _own = (d, widget.usual));
  }

  Future<void> _typeRate() async {
    double? read(String v) => double.tryParse(v.replaceAll('%', '').replaceAll(',', '.').trim());
    final most = _most;
    final limit = rateWords(most, monthly: _monthly);
    final text = await askText(
      context,
      title: 'Interest',
      label: _monthly ? 'Percent a month' : 'Percent a year',
      helper: _onlyLess ? 'It has started, so at most $limit' : 'At most $limit',
      initial: '$_rate'.replaceFirst(RegExp(r'\.0$'), ''),
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      action: 'Set',
      check: (v) => switch (read(v)) {
        final r? when r > 0 && r <= most => null,
        _ => 'Enter a number up to ${limit.split('%').first}',
      },
    );
    if (text != null) setState(() => _rate = read(text)!);
  }

  Terms get _terms => Terms(freeUntil: _until, rate: _rate, monthly: _monthly);

  /// What it comes to on [day], counted by the same code that does it for real.
  String _sum(DateTime day) {
    final sum = Owing(interestStep(widget.currency), aside: !widget.private)
      ..open(OpenPart('x', widget.amount, _until, _terms))
      ..growBetween(_until, day);
    return formatMoney(sum.total, widget.currency);
  }

  @override
  Widget build(BuildContext context) {
    if (_rate > _most) _rate = _most;
    final ends = _ends;
    final days = [
      for (final n in const [0, 1, 2]) addMonths(_until, _monthly ? n : n * 12),
    ];
    final sums = [for (final d in days) _sum(d)];
    Widget note(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: Text(text, style: Type.small.copyWith(color: context.c.muted)),
    );

    return SheetBody(
      title: 'Interest',
      padded: false,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, (_Choice(until: _until, rate: _rate, monthly: _monthly, oneDay: _end.$2),)),
            child: const Text('Done'),
          ),
          if (widget.now != null)
            TextButton(onPressed: () => Navigator.pop(context, (null,)), child: const Text('No interest')),
        ],
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Climb(
                at: ends.indexOf(_end),
                last: ends.length - 1,
                before: _never(ends.first) ? 0 : 1,
                onMove: (i) => setState(() => _end = ends[i]),
                say: (i) => _said(ends[i]),
                words: _words(_end),
                free: !_never(_end),
                sums: sums,
                days: [
                  shortDay(_until),
                  for (final d in days.skip(1)) _monthly ? '${d.day} ${months[d.month - 1]}' : '${d.year}',
                ],
                steep: math.sqrt(_rate / _limit),
                said:
                    'Someone who owes ${sums[0]} pays that ${_never(_end) ? 'on' : 'until'} ${shortDay(_until)}, '
                    '${sums[1]} on ${shortDay(days[1])} and ${sums[2]} on ${shortDay(days[2])}',
                day: _dayButton,
              ),
              const SizedBox(height: 7),
              if (largeText(context)) ...[
                Align(alignment: Alignment.centerLeft, child: _rateButton()),
                _slider(),
              ] else
                Row(
                  children: [
                    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170), child: _rateButton()),
                    const SizedBox(width: 12),
                    Expanded(child: _slider()),
                  ],
                ),
            ],
          ),
        ),
        // With more time it's free again. The words go then, but leave their place, so
        // that nothing moves while the knob is pulled.
        if (_started)
          AnimatedOpacity(
            opacity: _onlyLess ? 1 : 0,
            duration: Motion.of(context),
            child: note('It has started, so it can only get easier.'),
          ),
        if (widget.open > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: SwitchRow(
              title: widget.open == 1 ? '1 unpaid bill too' : '${widget.open} unpaid bills too',
              text: _also
                  ? 'Free until ${shortDay(_until)}'
                  : widget.open == 1
                  ? 'It stays as it is'
                  : 'They stay as they are',
              value: _also,
              onChanged: (v) {
                setState(() => _also = v);
                widget.onAlso?.call(v);
              },
            ),
          ),
        if (widget.note case final text?) note(text),
      ],
    );
  }

  /// The day under the knob. In a group it's for each bill, unless there is one
  /// day for all of them.
  Widget _dayButton(Widget child) {
    if (!widget.usual) {
      return Semantics(
        button: true,
        child: Tooltip(
          message: 'Pick another day',
          child: PressWords(onTap: _pickDay, child: child),
        ),
      );
    }
    final each = _ends.where((e) => !e.$2).toList();
    return _Ways(
      said: 'Change the free time',
      options: [for (final (i, e) in each.indexed) (i, _words(e)), (-1, 'One day for all')],
      value: each.indexOf(_end),
      onChosen: (i) => i < 0 ? _pickDay() : setState(() => _end = each[i]),
      child: child,
    );
  }

  Widget _rateButton() {
    final c = context.c, step = _monthly ? 0.5 : 1.0, style = Type.strong.copyWith(fontSize: 15);
    final words = rateWords(_rate, monthly: _monthly);
    // As wide as it can get, so the slider next to it stays where it is.
    final wide = [_limit, _limit - step, _rate].map((r) => _wide(context, rateWords(r, monthly: _monthly), style));
    final child = ConstrainedBox(
      constraints: BoxConstraints(minHeight: 48, minWidth: wide.reduce(math.max) + (_years ? 24 : 6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 4),
          Flexible(child: OneLine(words, style: style)),
          if (_years) ...[
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronDown, size: 15, color: c.muted, applyTextScaling: true),
          ],
        ],
      ),
    );
    if (!_years) {
      return Semantics(
        button: true,
        child: Tooltip(
          message: 'Type another rate',
          child: PressWords(onTap: _typeRate, child: child),
        ),
      );
    }
    final month = _per(_terms, monthly: true), year = _per(_terms, monthly: false);
    return _Ways(
      said: 'Change the rate',
      options: [(1, rateWords(month, monthly: true)), (12, rateWords(year, monthly: false)), (0, 'Another rate')],
      value: _monthly ? 1 : 12,
      onChosen: (way) {
        if (way == 0) return unawaited(_typeRate());
        setState(() {
          _monthly = way == 1;
          _rate = _monthly ? month : year;
        });
      },
      child: child,
    );
  }

  Widget _slider() {
    final c = context.c, step = _monthly ? 0.5 : 1.0, limit = _limit, most = _most;
    final small = Type.tiny.copyWith(color: c.muted);
    return LayoutBuilder(
      builder: (context, box) {
        const first = 14.0;
        final top = limit.toInt();
        double half(int percent) => _wide(context, '$percent%', small) / 2;
        // Half of the last percent sticks out, but not over the edge of the sheet.
        final gap = (box.maxWidth - first - math.max(first, half(top) - 14)) / (limit / step - 1);
        double x(double rate) => first + gap * (rate / step - 1);
        // As many of the whole percents as there is room for.
        bool fits(int n) => top % n == 0 && n / step * gap > half(top) + half(top - n) + 6;
        final each = const [1, 2, 5, 10, 20, 25, 50].firstWhere(fits, orElse: () => top);
        return _Pull(
          at: _rate / step - 1,
          last: most / step - 1,
          gap: gap,
          start: first,
          onMove: (at) => setState(() => _rate = math.min((at + 1) * step, most)),
          label: 'Interest',
          now: rateWords(_rate, monthly: _monthly),
          say: (at) => rateWords(math.min((at + 1) * step, most), monthly: _monthly),
          builder: (at, knob) {
            Widget line(double to, Color color) => Positioned(
              left: first - 2.5,
              top: 21.5,
              child: Container(
                width: to - first + 5,
                height: 5,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
              ),
            );
            final now = first + gap * at;
            return SizedBox(
              height: 40 + MediaQuery.textScalerOf(context).scale(small.fontSize!) * small.height!,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  line(math.max(x(most), first), c.sunken),
                  line(now, c.ink),
                  for (var p = each; p <= top; p += each)
                    Positioned(
                      left: x(p - each / 2),
                      width: each / step * gap,
                      bottom: 0,
                      child: ExcludeSemantics(
                        child: Text(
                          '$p%',
                          textAlign: TextAlign.center,
                          style: p == _rate
                              ? small.copyWith(color: c.ink, fontWeight: FontWeight.w600)
                              : small.copyWith(color: p > most ? c.muted.withValues(alpha: 0.45) : null),
                        ),
                      ),
                    ),
                  Positioned(left: now - 24, top: 0, child: knob),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// How wide [text] comes out.
double _wide(BuildContext context, String text, TextStyle style) {
  final bold = MediaQuery.boldTextOf(context);
  final p = TextPainter(
    text: TextSpan(
      text: text,
      style: bold ? style.copyWith(fontWeight: FontWeight.bold) : style,
    ),
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = p.width;
  p.dispose();
  return width;
}

/// What else there is to choose, in a small list that opens where it's pressed.
class _Ways extends StatefulWidget {
  const _Ways({
    required this.said,
    required this.options,
    required this.value,
    required this.onChosen,
    required this.child,
  });

  /// What pressing does, for a screen reader.
  final String said;
  final List<(int, String)> options;
  final int value;
  final ValueChanged<int> onChosen;
  final Widget child;

  @override
  State<_Ways> createState() => _WaysState();
}

class _WaysState extends State<_Ways> {
  final _menu = GlobalKey<PopupMenuButtonState<int>>();

  // The menu's own button would light up as a box behind the words.
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: PressWords(
      onTap: () => _menu.currentState?.showButtonMenu(),
      child: PopupMenuButton<int>(
        key: _menu,
        enabled: false,
        tooltip: widget.said,
        position: PopupMenuPosition.under,
        constraints: const BoxConstraints(minWidth: 196),
        menuPadding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        onSelected: widget.onChosen,
        itemBuilder: (context) => [
          for (final (v, words) in widget.options) MenuChoice(value: v, now: v == widget.value, word: words),
        ],
        child: widget.child,
      ),
    ),
  );
}

/// What it costs, as a line: flat and green while it's free, then a little more
/// every month. The knob between the two can be pulled, the day under it pressed.
class _Climb extends StatelessWidget {
  const _Climb({
    required this.at,
    required this.last,
    required this.before,
    required this.onMove,
    required this.say,
    required this.words,
    required this.free,
    required this.sums,
    required this.days,
    required this.steep,
    required this.said,
    required this.day,
  });

  /// The stop the knob is at, and the last one.
  final int at, last;

  /// How many there would be before the first one. No free time at all is one that
  /// not everybody can choose.
  final int before;
  final ValueChanged<int> onMove;
  final String Function(int at) say;

  /// How long it is free, if it is.
  final String words;
  final bool free;

  /// At the knob, and one and two months or years later.
  final List<String> sums, days;

  /// From 0 to 1.
  final double steep;

  /// All of it, for a screen reader.
  final String said;

  /// Makes a button of the day under the knob.
  final Widget Function(Widget child) day;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final c = context.c, scaler = MediaQuery.textScalerOf(context), large = largeText(context);
      final small = Type.small.copyWith(color: c.muted), big = Type.amount.copyWith(fontSize: 15.5, color: c.ink);
      double wide(String text, TextStyle style) => _wide(context, text, style);
      double height(TextStyle style) => scaler.scale(style.fontSize!) * style.height!;
      final line = height(small), tall = height(big);

      // The knob can go as far as there is still room for the days after it. With
      // large text only the last one is shown.
      final w = box.maxWidth, end = w - 34, one = wide('28 May', small);
      final room = end - 2 * math.max(one + 10, one * 1.5 - 14), all = room > w * 0.44;
      final gap = ((all ? math.min(w * 0.5625, room) : w / 2) - 35) / (last + before), start = 35 + gap * before;

      // Always steep enough for the sums to stand one above the other: next to each
      // other there is no room for long ones.
      final least = (tall + 15) * (all ? 1 : 0.6);
      final low = 2 * (least + 20) + tall + 22 + (large ? line + 4 : 0), under = line + 44;

      // The first one may begin at the edge and end above the line that climbs. This
      // is how large it can be there without touching the next one.
      final whole = wide(sums.first, big), run = (end - start) / 2;
      final fit = (least * ((all ? 1 : 2) + (start - 14) / run) + 3.3) / (least * whole / run + tall);
      final sum = big.copyWith(fontSize: big.fontSize! * fit.clamp(0.5, 1));

      return TweenAnimationBuilder<double>(
        tween: Tween(end: steep),
        duration: Motion.of(context),
        curve: Motion.curve,
        builder: (context, steep, _) => _Pull(
          at: at.toDouble(),
          last: last.toDouble(),
          gap: gap,
          onMove: (at) => onMove(at.round()),
          label: 'Free time',
          now: say(at),
          say: (at) => say(at.round()),
          arrows: true,
          builder: (at, knob) {
            final x = start + gap * at, step = (end - x) / 2, rise = least + 20 * steep, slope = rise / step;

            Widget amount(int i, double right, double up) => Positioned(
              right: w - right,
              bottom: under + up,
              child: Text(sums[i], style: sum, maxLines: 1, softWrap: false),
            );
            final half = wide(sums.first, sum) / 2;
            final right = math.max(14 + 2 * half, x + math.min(half, 18.3 / slope));

            Widget date(int i, double right) => Positioned(
              right: w - right,
              top: low + 24,
              child: Text(days[i], style: small, maxLines: 1, softWrap: false),
            );
            final middle = x + step, next = wide(days[1], small) / 2, last = wide(days[2], small);
            final lastEnd = all ? math.max(w - 20, math.min(middle + next + 8 + last, w - 12)) : w - 20;
            // The day at the knob has an arrow behind it, and moves aside for the others.
            final dayEnd = all ? middle - next - 8 : lastEnd - last - 8;
            final dayWide = math.min(wide(days.first, small) + scaler.scale(17), dayEnd - 12);
            final dayLeft = math.max(12.0, math.min(x - dayWide / 2, dayEnd - dayWide));

            // On the green line if there is room, or else in the free corner.
            final tone = small.copyWith(color: free ? c.jade : c.muted, fontWeight: FontWeight.w600);
            final long = wide(words, tone), onLine = !large && long + 30 <= x;

            return Container(
              height: low + under,
              decoration: BoxDecoration(color: c.sunken, borderRadius: BorderRadius.circular(corner)),
              child: Stack(
                children: [
                  // Ends above the knob, so that it's always read out before it.
                  Positioned.fill(
                    bottom: under + 24,
                    child: Semantics(image: true, label: said, child: const SizedBox.expand()),
                  ),
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: _ClimbPainter(c, Offset(x, low), Offset(end, low - 2 * rise), both: all),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Swap(
                                child: Container(
                                  key: ValueKey(onLine),
                                  alignment: Alignment.topLeft,
                                  padding: onLine
                                      ? EdgeInsets.only(left: (x + 6 - long) / 2, top: low - 4.5 - line)
                                      : EdgeInsets.fromLTRB(18, 14, large ? 18 : 34 + wide(sums.last, sum), 0),
                                  child: OneLine(words, style: tone),
                                ),
                              ),
                            ),
                            amount(0, right, math.max(23, (right - x) * slope + 4.7)),
                            if (all) amount(1, middle + math.min(8, 5.3 / slope), rise + 9),
                            amount(2, w - 20, 2 * rise + 9),
                            if (all) date(1, middle + next),
                            date(2, lastEnd),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: dayLeft - 8,
                    width: dayWide + 16,
                    top: low + 13,
                    bottom: 0,
                    child: day(
                      Container(
                        alignment: Alignment.topCenter,
                        padding: const EdgeInsets.fromLTRB(8, 11, 8, 0),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              Text(
                                days.first,
                                style: small.copyWith(color: c.ink, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(width: 2),
                              Icon(LucideIcons.chevronDown, size: 14, color: c.muted, applyTextScaling: true),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(left: x - 24, top: low - 24, child: knob),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

class _ClimbPainter extends CustomPainter {
  const _ClimbPainter(this.c, this.knob, this.end, {required this.both});
  final Palette c;
  final Offset knob, end;

  /// Whether there is something to read in the middle too.
  final bool both;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    // The free part is green ground, what comes after climbs away from it.
    if (knob.dx > 40) {
      canvas
        ..drawRRect(
          RRect.fromLTRBAndCorners(22, knob.dy, knob.dx, knob.dy + 9, bottomLeft: const Radius.circular(5)),
          Paint()..color = c.jadeSoft,
        )
        ..drawLine(Offset(22, knob.dy), knob, pen..color = c.jade);
    }
    canvas
      ..drawPath(
        Path()..addPolygon([knob, end, Offset(end.dx, knob.dy)], true),
        Paint()..color = c.chartSoft.withValues(alpha: 0.6),
      )
      ..drawLine(knob, end, pen..color = c.chart);
    for (final p in [if (both) Offset.lerp(knob, end, 0.5)!, end]) {
      canvas
        ..drawCircle(p, 6, Paint()..color = c.chart)
        ..drawCircle(p, 3, Paint()..color = c.surface);
    }
  }

  @override
  bool shouldRepaint(_ClimbPainter old) => old.c != c || old.knob != knob || old.end != end || old.both != both;
}

/// A round knob on a line, to pull left and right. It stops at whole numbers from
/// 0 to [last], for a finger as well as for arrow keys and screen readers.
class _Pull extends StatefulWidget {
  const _Pull({
    required this.at,
    required this.last,
    required this.gap,
    required this.onMove,
    required this.label,
    required this.now,
    required this.say,
    required this.builder,
    this.start,
    this.arrows = false,
  });

  /// Where it is. That's between two stops when something else was typed in.
  final double at, last;

  /// How far it is from one stop to the next.
  final double gap;

  /// Where the first stop is, for a line that can be pressed anywhere.
  final double? start;
  final ValueChanged<double> onMove;

  /// What it sets, what that is now, and what it is at another stop.
  final String label, now;
  final String Function(double at) say;

  /// Shows on the knob which way it can go.
  final bool arrows;

  /// Draws the line, with the knob where it is on its way to the next stop.
  final Widget Function(double at, Widget knob) builder;

  @override
  State<_Pull> createState() => _PullState();
}

class _PullState extends State<_Pull> {
  /// Where a finger has it, until it lets go.
  double? _held;

  /// How far the finger is from the knob it pulls.
  double _off = 0;
  final _focus = FocusNode();
  bool _focused = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  /// The next stop, or null at the end.
  double? get _more {
    final to = math.min((widget.at + 1e-6).floorToDouble() + 1, widget.last);
    return to > widget.at ? to : null;
  }

  double? get _less {
    final to = (widget.at - 1e-6).ceilToDouble() - 1;
    return to < 0 ? null : to;
  }

  void _stop(double? at) {
    if (at == null || at == widget.at) return;
    // Something to feel at each stop, unless there are too many of them.
    if (widget.gap > 6) unawaited(HapticFeedback.selectionClick());
    widget.onMove(at);
  }

  void _pull(double x) {
    final at = (x / widget.gap + _off).clamp(0, math.max(0, widget.last)).toDouble();
    setState(() => _held = at);
    _stop(math.min(at.roundToDouble(), widget.last));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, more = _more, less = _less, start = widget.start;
    final knob = Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: widget.now,
      increasedValue: more == null ? null : widget.say(more),
      decreasedValue: less == null ? null : widget.say(less),
      onIncrease: more == null ? null : () => _stop(more),
      onDecrease: less == null ? null : () => _stop(less),
      child: CallbackShortcuts(
        bindings: {
          for (final key in const [LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowUp])
            SingleActivator(key): () => _stop(more),
          for (final key in const [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowDown])
            SingleActivator(key): () => _stop(less),
        },
        child: FocusableActionDetector(
          focusNode: _focus,
          mouseCursor: SystemMouseCursors.resizeLeftRight,
          onShowFocusHighlight: (on) => setState(() => _focused = on),
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: 27.8,
                height: 27.8,
                decoration: BoxDecoration(
                  color: c.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.ink, width: 1.8),
                  boxShadow: [
                    if (_focused || _held != null) BoxShadow(color: c.ink.withValues(alpha: 0.14), spreadRadius: 7),
                    const BoxShadow(color: Color(0x2A000000), offset: Offset(0, 1.5), spreadRadius: 0.5),
                  ],
                ),
                child: widget.arrows ? CustomPaint(painter: _Arrows(c.ink, less != null, more != null)) : null,
              ),
            ),
          ),
        ),
      ),
    );
    void letGo() => setState(() => _held = null);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      // After a click the arrow keys move it.
      onTapUp: (d) {
        _focus.requestFocus();
        if (start == null) return;
        _off = -start / widget.gap;
        _pull(d.localPosition.dx);
        letGo();
      },
      onHorizontalDragStart: (d) {
        _focus.requestFocus();
        _off = start == null ? widget.at - d.localPosition.dx / widget.gap : -start / widget.gap;
        _pull(d.localPosition.dx);
      },
      onHorizontalDragUpdate: (d) => _pull(d.localPosition.dx),
      onHorizontalDragEnd: (_) => letGo(),
      onHorizontalDragCancel: letGo,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _held ?? math.max(0, widget.at)),
        duration: _held == null ? Motion.of(context) : Duration.zero,
        curve: Motion.curve,
        builder: (_, at, _) => widget.builder(at, knob),
      ),
    );
  }
}

/// Two small arrows on the knob: it can be pulled either way.
class _Arrows extends CustomPainter {
  const _Arrows(this.ink, this.left, this.right);
  final Color ink;
  final bool left, right;

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.center(Offset.zero);
    for (final (way, can) in [(-1, left), (1, right)]) {
      canvas.drawPath(
        Path()
          ..moveTo(m.dx + way * 2.8, m.dy - 4)
          ..lineTo(m.dx + way * 7, m.dy)
          ..lineTo(m.dx + way * 2.8, m.dy + 4),
        Paint()
          ..color = ink.withValues(alpha: can ? 1 : 0.25)
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_Arrows old) => old.ink != ink || old.left != left || old.right != right;
}
