import '../app/state.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/split.dart';
import '../core/upi.dart';
import '../data/books.dart';
import '../data/models.dart';
import 'entry_row.dart';
import 'group_bits.dart';
import 'interest_sheet.dart';
import 'covers.dart';
import 'kit.dart';
import 'split_editor.dart';

class GroupSettingsPage extends ConsumerWidget {
  const GroupSettingsPage(this.gid, {super.key});
  final String gid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(bookProvider(gid));
    if (book == null) {
      return AppPage(title: 'Group settings', fallback: '/groups/$gid', children: const [Loading()]);
    }
    final g = book.group;
    final me = ref.watch(meProvider);
    final ledger = ref.watch(ledgerProvider);
    final gone = g.members.values.where((m) => m.left).toList();
    final repeating = (ref.watch(recurringProvider(gid)).value ?? const <Recurring>[])
        .where((r) => !r.stopped)
        .toList();
    final mine = book.mine;

    String usual() => switch (g.defaultSplit) {
      null => 'Equally',
      final s when s.mode == SplitMode.equal && s.people.length < g.active.length =>
        'Equally, ${s.people.length} of ${g.active.length}',
      final s => s.mode.label,
    };

    return AppPage(
      title: g.isDirect ? 'Settings with ${book.title.split(' ').first}' : 'Group settings',
      fallback: '/groups/$gid',
      children: [
        if (!g.isDirect)
          Panel.rows([
            ChoiceField(
              icon: LucideIcons.pencil,
              label: g.name,
              said: 'Name',
              value: null,
              onTap: () async {
                final name = await askText(
                  context,
                  title: 'Group name',
                  initial: g.name,
                  action: 'Save',
                  caps: TextCapitalization.words,
                );
                if (name != null && name.isNotEmpty && name != g.name) attempt(() => ledger.renameGroup(g, name));
              },
            ),
            ChoiceField(
              icon: groupIcon(g.kind),
              label: 'Kind',
              value: g.kind.label,
              onTap: () async {
                final k = await pickOne<GroupKind>(
                  context,
                  title: 'Kind of group',
                  selected: g.kind,
                  options: [
                    for (final k in GroupKind.values)
                      if (k != GroupKind.direct) (k, k.label),
                  ],
                  leading: (k) => IconBadge(groupIcon(k), size: 36),
                );
                if (k != null) attempt(() => ledger.editGroup(g, kind: k));
              },
            ),
            ChoiceField(
              icon: LucideIcons.image,
              label: 'Cover photo',
              value: null,
              onTap: () => chooseCover(context, ref, g),
            ),
            ChoiceField(icon: LucideIcons.coins, label: Currency.of(g.currency).name, said: 'Currency', value: null),
          ]),
        SectionTitle(
          'People',
          top: g.isDirect ? 8 : 26,
          trailing: g.isDirect
              ? null
              : TextButton.icon(
                  onPressed: () => context.push('/groups/$gid/invite'),
                  icon: const Icon(LucideIcons.userPlus, size: 18),
                  label: const Text('Add'),
                ),
        ),
        Panel.rows([
          for (final m in g.active)
            Semantics(
              // Without an account nobody can join, so there it isn't said.
              hint: m.joined || !me.guest ? null : "hasn't joined yet",
              child: RowTile(
                leading: Avatar(m.name, photoUrl: m.photoUrl, ghost: !m.joined),
                title: m.id == book.meId ? 'You' : m.name,
                trailing: m.joined || me.guest
                    ? null
                    : Text('Not joined', style: Type.small.copyWith(color: context.c.muted)),
                onTap: m.id == book.meId
                    ? () => context.push('/settings')
                    : g.isDirect && m.joined && m.upiId == null
                    ? null
                    : () => showSheet<void>(context, (_) => _MemberSheet(gid, m.id)),
              ),
            ),
        ]),
        if (gone.isNotEmpty) ...[
          const SectionTitle('Left the group'),
          Panel.rows([
            for (final m in gone)
              RowTile(
                dense: true,
                leading: Avatar(m.name, size: 34, ghost: true),
                title: m.name,
                trailing: TextButton(
                  onPressed: () => attempt(() => ledger.bringBack(g, m)),
                  child: const Text('Bring back'),
                ),
              ),
          ]),
        ],
        const SectionTitle('Splitting'),
        Panel.rows([
          ChoiceField(
            icon: LucideIcons.chartPie,
            label: 'Usual split',
            value: usual(),
            onTap: () => context.push('/groups/$gid/split'),
          ),
          ChoiceField(
            icon: LucideIcons.percent,
            label: g.usualTerms?.text ?? 'No interest',
            said: g.usualTerms == null ? null : 'Interest',
            value: null,
            onTap: () async {
              final plain = book.unpaid.where((e) => e.terms == null).toList();
              final picked = await pickUsualTerms(context, currency: g.currency, now: g.usualTerms, open: plain.length);
              if (picked == null) return;
              final (terms, also) = picked;
              if (terms != null) {
                if (terms == g.usualTerms && !(also && plain.isNotEmpty)) return;
                return attempt(() => ledger.setUsualTerms(g, terms, also: also ? plain : const []));
              }
              final having = book.entries.where((e) => e.isExpense && e.terms != null).toList();
              if (having.isEmpty) return attempt(() => ledger.setUsualTerms(g, null));
              if (!context.mounted) return;
              final off = await pickOne<bool>(
                context,
                title: 'Stop interest on',
                options: const [(false, 'New bills only'), (true, 'All bills')],
                subtitle: (all) => all ? 'Interest so far goes too' : '',
              );
              if (off != null) attempt(() => ledger.setUsualTerms(g, null, also: off ? having : const []));
            },
          ),
          if (!g.isDirect)
            SwitchRow(
              icon: LucideIcons.gitMerge,
              title: 'Fewest payments',
              text: 'If Ravi owes you and you owe Priya, Ravi just pays Priya.',
              value: g.simplify,
              onChanged: (v) => attempt(() => ledger.editGroup(g, simplify: v)),
            ),
          if (!g.isDirect)
            ChoiceField(
              icon: LucideIcons.piggyBank,
              label: 'Trip pool',
              value: g.poolOn ? '${formatMoney(book.poolLeft, g.currency)} left' : 'Off',
              onTap: () => context.push('/groups/$gid/pool'),
            ),
        ]),
        if (repeating.isNotEmpty) ...[
          const SectionTitle('Repeating bills'),
          Panel.rows([
            for (final r in repeating)
              RowTile(
                leading: const IconBadge(LucideIcons.repeat),
                title: '${r.template['title'] ?? 'Bill'}',
                subtitle: '${r.repeat.label}, next ${shortDay(r.repeat.next(r.start, addDays(r.last, 1)))}',
                trailing: IconButton(
                  icon: const Icon(LucideIcons.x, size: 19),
                  tooltip: 'Stop repeating',
                  onPressed: () async {
                    if (await confirm(
                      context,
                      title: 'Stop repeating?',
                      text: 'Bills already added stay',
                      action: 'Stop',
                    )) {
                      attempt(() => ledger.stopRepeating(gid, r.id));
                    }
                  },
                ),
              ),
          ]),
        ],
        const SpokenTitle('More', room: 26),
        Panel.rows([
          if (book.deleted.isNotEmpty)
            ChoiceField(
              icon: LucideIcons.trash2,
              label: 'Deleted bills',
              value: '${book.deleted.length}',
              onTap: () => context.push('/groups/$gid/deleted'),
            ),
          if (!g.isDirect && g.active.length > 1)
            ChoiceField(
              icon: LucideIcons.logOut,
              label: 'Leave group',
              value: null,
              onTap: () async {
                if (mine != 0) {
                  toast(
                    mine > 0
                        ? "You're still owed ${formatMoney(mine, g.currency)}. Settle up first."
                        : 'You still owe ${formatMoney(-mine, g.currency)}. Settle up first.',
                  );
                  return;
                }
                if (!await confirm(
                  context,
                  title: 'Leave ${g.name}?',
                  text: 'Only someone in it can add you back',
                  action: 'Leave',
                )) {
                  return;
                }
                if (!context.mounted) return;
                context.go('/groups');
                attempt(() => ledger.removeMember(g, g.members[book.meId]!));
              },
            ),
          ChoiceField(
            icon: LucideIcons.trash,
            label: g.isDirect ? 'Delete shared bills' : 'Delete group',
            value: null,
            onTap: () async {
              final shared = g.active.any((m) => m.joined && m.id != book.meId);
              if (!await confirm(
                context,
                title: g.isDirect
                    ? 'Delete all shared bills with ${book.title.split(' ').first}?'
                    : 'Delete ${g.name}?',
                text: '${shared ? 'It goes away for everyone. ' : ''}You can bring it back in Settings.',
                action: 'Delete',
                danger: true,
              )) {
                return;
              }
              if (!context.mounted) return;
              context.go('/groups');
              attempt(() => ledger.setGroupDeleted(g, true));
              toast(
                '${g.isDirect ? 'Shared bills' : g.name} deleted',
                action: 'Undo',
                onAction: () => attempt(() => ledger.setGroupDeleted(g, false)),
              );
            },
          ),
        ]),
      ],
    );
  }
}

/// A setting that is on or off.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.title, required this.value, required this.onChanged, this.icon, this.text});
  final String title;
  final String? text;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: RowInk(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 11, 14, 11),
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon, size: 20, color: context.c.muted), const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Type.body),
                  if (text != null) Text(text!, style: Type.small.copyWith(color: context.c.muted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}

class _MemberSheet extends ConsumerWidget {
  const _MemberSheet(this.gid, this.mid);
  final String gid, mid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GroupBook? book = ref.watch(bookProvider(gid));
    final m = book?.group.members[mid];
    if (book == null || m == null) return const SizedBox.shrink();
    final g = book.group;
    final ledger = ref.read(ledgerProvider);
    final owed = book.settledNet[mid] ?? 0;
    return SheetBody(
      title: m.name,
      padded: false,
      children: [
        if (!m.joined)
          ChoiceField(
            icon: LucideIcons.pencil,
            label: 'Change name',
            value: null,
            onTap: () async {
              final name = await askText(
                context,
                title: 'Name',
                initial: m.name,
                action: 'Save',
                caps: TextCapitalization.words,
              );
              if (name != null && name.isNotEmpty) attempt(() => ledger.editMember(g, mid, name: name));
            },
          ),
        // Whoever has joined adds their own.
        if (!m.joined || m.upiId != null)
          ChoiceField(
            icon: LucideIcons.qrCode,
            label: m.upiId == null ? 'Add UPI ID' : 'UPI ID',
            value: m.upiId,
            onTap: m.joined
                ? null
                : () async {
                    final id = await askText(
                      context,
                      title: "${m.name.split(' ').first}'s UPI ID",
                      initial: m.upiId ?? '',
                      action: 'Save',
                      keyboard: TextInputType.emailAddress,
                      caps: TextCapitalization.none,
                      check: upiProblem,
                    );
                    if (id != null) attempt(() => ledger.editMember(g, mid, upiId: id));
                  },
          ),
        if (!m.joined)
          ChoiceField(
            icon: LucideIcons.userPlus,
            label: 'Invite',
            value: null,
            onTap: () {
              Navigator.pop(context);
              context.push('/groups/$gid/invite');
            },
          ),
        if (!g.isDirect)
          ChoiceField(
            icon: LucideIcons.userMinus,
            label: owed == 0 ? 'Remove' : 'Settle ${formatMoney(owed.abs(), g.currency)} to remove',
            value: null,
            onTap: owed != 0
                ? () {
                    Navigator.pop(context);
                    context.push('/groups/$gid/settle');
                  }
                : () async {
                    if (!await confirm(
                      context,
                      title: 'Remove ${m.name}?',
                      text: 'Their name stays on past bills.${m.joined ? ' They stop seeing the group.' : ''}',
                      action: 'Remove',
                    )) {
                      return;
                    }
                    if (context.mounted) Navigator.pop(context);
                    attempt(() => ledger.removeMember(g, m));
                  },
          ),
      ],
    );
  }
}

/// The split new expenses start with.
class DefaultSplitPage extends ConsumerStatefulWidget {
  const DefaultSplitPage(this.gid, {super.key});
  final String gid;

  @override
  ConsumerState<DefaultSplitPage> createState() => _DefaultSplitPageState();
}

class _DefaultSplitPageState extends ConsumerState<DefaultSplitPage> with Unsaved {
  SplitSpec? _spec;

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(groupProvider(widget.gid));
    if (g == null) return AppPage(title: 'Usual split', children: const [Loading()]);
    final uid = ref.watch(meProvider).uid;
    final slots = [for (final m in g.active) Slot(m.id, m.name, photoUrl: m.photoUrl, isMe: m.uid == uid)]
      ..sort((a, b) => a.isMe == b.isMe ? 0 : (a.isMe ? -1 : 1));
    final spec = _spec ??= g.defaultSplit ?? SplitSpec.equally(slots.map((s) => s.id));
    // An example amount, so the shares mean something.
    const total = 100000;
    final result = computeSplit(total, g.currency, spec);
    final plain = spec.mode == SplitMode.equal && spec.people.length == slots.length;

    return guarded(
      fallback: '/groups/${g.id}/settings',
      AppPage(
        title: 'Usual split',
        close: true,
        fallback: '/groups/${g.id}/settings',
        bottom: BusyButton(
          label: 'Save',
          onPressed: result.problem != null
              ? null
              : () async {
                  final ledger = ref.read(ledgerProvider);
                  await (plain ? ledger.editGroup(g, clearSplit: true) : ledger.editGroup(g, defaultSplit: spec));
                  if (context.mounted) close('/groups/${g.id}/settings');
                },
        ),
        children: [
          Text('New bills start with this', style: Type.body.copyWith(color: context.c.muted)),
          const SizedBox(height: 14),
          SplitEditor(
            modes: const [SplitMode.equal, SplitMode.percent, SplitMode.shares],
            total: total,
            currency: g.currency,
            slots: slots,
            spec: spec,
            result: result,
            onChanged: (s) => setState(() {
              touched = true;
              _spec = s;
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
            child: Text(
              'Example with ${formatMoney(total, g.currency)}',
              style: Type.small.copyWith(color: context.c.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class DeletedEntriesPage extends ConsumerWidget {
  const DeletedEntriesPage(this.gid, {super.key});
  final String gid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(bookProvider(gid));
    return AppPage(
      title: 'Deleted bills',
      fallback: '/groups/$gid/settings',
      children: [
        if (book == null)
          const Loading()
        else if (book.deleted.isEmpty)
          Panel(
            padding: const EdgeInsets.all(24),
            child: Text('Nothing deleted', style: Type.heading),
          )
        else
          Panel.rows([for (final e in book.deleted) EntryRow(book.group, e, meId: book.meId)]),
      ],
    );
  }
}
