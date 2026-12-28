import '../app/state.dart';
import '../core/balances.dart';
import '../core/money.dart';
import '../data/books.dart';
import '../data/models.dart';
import 'entry_row.dart';
import 'kit.dart';

/// A shared pot: everyone puts money in, and expenses can be paid from it.
class PoolPage extends ConsumerWidget {
  const PoolPage(this.gid, {super.key});
  final String gid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final book = ref.watch(bookProvider(gid));
    if (book == null) {
      return AppPage(title: 'Trip pool', fallback: '/groups/$gid', children: const [Loading()]);
    }
    final g = book.group;
    final cur = g.currency;
    String who(String? id) => id == null ? 'Nobody' : (id == book.meId ? 'You' : g.nameOf(id));

    if (!g.poolOn && book.poolIn == 0) {
      return AppPage(
        title: 'Trip pool',
        fallback: '/groups/$gid',
        children: [
          EmptyNote(
            pictures: const ['jar', 'coin', 'cash'],
            title: 'Put money in one pot',
            text: 'One person holds it, and bills are paid from it.',
            action: FilledButton(onPressed: () => startPool(context, ref, book), child: const Text('Start a pool')),
          ),
        ],
      );
    }

    final put = <String, int>{};
    for (final e in book.entries) {
      final l = e.line.inCurrency(cur);
      if (e.kind == EntryKind.poolIn) l.paid.forEach((id, v) => put[id] = (put[id] ?? 0) + v);
      if (e.kind == EntryKind.poolOut) l.owed.forEach((id, v) => put[id] = (put[id] ?? 0) - v);
    }
    final lines = book.entries.where((e) => e.paid.containsKey(poolId) || e.owed.containsKey(poolId)).toList();
    final left = book.poolLeft;

    Widget fact(String label, int v) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Type.small.copyWith(color: c.muted)),
          Text(formatMoney(v, cur), style: Type.amount),
        ],
      ),
    );

    return AppPage(
      title: 'Trip pool',
      fallback: '/groups/$gid',
      children: [
        Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(left < 0 ? 'Overspent' : 'Left', style: Type.small.copyWith(color: c.muted)),
              OneLine(
                formatMoney(left.abs(), cur),
                style: Type.title.copyWith(fontSize: 30, color: left < 0 ? c.orange : c.ink),
              ),
              const SizedBox(height: 12),
              Divider(color: c.line),
              const SizedBox(height: 12),
              Row(children: [fact('Put in', book.poolIn), fact('Spent', book.poolSpent)]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: beside,
                onPressed: () => context.push('/groups/$gid/settle?from=${book.meId}&to=$poolId'),
                child: const Text('Add money'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52)),
                onPressed: left <= 0 ? null : () => context.push('/groups/$gid/settle?from=$poolId&to=${book.meId}'),
                child: const Text('Take out'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Panel(
          child: ChoiceField(
            icon: LucideIcons.wallet,
            label: 'Held by',
            value: who(g.poolHolder),
            onTap: () => startPool(context, ref, book),
          ),
        ),
        for (final line in [
          if (g.poolHolder == book.meId && left > 0) "You owe the group what's left",
          // Until somebody has found out how.
          if (book.poolSpent == 0) 'To use it, pick Trip pool as who paid',
        ])
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Text(line, style: Type.small.copyWith(color: c.muted)),
          ),
        if (put.values.any((v) => v != 0)) ...[
          const SectionTitle('Who put in what'),
          Panel.rows([
            for (final e in put.entries)
              if (e.value != 0)
                RowTile(
                  dense: true,
                  leading: Avatar(g.nameOf(e.key), size: 34),
                  title: who(e.key),
                  trailing: Text(formatMoney(e.value, cur), style: Type.amount),
                ),
          ]),
        ],
        if (lines.isNotEmpty) ...[
          const SectionTitle('In and out'),
          Panel.rows([for (final e in lines) EntryRow(g, e, meId: book.meId)]),
        ],
        if (g.poolOn && lines.isEmpty) ...[
          const SizedBox(height: 20),
          TextButton(
            onPressed: () => attempt(() => ref.read(ledgerProvider).setPool(g, on: false)),
            child: const Text('Turn off'),
          ),
        ],
      ],
    );
  }
}

/// Turns the pool on, or changes who holds the money.
Future<void> startPool(BuildContext context, WidgetRef ref, GroupBook book) async {
  final g = book.group;
  final holder = await pickOne<String>(
    context,
    title: 'Who holds the money?',
    selected: g.poolHolder,
    options: [for (final m in g.active) (m.id, m.id == book.meId ? 'You' : m.name)],
    leading: (id) => Avatar(g.nameOf(id), size: 36),
  );
  if (holder == null) return;
  attempt(() => ref.read(ledgerProvider).setPool(g, on: true, holder: holder));
}
