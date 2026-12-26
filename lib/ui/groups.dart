import '../app/state.dart';
import '../core/money.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import 'covers.dart';
import 'first_look.dart';
import 'kit.dart';
import 'people_picker.dart';
import 'shell.dart';

class GroupsPage extends ConsumerWidget {
  const GroupsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(recentGroupsProvider);
    final shared = groups.where((g) => !g.isDirect).toList();
    final direct = groups.where((g) => g.isDirect).toList();
    final loading = !ref.watch(allGroupsProvider).hasValue;
    final none = shared.isEmpty && !loading;

    final wide = context.wide;
    void create() => context.push('/groups/new');
    const plus = Icon(LucideIcons.plus, size: 18), named = Text('New group');
    final join = OutlinedButton.icon(
      onPressed: () => context.push('/join'),
      icon: const Icon(LucideIcons.logIn, size: 18),
      label: const Text('Join'),
    );
    final start = [OutlinedButton.icon(onPressed: create, icon: plus, label: named), join];
    final asks = ref.watch(asksProvider);
    final width = wide ? 1120.0 : 640.0;

    return Scaffold(
      appBar: TabHeader(
        title: 'Groups',
        width: width,
        actions: [
          if (wide && !none)
            for (final b in start) Padding(padding: const EdgeInsets.only(right: 10), child: b),
        ],
      ),
      body: loading
          ? const Loading()
          : PageList(
              width: width,
              children: [
                if (!wide && !none) ...[
                  Row(
                    children: [
                      Expanded(child: start.first),
                      const SizedBox(width: 10),
                      Expanded(child: start.last),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                if (none)
                  StartPhotos(height: wide ? 210 : 150, across: wide)
                else
                  LayoutBuilder(
                    builder: (context, box) {
                      final across = (box.maxWidth / (wide ? 270 : 190)).ceil().clamp(2, 4);
                      final gap = wide ? 14.0 : 10.0;
                      final size = (box.maxWidth - gap * (across - 1)) / across;
                      final words = MediaQuery.textScalerOf(context).scale(10) / 10;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final g in shared)
                            SizedBox(
                              width: size,
                              height: size * 0.8 + (words > 1 ? 40 * (words - 1) : 0),
                              child: CoverCard(g, big: wide),
                            ),
                        ],
                      );
                    },
                  ),
                if (asks.isNotEmpty) ...[
                  const SectionTitle('Waiting to be let in'),
                  Panel.rows([
                    for (final a in asks.entries)
                      RowTile(
                        leading: const IconBadge(LucideIcons.hourglass),
                        title: a.value,
                        trailing: TextButton(
                          onPressed: () => attempt(() async {
                            await ref.read(ledgerProvider).stopAsking(a.key);
                            await ref.read(asksProvider.notifier).remove(a.key);
                          }),
                          child: const Text('Cancel'),
                        ),
                      ),
                  ]),
                ],
                if (direct.isNotEmpty) ...[
                  const SectionTitle('No group'),
                  Panel.rows([for (final g in direct) _DirectRow(g)]),
                ],
              ],
            ),
    );
  }
}

class _DirectRow extends ConsumerWidget {
  const _DirectRow(this.group);
  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(bookProvider(group.id));
    final other = book?.other ?? group.members.values.where((m) => m.uid != ref.watch(meProvider).uid).firstOrNull;
    return RowTile(
      leading: Avatar(other?.name ?? '?', photoUrl: other?.photoUrl),
      title: other?.name ?? 'Friend',
      trailing: book == null || book.entries.isEmpty ? null : Owed(book.mine, group.currency),
      onTap: () => context.push('/groups/${group.id}'),
    );
  }
}

class NewGroupPage extends ConsumerStatefulWidget {
  const NewGroupPage({super.key});
  @override
  ConsumerState<NewGroupPage> createState() => _NewGroupPageState();
}

class _NewGroupPageState extends ConsumerState<NewGroupPage> with Unsaved {
  final _name = TextEditingController();
  final _person = TextEditingController();
  GroupKind _kind = GroupKind.trip;
  String? _currency;
  List<Picked> _people = [];
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _person.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_name.text.trim().isEmpty) return;
    final ledger = ref.read(ledgerProvider);
    final typed = PeopleField.read(ref, _person.text);
    if (typed != null && !_people.any(typed.same)) _people = [..._people, typed];
    await keepFigures(ref, _people.map((p) => p.name));
    final id = await ledger.createGroup(
      name: _name.text,
      kind: _kind,
      currency: _currency ?? ref.read(currencyProvider),
      members: await membersFrom(ledger, _people),
    );
    touched = false;
    if (mounted) Router.neglect(context, () => context.pushReplacement('/groups/$id'));
  }

  @override
  Widget build(BuildContext context) {
    final usual = ref.watch(currencyProvider);
    final currency = _currency ?? usual;
    return guarded(
      fallback: '/groups',
      AppPage(
        title: 'New group',
        close: true,
        fallback: '/groups',
        bottom: BusyButton(label: 'Create group', onPressed: _save),
        children: [
          const SizedBox(height: 8),
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Name',
              hintText: switch (_kind) {
                GroupKind.trip => 'Goa trip',
                GroupKind.home => 'Flat 402',
                GroupKind.couple => 'Us',
                GroupKind.event => "Priya's birthday",
                _ => 'Weekend football',
              },
              errorText: _tried && _name.text.trim().isEmpty ? 'Give the group a name' : null,
            ),
            onChanged: (_) => setState(() => touched = true),
          ),
          const SizedBox(height: 14),
          Choices(
            options: [
              for (final k in GroupKind.values)
                if (k != GroupKind.direct) (k, k.label),
            ],
            value: _kind,
            wrap: true,
            onChanged: (k) => setState(() => _kind = k),
          ),
          const SizedBox(height: 26),
          PeopleField(
            controller: _person,
            picked: _people,
            onChanged: (p) => setState(() {
              touched = true;
              _people = p;
            }),
            label: 'Who is in it?',
            helper: "They don't need the app.",
          ),
          const SizedBox(height: 26),
          Panel(
            child: ChoiceField(
              icon: LucideIcons.coins,
              label: '${Currency.of(currency).symbol} ${Currency.of(currency).name}',
              said: 'Currency',
              value: null,
              onTap: () async {
                final picked = await pickCurrency(context, currency);
                if (picked != null) setState(() => _currency = picked);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Turns picked names into group members, adding new names to your own list so
/// their balances are gathered in one place.
Future<List<NewMember>> membersFrom(Ledger ledger, List<Picked> people) async => [
  for (final p in people) NewMember(p.name, person: await p.save(ledger)),
];
