import 'dart:math' as math;

import '../app/state.dart';
import '../core/balances.dart';
import '../core/money.dart';
import '../data/books.dart';
import '../data/models.dart';
import 'covers.dart';
import 'entry_row.dart';
import 'group_bits.dart';
import 'group_charts.dart';
import 'kit.dart';
import 'parts.dart';
import 'prefill.dart';
import 'quick_add_sheet.dart';

enum _View { expenses, balances, charts }

class GroupPage extends ConsumerStatefulWidget {
  const GroupPage(this.gid, {super.key});
  final String gid;

  @override
  ConsumerState<GroupPage> createState() => _GroupPageState();
}

class _GroupPageState extends ConsumerState<GroupPage> {
  _View _view = _View.expenses;
  int _shown = 60;

  @override
  Widget build(BuildContext context) {
    final gid = widget.gid;
    final group = ref.watch(groupProvider(gid));
    final book = ref.watch(bookProvider(gid));
    if (group == null || group.deleted) {
      return ref.watch(allGroupsProvider).hasValue
          ? AppPage(
              title: 'Group',
              fallback: '/groups',
              children: [
                const SizedBox(height: 16),
                EmptyNote(
                  title: group?.deleted ?? false ? 'This group was deleted' : "You're not in this group",
                  text: group?.deleted ?? false
                      ? 'You can bring it back in Settings'
                      : 'Ask a member for an invite link',
                  action: OutlinedButton(onPressed: () => context.go('/groups'), child: const Text('Your groups')),
                ),
              ],
            )
          : const Scaffold(body: Loading());
    }

    final invite = !group.isDirect || !(book?.other?.joined ?? false);
    final actions = [
      if (invite)
        IconButton(
          icon: const Icon(LucideIcons.userPlus),
          tooltip: 'Invite',
          onPressed: () => context.push('/groups/$gid/invite'),
        ),
      IconButton(
        icon: const Icon(LucideIcons.settings2),
        tooltip: 'Group settings',
        onPressed: () => context.push('/groups/$gid/settings'),
      ),
    ];
    final title = group.isDirect ? book?.title ?? 'Friend' : group.name;
    if (book == null) {
      return AppPage(title: title, fallback: '/groups', actions: actions, children: const [Loading()]);
    }

    final requests = [
      if (group.code != null)
        for (final r in ref.watch(requestsProvider(gid)).value ?? const <JoinRequest>[])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RequestCard(group: group, request: r),
          ),
    ];
    final expenses = book.entries.isEmpty
        ? EmptyNote(
            pictures: const ['pizza', 'cab', 'movie'],
            title: 'No bills yet',
            action: group.active.length < 2
                ? FilledButton(onPressed: () => context.push('/groups/$gid/invite'), child: const Text('Add people'))
                : FilledButton(onPressed: () => _add(context), child: const Text('Add a bill')),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EntryList(group: group, entries: book.entries, meId: book.meId, limit: _shown, book: book),
              if (book.entries.length > _shown)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OutlinedButton(
                    onPressed: () => setState(() => _shown += 100),
                    child: Text('Show older (${book.entries.length - _shown})'),
                  ),
                ),
            ],
          );

    final corner = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (invite) ...[
          RoundButton(LucideIcons.userPlus, 'Invite', () => context.push('/groups/$gid/invite')),
          const SizedBox(width: 8),
        ],
        RoundButton(LucideIcons.settings2, 'Group settings', () => context.push('/groups/$gid/settings')),
      ],
    );
    final back = RoundButton(LucideIcons.arrowLeft, 'Back', () => goBack(context, '/groups'));

    if (context.wide) {
      return Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 4, 24, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Section(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...requests,
                          _GroupTop(group, title: title, height: 250, start: back, end: corner),
                          const SizedBox(height: 14),
                          AddField(groupId: gid),
                          const SizedBox(height: 18),
                          expenses,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 2,
                    child: Section(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GroupSummary(book),
                          const SizedBox(height: 6),
                          BalancesView(book),
                          if (book.spent > 0) GroupCharts(book),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final room = MediaQuery.paddingOf(context);
    // The buttons lie on top of the page, and would be read after every single bill.
    return Section.ordered(
      child: Scaffold(
        floatingActionButton: group.active.length < 2
            ? null
            : Section(
                order: 1,
                child: FloatingActionButton(
                  backgroundColor: context.c.ink,
                  foregroundColor: context.c.onInk,
                  shape: const CircleBorder(),
                  tooltip: 'Add a bill',
                  onPressed: () => _add(context),
                  child: const Icon(LucideIcons.plus, size: 24),
                ),
              ),
        body: Stack(
          children: [
            Section(
              order: 2,
              child: LayoutBuilder(
                builder: (context, box) {
                  final side = math.max(10.0, (box.maxWidth - 640) / 2);
                  return ListView(
                    padding: EdgeInsets.fromLTRB(side, room.top + 10, side, room.bottom + 96),
                    children: [
                      _GroupTop(group, title: title, height: 228),
                      const SizedBox(height: 10),
                      ...requests,
                      GroupSummary(
                        book,
                        tabs: UnderTabs(
                          options: const [
                            (_View.expenses, 'Bills'),
                            (_View.balances, 'Balances'),
                            (_View.charts, 'Charts'),
                          ],
                          value: _view,
                          onChanged: (v) => setState(() => _view = v),
                        ),
                      ),
                      const SizedBox(height: 8),
                      switch (_view) {
                        _View.expenses => expenses,
                        _View.balances => BalancesView(book),
                        _View.charts =>
                          book.spent == 0
                              ? const EmptyNote(pictures: ['chart'], title: 'Nothing to chart yet')
                              : GroupCharts(book),
                      },
                    ],
                  );
                },
              ),
            ),
            // These stay within reach while the page scrolls under them.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, room.top + 20, 20, 0),
                    child: Section(order: 0, child: Row(children: [back, const Spacer(), corner])),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: room.top,
              child: ColoredBox(color: context.c.canvas.withValues(alpha: 0.94)),
            ),
          ],
        ),
      ),
    );
  }

  void _add(BuildContext context) => context.push('/add', extra: Prefill(groupId: widget.gid));
}

/// The group's photo with its name and who is in it. Tapping it picks another.
class _GroupTop extends ConsumerWidget {
  const _GroupTop(this.group, {required this.title, required this.height, this.start, this.end});
  final Group group;
  final String title;
  final double height;
  final Widget? start, end;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(meProvider).uid;
    final others = group.active.where((m) => m.uid != uid).toList();
    final names = nameList(others.map((m) => m.name.split(' ').first), show: others.length);
    final direct = group.isDirect;
    return SizedBox(
      height: direct ? height * 0.7 : height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PhotoCard(
            radius: 32,
            picture: direct ? const StudioWall(tone: 0, radius: 0, child: SizedBox.expand()) : FlyingCover(group),
            label: direct ? title : '$title, ${others.isEmpty ? 'only you so far' : 'with $names'}. Change the photo',
            onTap: direct ? null : () => chooseCover(context, ref, group),
            child: Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OneLine(title, style: Type.title.copyWith(color: Colors.white, fontSize: 32)),
                        if (others.isEmpty) Text('Only you so far', style: Type.small.copyWith(color: Colors.white)),
                      ],
                    ),
                  ),
                  if (others.isNotEmpty) ...[const SizedBox(width: 12), _Faces(others.take(4).toList())],
                  if (others.length > 4)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 9),
                      child: Text('+${others.length - 4}', style: Type.smallStrong.copyWith(color: Colors.white)),
                    ),
                ],
              ),
            ),
          ),
          if (start != null) Positioned(left: 12, top: 12, child: start!),
          if (end != null) Positioned(right: 12, top: 12, child: end!),
        ],
      ),
    );
  }
}

/// A few members overlapping, like people standing close.
class _Faces extends StatelessWidget {
  const _Faces(this.people);
  final List<Member> people;

  @override
  Widget build(BuildContext context) => CloseFaces(
    names: [for (final m in people) m.name],
    faces: [
      for (final m in people)
        DecoratedBox(
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Avatar(m.name, photoUrl: m.photoUrl, size: 36),
          ),
        ),
    ],
  );
}

/// Where you stand, and the button to fix it. On phones the page's tabs are part
/// of it.
class GroupSummary extends StatelessWidget {
  const GroupSummary(this.book, {super.key, this.tabs});
  final GroupBook book;
  final Widget? tabs;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cur = book.group.currency;
    final mine = book.mine;
    final tone = c.forAmount(mine);
    final pool = book.group.poolOn || book.poolLeft != 0;
    // On top of what you owe, or of what others owe you.
    final extra = book.debts.where((d) => d.to == book.meId).fold(0, (a, d) => a + book.extraOn(d));
    final left = book.myInterest.fold(0, (a, d) => a + d.amount);
    final note = mine < 0
        ? book.interestNote(book.meId)
        : extra > 0
        ? '+ ${formatMoney(extra, cur)} interest'
        : left > 0
        ? '${formatMoney(left, cur)} interest left'
        : null;
    final total = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (mine == 0)
          SettledWords(book.debts.isEmpty ? 'All settled' : "You're settled")
        else ...[
          Text(mine > 0 ? 'You get' : 'You owe', style: Type.small.copyWith(color: c.muted)),
          OneLine(formatMoney(mine.abs(), cur), style: Type.title.copyWith(color: tone)),
        ],
        if (note != null) Text(note, style: Type.small.copyWith(color: c.muted)),
      ],
    );
    // Adding is what people come here for, so that's the black one.
    final settle = book.debts.isEmpty && book.myInterest.isEmpty
        ? null
        : OutlinedButton(
            onPressed: () => context.push('/groups/${book.group.id}/settle'),
            child: const Text('Settle', semanticsLabel: 'Settle up'),
          );
    final sums = Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 14, tabs == null ? 14 : 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (largeText(context)) ...[
            total,
            if (settle != null) ...[const SizedBox(height: 10), settle],
          ] else
            Row(
              children: [
                Expanded(child: total),
                if (settle != null) ...[const SizedBox(width: 12), settle],
              ],
            ),
          if (pool) ...[
            const SizedBox(height: 12),
            Divider(color: c.line),
            RowInk(
              // The space around it in this tile.
              reach: EdgeInsets.fromLTRB(20, 0, 14, tabs == null ? 14 : 8),
              onTap: () => context.push('/groups/${book.group.id}/pool'),
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Icon(LucideIcons.piggyBank, size: 20, color: c.muted),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Trip pool', style: Type.body)),
                    Text(formatMoney(book.poolLeft, cur), style: Type.amount),
                    const SizedBox(width: 6),
                    Icon(LucideIcons.chevronRight, size: 18, color: c.faint),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Panel(
      child: tabs == null ? sums : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [sums, tabs!]),
    );
  }
}

/// Each person's balance, then the payments that would clear them all.
class BalancesView extends ConsumerWidget {
  const BalancesView(this.book, {super.key});
  final GroupBook book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final g = book.group;
    final cur = g.currency;
    int net(Member m) => book.settledNet[m.id] ?? 0;
    final members = [
      ...g.active,
      // People who left still show while they owe or are owed something.
      ...g.members.values.where((m) => m.left && net(m) != 0),
    ]..sort((a, b) => net(b).compareTo(net(a)));
    final max = members.fold(1, (a, m) => math.max(a, net(m).abs()));

    Widget row(Debt d, {bool only = false}) {
      // Only the two of them see it.
      final extra = only || d.from != book.meId && d.to != book.meId ? 0 : book.extraOn(d);
      return DebtRow(
        book,
        d,
        note: extra > 0 ? '+ ${formatMoney(extra, cur)} interest' : null,
        onTap: () => context.push('/groups/${g.id}/settle?from=${d.from}&to=${d.to}'),
      );
    }

    // On its own, or a screen reader finds it before what stands above it.
    Widget heading(String text, double top) => Semantics(container: true, child: SectionTitle(text, top: top));

    // Green and rust are about you, everywhere in the app.
    Color tone(Member m, Color others) => m.id == book.meId || net(m) == 0 ? c.forAmount(net(m)) : others;
    final open = book.debts.isNotEmpty || book.myInterest.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (book.debts.isNotEmpty) ...[
          NotedTitle('Still to pay', g.simplify && members.length > 2 ? 'Fewest payments' : null, top: 14),
          Panel.rows([for (final d in book.debts) row(d)]),
        ],
        if (book.myInterest.isNotEmpty) ...[
          heading('Interest left', book.debts.isEmpty ? 14 : 26),
          Panel.rows([for (final d in book.myInterest) row(d, only: true)]),
        ],
        // With only your own payments left it would be the same again.
        if (book.debts.any((d) => d.from != book.meId && d.to != book.meId)) ...[
          heading('Everyone', open ? 26 : 14),
          Panel.rows([
            for (final m in members)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                child: Row(
                  children: [
                    Avatar(m.name, photoUrl: m.photoUrl, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  m.id == book.meId ? 'You' : firstName(g, m.id),
                                  style: Type.strong,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                formatMoney(net(m), cur, plus: true),
                                semanticsLabel: net(m) == 0
                                    ? 'settled'
                                    : '${net(m) > 0 ? 'to get' : 'to pay'} ${formatMoney(net(m).abs(), cur)}',
                                style: Type.amount.copyWith(color: tone(m, c.ink)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          _BalanceBar(value: net(m), max: max, color: tone(m, c.chart)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ]),
        ],
      ],
    );
  }
}

/// Grows right from the middle for people who are owed, left for people who owe.
class _BalanceBar extends StatelessWidget {
  const _BalanceBar({required this.value, required this.max, required this.color});
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final share = (value.abs() / max).clamp(0.0, 1.0);
    Widget half(bool right) => Expanded(
      child: Align(
        alignment: right ? Alignment.centerLeft : Alignment.centerRight,
        child: FractionallySizedBox(
          widthFactor: (right ? value > 0 : value < 0) ? share : 0,
          child: Container(
            height: 7,
            decoration: BoxDecoration(
              color: color,
              borderRadius: right
                  ? const BorderRadius.horizontal(right: Radius.circular(4))
                  : const BorderRadius.horizontal(left: Radius.circular(4)),
            ),
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        height: 13,
        child: Row(
          children: [
            half(false),
            Container(width: 1.5, height: 13, color: c.faint),
            half(true),
          ],
        ),
      ),
    );
  }
}
