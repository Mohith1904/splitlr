import '../core/categories.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../data/books.dart';
import 'charts.dart';
import 'entry_row.dart';
import 'kit.dart';

enum _By { share, paid }

/// What a group spent: by month, by category and by person.
class GroupCharts extends StatefulWidget {
  const GroupCharts(this.book, {super.key});
  final GroupBook book;

  @override
  State<GroupCharts> createState() => _GroupChartsState();
}

class _GroupChartsState extends State<GroupCharts> {
  _By _by = _By.share;
  DateTime? _month;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final book = widget.book;
    final cur = book.group.currency;
    final all = book.entries.where((e) => e.isExpense).toList();
    final months = {for (final e in all) monthOf(e.date)};
    final last = months.reduce((a, b) => a.isAfter(b) ? a : b);
    final first = months.reduce((a, b) => a.isBefore(b) ? a : b);
    final span = (last.year - first.year) * 12 + last.month - first.month + 1;
    final shown = _month == null ? all : all.where((e) => monthOf(e.date) == _month).toList();

    final byCategory = <String, int>{};
    final share = <String, int>{};
    final paid = <String, int>{};
    var total = 0;
    for (final e in shown) {
      final l = e.line.inCurrency(cur);
      total += l.amount;
      byCategory[e.category] = (byCategory[e.category] ?? 0) + l.amount;
      l.owed.forEach((id, v) => share[id] = (share[id] ?? 0) + v);
      l.paid.forEach((id, v) => paid[id] = (paid[id] ?? 0) + v);
    }
    List<MapEntry<String, int>> ranked(Map<String, int> m) =>
        m.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final people = _by == _By.share ? share : paid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          _month == null
              ? 'Spent ${formatMoney(total, cur)} in all'
              : 'Spent ${formatMoney(total, cur)} in ${monthNames[_month!.month - 1]}',
          // First in its tab on a phone, and under the balances on a wide screen.
          top: context.wide ? 26 : 14,
          trailing: _month == null
              ? null
              : TextButton(onPressed: () => setState(() => _month = null), child: const Text('Show all')),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Text(
            'Your share ${formatMoney(share[book.meId] ?? 0, cur)}',
            style: Type.body.copyWith(color: c.muted),
          ),
        ),
        if (span > 1) ...[
          const SizedBox(height: 12),
          MonthColumns(
            months: monthTotals(all.map((e) => (e.date, e.line.inCurrency(cur).amount)), last, span.clamp(3, 6)),
            currency: cur,
            selected: _month ?? last,
            onSelect: (m) => setState(() => _month = m),
          ),
        ],
        const SpokenTitle('By category'),
        // On its own, or a screen reader finds it under the heading before.
        Semantics(
          container: true,
          child: RankedBars(
            currency: cur,
            items: [
              for (final e in ranked(byCategory))
                BarItem(Category.of(e.key).label, e.value, icon: BillPic(e.key, size: 32)),
            ],
          ),
        ),
        const SpokenTitle('By person', room: 22),
        Choices(
          options: const [(_By.share, 'Their share'), (_By.paid, 'They paid')],
          value: _by,
          onChanged: (v) => setState(() => _by = v),
        ),
        const SizedBox(height: 10),
        Semantics(
          container: true,
          child: RankedBars(
            currency: cur,
            items: [
              for (final e in ranked(people))
                BarItem(
                  e.key == book.meId ? 'You' : firstName(book.group, e.key),
                  e.value,
                  icon: Avatar(book.group.nameOf(e.key), size: 34),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
