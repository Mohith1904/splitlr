import '../app/state.dart';
import '../core/dates.dart';
import '../core/ids.dart';
import '../core/pictures.dart';
import '../core/split.dart';
import '../core/splitwise_csv.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import '../services/files.dart';
import 'group_bits.dart';
import 'kit.dart';

/// Turns a Splitwise spreadsheet into a group with its full history.
class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({super.key});
  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  final _name = TextEditingController();
  SplitwiseImport? _data;
  String? _problem;
  String? _me;
  bool _tried = false;
  GroupKind _kind = GroupKind.other;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final file = await openTextFile(label: 'Spreadsheet', extensions: const ['csv']);
    if (file == null) return;
    setState(() => _problem = null);
    try {
      final data = readSplitwise(file.$2);
      // The file is named like goa-trip_2026-12-01_export.csv
      final name = file.$1
          .replaceFirst(RegExp(r'\.csv$', caseSensitive: false), '')
          .replaceAll(RegExp(r'_?\d{4}-\d{2}-\d{2}.*$'), '')
          .replaceAll(RegExp(r'[-_]+'), ' ')
          .replaceFirst(RegExp(r'\bexport\b', caseSensitive: false), '')
          .trim();
      final mine = ref.read(profileProvider).value?.name ?? ref.read(meProvider).name;
      final first = mine.split(' ').first.toLowerCase();
      setState(() {
        _data = data;
        _name.text = name.isEmpty ? 'From Splitwise' : name[0].toUpperCase() + name.substring(1);
        _me =
            data.people.where((p) => p.toLowerCase() == mine.toLowerCase()).firstOrNull ??
            data.people.where((p) => p.split(' ').first.toLowerCase() == first).firstOrNull;
      });
    } on ImportProblem catch (e) {
      setState(() {
        _data = null;
        _problem = e.message;
      });
    }
  }

  Future<void> _save() async {
    final data = _data!;
    final me = _me;
    if (me == null) return setState(() => _tried = true);
    final ledger = ref.read(ledgerProvider);
    final rates = ref.read(ratesProvider);
    final currency = data.currency;

    // Other currencies use the rate from the day of each expense.
    final rateOf = <String, double>{};
    for (final l in data.lines) {
      if (l.currency == currency) continue;
      final key = '${l.currency}-${dayKey(l.date)}';
      if (rateOf.containsKey(key)) continue;
      final r = await rates.rate(l.currency, currency, day: l.date);
      if (r == null) {
        toast('Go online to get the exchange rate for ${l.currency}');
        return;
      }
      rateOf[key] = r;
    }

    final known = {for (final p in ref.read(peopleProvider)) p.name.toLowerCase(): p};
    final others = data.people.where((p) => p != me).toList();
    final members = [for (final n in others) NewMember(n, person: known[n.toLowerCase()] ?? await ledger.addPerson(n))];
    final ids = {me: newId(), for (final n in others) n: newId()};
    Map<String, int> byId(Map<String, int> m) => {for (final e in m.entries) ids[e.key]!: e.value};

    final gid = await ledger.importGroup(
      name: _name.text.trim().isEmpty ? 'From Splitwise' : _name.text.trim(),
      kind: _kind,
      currency: currency,
      members: members,
      memberIds: ids.values.toList(),
      source: 'Splitwise',
      entries: (gid) => [
        for (final l in data.lines)
          Entry(
            id: '',
            groupId: gid,
            kind: l.isPayment ? EntryKind.payment : EntryKind.expense,
            title: l.title,
            amount: l.amount,
            currency: l.currency,
            rate: rateOf['${l.currency}-${dayKey(l.date)}'] ?? 1,
            date: l.date,
            paid: byId(l.paid),
            owed: byId(l.owed),
            category: l.isPayment ? 'other' : _category(l),
            split: SplitSpec(mode: SplitMode.exact, values: byId(l.owed)),
          ),
      ],
    );
    if (!mounted) return;
    context.pushReplacement('/groups/$gid');
    toast('${data.lines.length} bills brought in');
  }

  static String _category(ImportedLine l) => (lookAt(l.title) ?? lookAt(l.category))?.category ?? 'other';

  static String _count(int n, String what) => '$n $what${n == 1 ? '' : 's'}';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final data = _data;
    final payments = data == null ? 0 : data.lines.where((l) => l.isPayment).length;

    Widget step(int n, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.sunken, shape: BoxShape.circle),
            child: Text('$n', style: Type.smallStrong),
          ),
          const SizedBox(width: 12),
          Expanded(child: child),
        ],
      ),
    );

    return AppPage(
      title: 'Bring from Splitwise',
      fallback: '/settings',
      bottom: data == null ? null : BusyButton(label: 'Bring it in', onPressed: _save),
      problem: _tried && _me == null ? 'Choose which one is you' : null,
      children: [
        if (data == null) ...[
          const SizedBox(height: 4),
          step(1, Text('On splitwise.com, open a group', style: Type.body)),
          step(2, Text('Choose "Export as spreadsheet"', style: Type.body)),
          step(3, BusyButton(label: 'Choose file', icon: LucideIcons.fileUp, onPressed: _open)),
          if (_problem != null) ...[
            Notice(_problem!, icon: LucideIcons.triangleAlert, tone: c.orange, soft: c.orangeSoft),
            const SizedBox(height: 14),
          ],
          Text('Photos and comments stay in Splitwise', style: Type.small.copyWith(color: c.muted)),
        ] else ...[
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Group name'),
          ),
          const SizedBox(height: 12),
          Choices(
            options: [
              for (final k in GroupKind.values)
                if (k != GroupKind.direct) (k, k.label),
            ],
            value: _kind,
            wrap: true,
            onChanged: (k) => setState(() => _kind = k),
          ),
          const SectionTitle('Which one is you?'),
          Panel.rows([
            for (final p in data.people)
              RowTile(
                dense: true,
                leading: Avatar(p, size: 36),
                title: p,
                trailing: _me == p
                    ? Icon(LucideIcons.circleCheckBig, color: c.jade, semanticLabel: 'You')
                    : Icon(LucideIcons.circle, color: c.faint, semanticLabel: 'Not you'),
                onTap: () => setState(() => _me = p),
              ),
          ]),
          const SectionTitle('In the file'),
          Panel(
            child: RowTile(
              title: [
                _count(data.lines.length - payments, 'bill'),
                if (payments > 0) _count(payments, 'payment'),
              ].join(', '),
              subtitle: nameList({for (final l in data.lines) l.currency}),
              trailing: _me == null ? null : OwedAll(_balance(data, _me!), positive: 'you get'),
            ),
          ),
          if (data.skipped > 0) ...[
            const SizedBox(height: 12),
            Notice('${_count(data.skipped, 'row')} without an amount left out'),
          ],
          const SizedBox(height: 14),
          TextButton(onPressed: () => attempt(_open), child: const Text('Change file')),
        ],
      ],
    );
  }

  static Map<String, int> _balance(SplitwiseImport d, String me) {
    final out = <String, int>{};
    for (final l in d.lines) {
      out[l.currency] = (out[l.currency] ?? 0) + (l.paid[me] ?? 0) - (l.owed[me] ?? 0);
    }
    return out..removeWhere((_, v) => v == 0);
  }
}
