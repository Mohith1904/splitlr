import '../app/state.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../data/models.dart';
import 'entry_row.dart';
import 'group_bits.dart';
import 'kit.dart';
import 'number_page.dart';
import 'shell.dart';

/// What someone did, and the sign for it. The name of a bill comes after it:
/// Ravi `added` Dinner.
(String did, IconData sign) _did(Activity a) => switch (a.type) {
  'added' => ('added', LucideIcons.plus),
  'edited' => ('changed', LucideIcons.pencil),
  'deleted' => ('deleted', LucideIcons.trash2),
  'restored' => ('restored', LucideIcons.undo2),
  'paid' => ('recorded', LucideIcons.handshake),
  'poolIn' || 'poolOut' => ('recorded', LucideIcons.piggyBank),
  'commented' => ('commented on', LucideIcons.messageCircle),
  'created' => (a.title.isEmpty ? 'started sharing bills' : 'created ${a.title}', LucideIcons.usersRound),
  'renamed' => ('renamed the group to ${a.title}', LucideIcons.pencil),
  'membersAdded' => ('added ${a.title}', LucideIcons.userPlus),
  'joined' => (a.title == a.by ? 'joined' : 'let ${a.title} in', LucideIcons.userCheck),
  'linked' => ('shared your bills with ${a.title}', LucideIcons.userCheck),
  'left' => ('left the group', LucideIcons.logOut),
  'removed' => ('removed ${a.title}', LucideIcons.userMinus),
  'groupDeleted' => ('deleted the group', LucideIcons.trash2),
  'groupRestored' => ('restored the group', LucideIcons.undo2),
  'shown' => (a.entryId == null ? 'shared ${a.title}' : 'shared', LucideIcons.eye),
  'interest' => ('changed the interest', LucideIcons.percent),
  'imported' => ('brought in ${a.title}', LucideIcons.fileDown),
  _ => ('made a change', LucideIcons.pencil),
};

/// The face of whoever did it with a sign for what it was, and the name of the bill.
class ActivityRow extends ConsumerWidget {
  const ActivityRow(this.a, {super.key, required this.group, this.history = false, this.fresh = false});
  final Activity a;
  final Group? group;

  /// On the page of the bill itself, which has its name and amount on top. There
  /// the title is what happened.
  final bool history;
  final bool fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c, g = group;
    final uid = ref.watch(meProvider).uid;
    // For whoever was added it's about them.
    final (did, sign) = a.type == 'linked' && a.byUid != uid ? ('added you', LucideIcons.userCheck) : _did(a);
    final member = g?.memberOf(a.byUid);
    final by = a.byUid == uid
        ? 'You'
        : member == null
        ? a.by
        : firstName(g!, member.id);

    final bill = a.entryId != null;
    final entry = !bill
        ? null
        : ref.watch(entriesProvider(a.groupId).select((all) => all.value?.where((e) => e.id == a.entryId).firstOrNull));
    // The saved title of a payment has your own name in it.
    final payment = g == null || (entry?.isExpense ?? true) ? null : paymentWords(g, entry!, g.memberOf(uid)?.id);

    final where = [
      if (!history && g != null && !g.isDirect && !did.contains(g.name)) g.name,
      // Other days are headings in the list of everything.
      if (history || dayOf(a.at) == today()) whenDone(a.at),
    ];
    final title = history
        ? Text(switch (a.type) {
            'edited' => 'Changed',
            'deleted' => 'Deleted',
            'restored' => 'Restored',
            'shown' => 'Shared',
            _ => 'Added',
          }, style: Type.strong)
        : bill
        ? Text(
            payment ?? a.title,
            semanticsLabel: payment == null ? '$by $did ${a.title}' : '$by $did: $payment',
            style: Type.strong,
          )
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(text: by, style: Type.strong),
                TextSpan(text: ' $did', style: Type.body),
              ],
            ),
          );
    final small = Type.small.copyWith(color: c.muted);
    final lines = [
      if (bill || where.isNotEmpty)
        Text(
          [if (bill) by, ...where].join(', '),
          // A screen reader has heard who it was.
          semanticsLabel: history ? null : where.join(', '),
          style: small,
        ),
      if (a.type == 'paid' && entry?.amount == 0)
        Text('Interest', style: small)
      else
        for (final line in a.changes)
          if (a.type == 'commented')
            Text('“$line”', style: small)
          else
            // `₹300 → ₹400`
            Text(line, semanticsLabel: line.replaceAll('→', 'to'), style: small),
    ];

    return RowInk(
      onTap: history
          ? null
          : () => context.push(a.entryId == null ? '/groups/${a.groupId}' : '/groups/${a.groupId}/e/${a.entryId}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
        child: Row(
          crossAxisAlignment: lines.isEmpty ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            _SignedFace(member?.name ?? a.by, member?.photoUrl, sign),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: title),
                      if (!history && a.amount != null) ...[
                        const SizedBox(width: 10),
                        Text(
                          formatMoney(a.amount!, a.currency ?? 'INR'),
                          style: Type.amount.copyWith(
                            color: a.type == 'deleted' ? c.muted : c.ink,
                            decoration: a.type == 'deleted' ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ],
                      if (fresh)
                        Padding(
                          padding: const EdgeInsets.only(left: 8, top: 7),
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: c.orange, shape: BoxShape.circle),
                          ),
                        ),
                    ],
                  ),
                  // As wide as the row, so who, where and when fit on one line.
                  ...lines,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignedFace extends StatelessWidget {
  const _SignedFace(this.name, this.photoUrl, this.sign);
  final String name;
  final String? photoUrl;
  final IconData sign;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      width: 44,
      height: 42,
      child: Stack(
        children: [
          Avatar(name, photoUrl: photoUrl, size: 38),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: c.sunken,
                shape: BoxShape.circle,
                border: Border.all(color: c.surface, width: 2),
              ),
              child: Icon(sign, size: 12, color: c.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// `5 min ago`, `yesterday`, `11 Dec`: for the end of a line.
String whenDone(DateTime at) => friendlyTime(at).replaceFirst('Yesterday', 'yesterday');

/// Everything that happened in your groups. Private debts never show up here.
class ActivityPage extends ConsumerStatefulWidget {
  const ActivityPage({super.key});
  @override
  ConsumerState<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ConsumerState<ActivityPage> {
  DateTime? _seenBefore;
  bool _marked = false;
  int _shown = 50;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).value;
    if (profile != null && !_marked) {
      _marked = true;
      _seenBefore = profile.seenActivity;
      if (ref.read(unseenProvider) > 0) attempt(ref.read(ledgerProvider).markActivitySeen);
    }
    final me = ref.watch(meProvider).uid;
    final feed = ref.watch(feedProvider);
    final requests = ref.watch(pendingRequestsProvider), knocks = ref.watch(knocksProvider);

    final byDay = <String, List<Activity>>{};
    for (final a in feed.take(_shown)) {
      byDay.putIfAbsent(friendlyDay(dayOf(a.at)), () => []).add(a);
    }
    final spent = ref.watch(spentThisMonthProvider);
    return Scaffold(
      appBar: const TabHeader(title: 'Activity'),
      body: PageList(
        children: [
          Panel(
            child: RowTile(
              leading: const BillPic.of('shopping', size: 40),
              title: spent == 0
                  ? 'Your spending'
                  : 'Spent ${formatMoney(spent, ref.watch(currencyProvider))} this month',
              chevron: true,
              onTap: () => context.push('/spending'),
            ),
          ),
          const SizedBox(height: 14),
          for (final (g, r) in requests)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RequestCard(group: g, request: r),
            ),
          for (final (person, hello) in knocks)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: KnockCard(person, hello, key: ValueKey(hello.uid)),
            ),
          if (feed.isEmpty && requests.isEmpty && knocks.isEmpty)
            const EmptyNote(
              pictures: ['bill', 'pizza', 'cash'],
              title: 'Nothing here yet',
              text: 'New bills and payments show up here',
            ),
          for (final (i, d) in byDay.entries.indexed) ...[
            SectionTitle(d.key, top: i == 0 ? 4 : 22),
            Panel.rows([
              for (final a in d.value)
                ActivityRow(
                  a,
                  group: ref.watch(groupProvider(a.groupId)),
                  fresh: a.byUid != me && (_seenBefore == null || a.at.isAfter(_seenBefore!)),
                ),
            ]),
          ],
          if (feed.length > _shown)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: OutlinedButton(onPressed: () => setState(() => _shown += 100), child: const Text('Show older')),
            ),
        ],
      ),
    );
  }
}
