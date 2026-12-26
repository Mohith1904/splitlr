import 'dart:math' as math;

import '../app/state.dart';
import '../core/categories.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../data/books.dart';
import 'charts.dart';
import 'entry_row.dart';
import 'kit.dart';
import 'prefill.dart';

/// What you spent: your share of group expenses and what you bought alone.
class SpendingPage extends ConsumerStatefulWidget {
  const SpendingPage({super.key});
  @override
  ConsumerState<SpendingPage> createState() => _SpendingPageState();
}

class _SpendingPageState extends ConsumerState<SpendingPage> {
  DateTime _month = monthOf(today());
  int _shown = 40;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cur = ref.watch(currencyProvider);
    final all = ref.watch(spendingProvider);
    final budgets = ref.watch(profileProvider).value?.budgets ?? const {};
    final now = monthOf(today());
    final lines = all.where((l) => monthOf(l.date) == _month).toList();
    final total = lines.fold<int>(0, (a, l) => a + l.amount);
    final overall = budgets['all'];
    final byCategory = <String, int>{};
    for (final l in lines) {
      byCategory[l.category] = (byCategory[l.category] ?? 0) + l.amount;
    }
    // A budget shows even before anything is spent on it.
    for (final id in budgets.keys) {
      if (id != 'all') byCategory.putIfAbsent(id, () => 0);
    }
    final ranked = byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final name = _month == now ? 'This month' : monthNames[_month.month - 1];
    final left = overall == null ? 0 : overall - total;
    final daysLeft = daysBetween(today(), DateTime(now.year, now.month + 1));
    final rest = formatMoney(left.abs(), cur), budget = 'your ${formatMoney(overall ?? 0, cur)} budget';
    final aDay = _month == now && daysLeft > 0 ? formatMoney((left / daysLeft / 100).floor() * 100, cur) : null;
    void setBudget() => setBudgetFor(context, ref, 'all');

    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: EdgeInsets.fromLTRB(16, 14, 16, overall == null ? 8 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                semanticsLabel: 'You spent ${_month == now ? 'this month' : 'in $name'}',
                style: Type.small.copyWith(color: c.muted),
              ),
              OneLine(formatMoney(total, cur), style: Type.title.copyWith(fontSize: 30)),
              if (overall == null)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: setBudget,
                  child: const Text('Set budget', semanticsLabel: 'Set a monthly budget'),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: overall == 0 ? 1 : (total / overall).clamp(0, 1).toDouble(),
                          minHeight: 10,
                          color: left < 0 ? c.orange : c.chart,
                          backgroundColor: c.sunken,
                          semanticsLabel: 'Budget used',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, textStyle: Type.smallStrong),
                      onPressed: setBudget,
                      iconAlignment: IconAlignment.end,
                      icon: Icon(LucideIcons.pencil, size: 15, color: c.muted),
                      label: Text(
                        formatMoney(overall, cur),
                        semanticsLabel: 'Change the monthly budget of ${formatMoney(overall, cur)}',
                      ),
                    ),
                  ],
                ),
                Text(
                  left < 0
                      ? '$rest over'
                      : aDay != null
                      ? '$rest left, $aDay a day'
                      : '$rest under',
                  semanticsLabel: left < 0
                      ? '$rest over $budget'
                      : aDay != null
                      ? '$rest left of $budget, about $aDay a day'
                      : '$rest under $budget',
                  style: Type.smallStrong.copyWith(color: left < 0 ? c.orange : c.ink),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        MonthColumns(
          months: monthTotals(all.map((l) => (l.date, l.amount)), now, 6),
          currency: cur,
          selected: _month,
          limit: overall,
          onSelect: (m) => setState(() => _month = m),
        ),
      ],
    );
    final categories = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SpokenTitle('By category', room: 12),
        RankedBars(
          currency: cur,
          items: [
            for (final e in ranked)
              BarItem(
                Category.of(e.key).label,
                e.value,
                icon: BillPic(e.key, size: 32),
                limit: budgets[e.key],
                onTap: () => showSheet<void>(context, (_) => _CategorySheet(e.key, _month)),
              ),
          ],
        ),
      ],
    );
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(name),
        Panel.rows([for (final l in lines.take(_shown)) SpendLineRow(l, cur)]),
        if (lines.length > _shown)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton(
              onPressed: () => setState(() => _shown += 100),
              child: Text('Show all ${lines.length}'),
            ),
          ),
      ],
    );
    final add = OutlinedButton.icon(
      onPressed: () => context.push('/add', extra: const Prefill(justMe: true)),
      icon: const Icon(LucideIcons.plus, size: 19),
      label: const Text('Add spending'),
    );

    return Scaffold(
      appBar: PageBar(
        width: context.wide && all.isNotEmpty ? 1160 : 640,
        leading: const BackLink(fallback: '/activity'),
        title: const Text('Your spending'),
      ),
      body: all.isEmpty && !ref.watch(loadingProvider)
          ? PageList(
              children: [
                EmptyNote(
                  pictures: const ['shopping', 'coffee', 'movie'],
                  title: 'Nothing spent yet',
                  text: 'Your share of group bills is added for you',
                  action: FilledButton(
                    onPressed: () => context.push('/add', extra: const Prefill(justMe: true)),
                    child: const Text('Add spending'),
                  ),
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, box) => context.wide
                  ? SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        math.max(16, (box.maxWidth - 1160) / 2),
                        4,
                        math.max(16, (box.maxWidth - 1160) / 2),
                        40,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [summary, if (ranked.isNotEmpty) categories],
                            ),
                          ),
                          const SizedBox(width: 24),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [add, if (lines.isNotEmpty) list],
                            ),
                          ),
                        ],
                      ),
                    )
                  : PageList(
                      children: [
                        summary,
                        const SizedBox(height: 12),
                        add,
                        if (ranked.isNotEmpty) categories,
                        if (lines.isNotEmpty) list,
                      ],
                    ),
            ),
    );
  }
}

class SpendLineRow extends StatelessWidget {
  const SpendLineRow(this.line, this.currency, {super.key});
  final SpendLine line;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l = line, group = l.group;
    final money = formatMoney(l.amount, currency);
    void open() =>
        context.push(l.entry == null ? '/spending/${l.spend!.id}' : '/groups/${group!.group.id}/e/${l.entry!.id}');
    // A second line means it was shared, and this is your part of it.
    final where = group == null
        ? null
        : group.group.isDirect
        ? 'With ${group.title.split(' ').first}'
        : group.title;
    return Said(
      label: [
        '${l.date.day} ${monthNames[l.date.month - 1]}',
        l.title,
        where == null ? 'just you' : 'your share, $where',
        money,
      ].join(', '),
      onTap: open,
      child: RowTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DayMark(l.date),
            const SizedBox(width: 10),
            if (l.entry case final e?) BillPic.entry(e) else BillPic.spend(l.spend!),
          ],
        ),
        title: l.title,
        subtitle: where,
        trailing: Text(money, style: Type.amount),
        onTap: open,
      ),
    );
  }
}

Future<void> setBudgetFor(BuildContext context, WidgetRef ref, String category) async {
  final cur = ref.read(currencyProvider);
  final now = ref.read(profileProvider).value?.budgets[category];
  final text = await askText(
    context,
    title: category == 'all' ? 'Monthly budget' : 'Budget for ${Category.of(category).label}',
    label: '${Currency.of(cur).symbol} a month',
    helper: now == null ? null : 'Empty means no budget',
    initial: now == null ? '' : editableAmount(now, cur),
    keyboard: const TextInputType.numberWithOptions(decimal: true),
    action: 'Save',
    check: (v) => v.isEmpty || parseAmount(v, cur) != null ? null : 'Enter an amount',
  );
  if (text == null) return;
  attempt(() => ref.read(ledgerProvider).setBudget(category, parseAmount(text, cur)));
}

/// One category in one month, with its budget.
class _CategorySheet extends ConsumerWidget {
  const _CategorySheet(this.category, this.month);
  final String category;
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cur = ref.watch(currencyProvider);
    final lines = ref.watch(spendingProvider).where((l) => l.category == category && monthOf(l.date) == month).toList();
    final budget = ref.watch(profileProvider).value?.budgets[category];
    return SheetBody(
      title: '${Category.of(category).label}, ${monthNames[month.month - 1]}',
      padded: false,
      children: [
        ChoiceField(
          icon: LucideIcons.target,
          label: budget == null ? 'Set budget' : 'Budget',
          said: 'Every month',
          value: budget == null ? null : formatMoney(budget, cur),
          onTap: () => setBudgetFor(context, ref, category),
        ),
        Divider(color: context.c.line),
        if (lines.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Nothing spent yet', style: Type.body.copyWith(color: context.c.muted)),
          ),
        for (final l in lines) SpendLineRow(l, cur),
      ],
    );
  }
}
