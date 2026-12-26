import 'dart:math' as math;

import '../core/dates.dart';
import '../core/money.dart';
import 'kit.dart';

class BarItem {
  const BarItem(this.label, this.value, {this.icon, this.limit, this.onTap});
  final String label;
  final int value;
  final Widget? icon;

  /// A budget to measure against.
  final int? limit;
  final VoidCallback? onTap;
}

/// Ranked bars on one baseline, each with its amount written out, so the chart
/// doubles as its own table.
class RankedBars extends StatelessWidget {
  const RankedBars({super.key, required this.items, required this.currency});
  final List<BarItem> items;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final max = items.fold<int>(1, (a, i) => math.max(a, math.max(i.value, i.limit ?? 0)));
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (final (n, i) in items.indexed)
            RowReach(
              EdgeInsets.only(top: n == 0 ? 6 : 0, bottom: n == items.length - 1 ? 6 : 0),
              child: _row(context, i, max),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, BarItem i, int max) {
    final c = context.c;
    final over = i.limit != null && i.value > i.limit!;
    return RowInk(
      onTap: i.onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
        child: Row(
          children: [
            if (i.icon != null) ...[i.icon!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (largeText(context))
                    OverflowBar(
                      alignment: MainAxisAlignment.spaceBetween,
                      spacing: 8,
                      children: [
                        Text(i.label, style: Type.strong),
                        Text(formatMoney(i.value, currency), style: Type.amount),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: Text(i.label, style: Type.strong, maxLines: 2, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        Text(formatMoney(i.value, currency), style: Type.amount),
                      ],
                    ),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final w = box.maxWidth;
                        return SizedBox(
                          height: 10,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: math.max(i.value > 0 ? 3 : 0, w * i.value / max),
                                height: 10,
                                decoration: BoxDecoration(
                                  color: over ? c.orange : c.chart,
                                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                                ),
                              ),
                              if (i.limit != null)
                                Positioned(
                                  left: (w * i.limit! / max).clamp(0, w - 2),
                                  top: -3,
                                  child: Container(width: 2, height: 16, color: c.ink),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  if (i.limit case final limit?)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${formatMoney((i.value - limit).abs(), currency)} ${over ? 'over' : 'left'}',
                        // The mark on the bar is the budget.
                        semanticsLabel:
                            '${formatMoney((i.value - limit).abs(), currency)} ${over ? 'over' : 'left of'} '
                            'your ${formatMoney(limit, currency)} budget',
                        style: Type.small.copyWith(color: over ? c.orange : c.muted),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MonthTotal {
  const MonthTotal(this.month, this.value);
  final DateTime month;
  final int value;
}

/// One column per month. The chosen month is highlighted and labelled; tap or
/// hover any other to read it.
class MonthColumns extends StatefulWidget {
  const MonthColumns({
    super.key,
    required this.months,
    required this.currency,
    required this.selected,
    this.onSelect,
    this.limit,
  });

  final List<MonthTotal> months;
  final String currency;
  final DateTime selected;
  final ValueChanged<DateTime>? onSelect;
  final int? limit;

  @override
  State<MonthColumns> createState() => _MonthColumnsState();
}

class _MonthColumnsState extends State<MonthColumns> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    const plot = 128.0;
    final limit = widget.limit;
    final top = widget.months.fold<int>(math.max(1, limit ?? 0), (a, m) => math.max(a, m.value));
    final line = limit == null ? 0.0 : 18 + plot * (1 - limit / top);
    final shown = _hover ?? widget.months.indexWhere((m) => m.month == widget.selected);

    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (limit != null)
            Padding(
              padding: EdgeInsets.only(top: line - 8, right: 8),
              child: Text(
                'Budget',
                semanticsLabel: 'Monthly budget ${formatMoney(limit, widget.currency)}',
                style: Type.tiny.copyWith(color: c.muted, fontSize: 12),
                textScaler: TextScaler.noScaling,
              ),
            ),
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: plot + 26,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 18 + plot,
                        child: Container(height: 1, color: c.line),
                      ),
                      if (limit != null)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: line - 0.75,
                          child: _Dashes(color: c.muted),
                        ),
                      Positioned.fill(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, m) in widget.months.indexed)
                              Expanded(
                                child: Said(
                                  button: widget.onSelect != null,
                                  label:
                                      '${monthNames[m.month.month - 1]} ${m.month.year}, ${formatMoney(m.value, widget.currency)}',
                                  selected: m.month == widget.selected,
                                  onTap: widget.onSelect == null ? null : () => widget.onSelect!(m.month),
                                  child: Press(
                                    onHover: (on) => setState(() => _hover = on ? i : null),
                                    onTap: () {
                                      widget.onSelect?.call(m.month);
                                      if (widget.onSelect == null) {
                                        setState(() => _hover = _hover == i ? null : i);
                                      }
                                    },
                                    child: _column(context, m, top, plot, i == shown),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    for (final m in widget.months)
                      Expanded(
                        child: ExcludeSemantics(
                          child: Text(
                            months[m.month.month - 1],
                            textAlign: TextAlign.center,
                            style: (m.month == widget.selected ? Type.smallStrong : Type.small).copyWith(
                              color: m.month == widget.selected ? c.ink : c.muted,
                              fontSize: 13,
                            ),
                            textScaler: TextScaler.noScaling,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _column(BuildContext context, MonthTotal m, int top, double plot, bool active) {
    final c = context.c;
    final h = m.value <= 0 ? 0.0 : math.max(3.0, plot * m.value / top);
    return Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          bottom: 8,
          child: Container(
            width: 22,
            height: h,
            decoration: BoxDecoration(
              color: active ? c.chart : c.chartSoft,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ),
        ),
        if (active)
          Positioned(
            bottom: 8 + h + 3,
            child: ColoredBox(
              color: c.surface,
              child: Text(
                compactMoney(m.value, widget.currency),
                style: Type.smallStrong.copyWith(fontSize: 13, height: 1.1),
                textScaler: TextScaler.noScaling,
              ),
            ),
          ),
      ],
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(height: 1.5, child: CustomPaint(painter: _DashPainter(color)));
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 0.75), Offset(math.min(x + 6, size.width), 0.75), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// `₹950`, `₹12K`, `₹1.2L`. Indian units for rupees, K and M elsewhere.
String compactMoney(int minor, String currency) {
  final c = Currency.of(currency);
  final v = minor / c.unit;
  final indian = currency == 'INR';
  final (n, suffix) = v.abs() >= (indian ? 1e7 : 1e9)
      ? (v / (indian ? 1e7 : 1e9), indian ? 'Cr' : 'B')
      : v.abs() >= (indian ? 1e5 : 1e6)
      ? (v / (indian ? 1e5 : 1e6), indian ? 'L' : 'M')
      : v.abs() >= 1000
      ? (v / 1000, 'K')
      : (v, '');
  final text = suffix.isEmpty || n.abs() >= 100 || n == n.roundToDouble()
      ? '${n.round()}'
      : n.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
  return '${c.symbol}$text$suffix';
}

DateTime monthOf(DateTime d) => DateTime(d.year, d.month);

/// Totals for each month from [count] months ago to [last], including empty ones.
List<MonthTotal> monthTotals(Iterable<(DateTime, int)> amounts, DateTime last, int count) {
  final sums = <DateTime, int>{};
  for (final (d, v) in amounts) {
    final m = monthOf(d);
    sums[m] = (sums[m] ?? 0) + v;
  }
  return [
    for (var i = count - 1; i >= 0; i--)
      if (DateTime(last.year, last.month - i) case final m) MonthTotal(m, sums[m] ?? 0),
  ];
}
