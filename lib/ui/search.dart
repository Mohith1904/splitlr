import 'package:collection/collection.dart';

import '../app/state.dart';
import '../core/categories.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../data/models.dart';
import 'entry_row.dart';
import 'group_bits.dart';
import 'kit.dart';
import 'private.dart';

enum _What {
  all('Everything'),
  expenses('Bills'),
  payments('Payments'),
  mine('My spending'),
  private('Personal');

  const _What(this.label);
  final String label;
}

enum _When {
  any('Any time'),
  month('This month'),
  last('Last month'),
  year('This year'),
  custom('Pick dates');

  const _When(this.label);
  final String label;
}

/// Finds anything by name, note, person or amount, with filters.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});
  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _text = TextEditingController();
  final _box = GlobalKey<DropOutState>();
  _What _what = _What.all;
  _When _when = _When.any;
  DateTimeRange? _range;
  String? _group, _category, _person;
  (int?, int?) _amount = (null, null);
  int _shown = 50;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _filtered =>
      _what != _What.all ||
      _when != _When.any ||
      _group != null ||
      _category != null ||
      _person != null ||
      _amount.$1 != null ||
      _amount.$2 != null;

  (DateTime, DateTime)? get _dates {
    final t = today();
    return switch (_when) {
      _When.any => null,
      _When.month => (DateTime(t.year, t.month), DateTime(t.year, t.month + 1, 0)),
      _When.last => (DateTime(t.year, t.month - 1), DateTime(t.year, t.month, 0)),
      _When.year => (DateTime(t.year), DateTime(t.year, 12, 31)),
      _When.custom => _range == null ? null : (_range!.start, _range!.end),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final books = ref.watch(booksProvider);
    final friends = ref.watch(friendsProvider);
    final cur = ref.watch(currencyProvider);
    final showPrivate = ref.watch(showPrivateProvider);
    final words = _text.text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final idle = words.isEmpty && !_filtered;

    final dates = _dates;
    bool fits({required DateTime date, required int amount, required String currency, required List<String?> text}) {
      if (dates != null && (date.isBefore(dates.$1) || date.isAfter(dates.$2))) return false;
      final (lo, hi) = _amount;
      if (lo != null && amount < lo || hi != null && amount > hi) return false;
      final hay = [
        for (final t in text) ?t?.toLowerCase(),
        formatNumber(amount, currency),
        editableAmount(amount, currency),
      ].join('\n');
      return words.every(hay.contains);
    }

    final hits = <(DateTime, int, String, Widget)>[];
    final friend = _person == null ? null : friends.where((f) => f.key == _person).firstOrNull;
    if (!idle) {
      for (final b in books) {
        if (_what == _What.mine || _what == _What.private) break;
        if (_group != null && _group != b.group.id) continue;
        final mid = friend?.books.where((x) => x.$1.group.id == b.group.id).firstOrNull?.$2;
        if (friend != null && mid == null) continue;
        for (final e in b.entries) {
          if (_what == _What.expenses && !e.isExpense || _what == _What.payments && e.isExpense) continue;
          if (_category != null && (!e.isExpense || e.category != _category)) continue;
          if (mid != null && !e.paid.containsKey(mid) && !e.owed.containsKey(mid)) continue;
          if (!fits(
            date: e.date,
            amount: e.handed,
            currency: e.currency,
            text: [
              e.title,
              e.note,
              b.title,
              if (e.isExpense) e.categoryInfo.label else 'payment',
              for (final id in {...e.paid.keys, ...e.owed.keys}) b.group.nameOf(id),
              for (final i in e.split.items) i.name,
            ],
          )) {
            continue;
          }
          hits.add((e.date, e.handed, e.currency, EntryRow(b.group, e, meId: b.meId, showGroup: true)));
        }
      }
      if ((_what == _What.all || _what == _What.mine) && _group == null && friend == null) {
        for (final s in ref.watch(spendsProvider)) {
          if (_category != null && s.category != _category) continue;
          if (!fits(
            date: s.date,
            amount: s.amount,
            currency: s.currency,
            text: [s.title, s.note, Category.of(s.category).label],
          )) {
            continue;
          }
          hits.add((s.date, s.amount, s.currency, _SpendRow(s)));
        }
      }
      if ((_what == _What.all || _what == _What.private) && showPrivate && _group == null && _category == null) {
        for (final b in ref.watch(privateBooksProvider)) {
          if (friend != null && friend.person?.id != b.person.id) continue;
          for (final l in b.loans) {
            if (!fits(
              date: l.date,
              amount: l.amount,
              currency: l.currency,
              text: [l.note, l.kind.label, b.person.name, 'private personal'],
            )) {
              continue;
            }
            hits.add((l.date, l.amount, l.currency, LoanRow(l, name: b.person.name)));
          }
        }
      }
    }
    final sorted = hits.sorted((a, b) => b.$1.compareTo(a.$1));

    Widget chip(String label, String? value, VoidCallback onTap, VoidCallback clear) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: value == null
          ? ActionChip(label: Text(label), onPressed: onTap)
          : quietChip(
              context,
              InputChip(
                label: Text(value),
                side: BorderSide(color: c.ink, width: 1.8),
                deleteIcon: TakeAway(color: c.ink),
                deleteButtonTooltipMessage: 'Clear $label',
                onDeleted: () => setState(clear),
                onPressed: onTap,
              ),
            ),
    );

    return AppPage(
      title: 'Search',
      children: [
        DropOut(
          key: _box,
          child: TextField(
            controller: _text,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Name, person, note or amount',
              prefixIcon: const Icon(LucideIcons.search, size: 20),
              suffixIcon: _text.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(LucideIcons.x, size: 19),
                      tooltip: 'Clear',
                      onPressed: () => setState(() => _box.currentState?.clear(_text)),
                    ),
            ),
            onChanged: (_) => setState(() => _shown = 50),
          ),
        ),
        const SizedBox(height: 12),
        SideScroll(
          child: Row(
            children: [
              chip('Type', _what == _What.all ? null : _what.label, _pickWhat, () => _what = _What.all),
              chip(
                'Date',
                _when == _When.any
                    ? null
                    : _when == _When.custom && _range != null
                    ? '${friendlyDay(_range!.start)} to ${friendlyDay(_range!.end)}'
                    : _when.label,
                _pickWhen,
                () => _when = _When.any,
              ),
              chip(
                'Group',
                books.where((b) => b.group.id == _group).firstOrNull?.title,
                _pickGroup,
                () => _group = null,
              ),
              chip('Person', friend?.name, _pickPerson, () => _person = null),
              chip('Category', _category == null ? null : Category.of(_category!).label, () async {
                final p = await pickCategory(context, _category ?? '');
                if (p != null) setState(() => _category = p.id);
              }, () => _category = null),
              chip('Amount', _amountLabel(cur), _pickAmount, () => _amount = (null, null)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!idle && sorted.isEmpty)
          EmptyNote(
            pictures: const ['map', 'torch', 'globe'],
            title: 'Nothing found',
            action: _filtered
                ? OutlinedButton(
                    onPressed: () => setState(() {
                      _what = _What.all;
                      _when = _When.any;
                      _group = _category = _person = null;
                      _amount = (null, null);
                    }),
                    child: const Text('Clear filters'),
                  )
                : null,
          )
        else if (!idle) ...[
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(_summary(sorted), style: Type.smallStrong.copyWith(color: c.muted)),
          ),
          Panel.rows([for (final h in sorted.take(_shown)) h.$4]),
          if (sorted.length > _shown)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton(
                onPressed: () => setState(() => _shown += 100),
                child: Text('Show more (${sorted.length - _shown})'),
              ),
            ),
        ],
      ],
    );
  }

  static String _summary(List<(DateTime, int, String, Widget)> hits) {
    final sums = <String, int>{};
    for (final (_, amount, cur, _) in hits) {
      sums[cur] = (sums[cur] ?? 0) + amount;
    }
    final n = hits.length;
    return '$n ${n == 1 ? 'result' : 'results'}, ${sums.entries.map((e) => formatMoney(e.value, e.key)).join(' and ')}';
  }

  String? _amountLabel(String cur) => switch (_amount) {
    (null, null) => null,
    (final lo?, null) => 'Over ${formatMoney(lo, cur)}',
    (null, final hi?) => 'Under ${formatMoney(hi, cur)}',
    (final lo?, final hi?) => '${formatMoney(lo, cur)} to ${formatMoney(hi, cur)}',
  };

  Future<void> _pickWhat() async {
    final p = await pickOne<_What>(
      context,
      title: 'Type',
      selected: _what,
      options: [
        for (final w in _What.values)
          if (w != _What.private || ref.read(showPrivateProvider)) (w, w.label),
      ],
    );
    if (p != null) setState(() => _what = p);
  }

  Future<void> _pickWhen() async {
    final p = await pickOne<_When>(
      context,
      title: 'Date',
      selected: _when,
      options: [for (final w in _When.values) (w, w.label)],
    );
    if (p == null || !mounted) return;
    if (p == _When.custom) {
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2010),
        lastDate: addDays(today(), 366),
        initialDateRange: _range,
      );
      if (r == null) return;
      _range = r;
    }
    setState(() => _when = p);
  }

  Future<void> _pickGroup() async {
    final p = await pickOne<String>(
      context,
      title: 'Group',
      selected: _group,
      options: [for (final b in ref.read(booksProvider)) (b.group.id, b.title)],
      leading: (id) => IconBadge(groupIcon(ref.read(groupProvider(id))!.kind), size: 34),
    );
    if (p != null) setState(() => _group = p);
  }

  Future<void> _pickPerson() async {
    final friends = ref.read(friendsProvider);
    final p = await pickOne<String>(
      context,
      title: 'Person',
      selected: _person,
      options: [for (final f in friends) (f.key, f.name)],
      leading: (k) => Avatar(friends.firstWhere((f) => f.key == k).name, size: 34),
    );
    if (p != null) setState(() => _person = p);
  }

  Future<void> _pickAmount() async {
    final cur = ref.read(currencyProvider);
    final r = await showSheet<(int?, int?)>(context, (_) => _AmountSheet(_amount, cur));
    if (r != null) setState(() => _amount = r);
  }
}

class _SpendRow extends StatelessWidget {
  const _SpendRow(this.s);
  final Spend s;

  @override
  Widget build(BuildContext context) => RowTile(
    leading: Row(
      mainAxisSize: MainAxisSize.min,
      children: [DayMark(s.date, month: true), const SizedBox(width: 10), BillPic.spend(s)],
    ),
    title: s.title,
    subtitle: 'Only you',
    trailing: Text(formatMoney(s.amount, s.currency), style: Type.amount),
    onTap: () => context.push('/spending/${s.id}'),
  );
}

class _AmountSheet extends StatefulWidget {
  const _AmountSheet(this.now, this.currency);
  final (int?, int?) now;
  final String currency;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final _lo = TextEditingController(text: _show(widget.now.$1));
  late final _hi = TextEditingController(text: _show(widget.now.$2));

  String _show(int? v) => v == null ? '' : editableAmount(v, widget.currency);

  @override
  void dispose() {
    _lo.dispose();
    _hi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefix = '${Currency.of(widget.currency).symbol} ';
    Widget field(TextEditingController c, String label) => Expanded(
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [amountInput],
        decoration: InputDecoration(labelText: label, prefixText: prefix),
      ),
    );
    return SheetBody(
      title: 'Amount',
      footer: FilledButton(
        onPressed: () =>
            Navigator.pop(context, (parseAmount(_lo.text, widget.currency), parseAmount(_hi.text, widget.currency))),
        child: const Text('Apply'),
      ),
      children: [
        const SizedBox(height: 8),
        Row(children: [field(_lo, 'At least'), const SizedBox(width: 12), field(_hi, 'At most')]),
      ],
    );
  }
}
