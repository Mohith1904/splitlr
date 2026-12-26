import 'package:collection/collection.dart';

import '../app/state.dart';
import '../core/balances.dart' show poolId;
import '../core/dates.dart';
import '../core/interest.dart';
import '../core/money.dart';
import '../core/pictures.dart';
import '../core/split.dart';
import '../data/books.dart';
import '../data/models.dart';
import 'activity.dart';
import 'bill_pictures.dart';
import 'entry_row.dart';
import 'group_bits.dart';
import 'kit.dart';
import 'photo_view.dart';

/// One expense or payment: who paid, who owes, the photo, comments and every
/// change made to it.
class ExpensePage extends ConsumerStatefulWidget {
  const ExpensePage({super.key, required this.gid, required this.eid});
  final String gid, eid;

  @override
  ConsumerState<ExpensePage> createState() => _ExpensePageState();
}

class _ExpensePageState extends ConsumerState<ExpensePage> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final gid = widget.gid;
    final g = ref.watch(groupProvider(gid));
    final all = ref.watch(entriesProvider(gid)).value;
    final e = all?.where((e) => e.id == widget.eid).firstOrNull;
    if (g == null || e == null) {
      final missing = all != null || ref.watch(allGroupsProvider).hasValue && g == null;
      return AppPage(
        title: '',
        titleWidget: const Text('', semanticsLabel: 'Bill'),
        fallback: '/groups/$gid',
        children: [if (missing) const EmptyNote(title: "This bill isn't in your groups") else const Loading()],
      );
    }

    final ledger = ref.watch(ledgerProvider);
    final book = ref.watch(bookProvider(gid));
    final meId = g.memberOf(ref.watch(meProvider).uid)?.id;
    String who(String id) => id == meId ? 'You' : firstName(g, id);
    final net = e.line.net[meId] ?? 0;
    final comments = (ref.watch(commentsProvider(gid)).value ?? const <Comment>[])
        .where((x) => x.entryId == e.id)
        .sortedBy((x) => x.at);
    final history = (ref.watch(activityProvider(gid)).value ?? const <Activity>[])
        .where((a) => a.entryId == e.id && a.type != 'commented')
        .sortedBy((a) => a.at)
        .reversed
        .toList();
    // Bills from another app and repeating ones have no history of being added.
    const later = {'edited', 'deleted', 'restored'};
    final added = history.where((a) => !later.contains(a.type)).lastOrNull;
    final repeat = e.recurringId == null
        ? null
        : (ref.watch(recurringProvider(gid)).value ?? const <Recurring>[])
              .where((r) => r.id == e.recurringId && !r.stopped)
              .firstOrNull;

    final people = {...e.paid.keys, ...e.owed.keys}.toList()
      ..sort((a, b) {
        if (a == meId) return -1;
        if (b == meId) return 1;
        return g.nameOf(a).compareTo(g.nameOf(b));
      });
    // The same share for all of them is said once. Whoever only paid would look like
    // they have one too, so then it's written out. The trip pool wouldn't.
    final sharers = people.where((id) => id != poolId);
    final shares = {for (final id in sharers) e.owed[id] ?? 0};
    final each = sharers.length > 1 && shares.length == 1 ? shares.single : null;
    String? paid(String id) => (e.paid[id] ?? 0) == 0 ? null : 'Paid ${formatMoney(e.paid[id]!, e.currency)}';

    void delete() {
      attempt(() => ledger.setEntryDeleted(g, e, true));
      goBack(context, '/groups/$gid');
      toast(
        '${e.isExpense ? e.title : 'Payment'} deleted',
        action: 'Undo',
        onAction: () {
          attempt(() => ledger.setEntryDeleted(g, e, false));
        },
      );
    }

    return AppPage(
      title: '',
      titleWidget: Text('', semanticsLabel: e.isExpense ? 'Bill' : 'Payment'),
      fallback: '/groups/$gid',
      actions: e.deleted
          ? const []
          : [
              IconButton(
                icon: const Icon(LucideIcons.pencil),
                tooltip: 'Edit',
                onPressed: () =>
                    context.push(e.isExpense ? '/groups/$gid/e/${e.id}/edit' : '/groups/$gid/settle?edit=${e.id}'),
              ),
              IconButton(icon: const Icon(LucideIcons.trash2), tooltip: 'Delete', onPressed: delete),
            ],
      children: [
        if (e.deleted) ...[
          Notice(
            'Deleted, so it no longer counts',
            icon: LucideIcons.trash2,
            action: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(
                onPressed: () => attempt(() => ledger.setEntryDeleted(g, e, false)),
                child: const Text('Restore'),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!e.isExpense)
              const BillPic.of('paid', size: 56)
            else if (e.deleted)
              BillPic.entry(e, size: 56)
            else
              Tooltip(
                message: 'Change the picture',
                child: PressPicture(
                  grow: 1.1,
                  onTap: () => _pickPicture(g, e),
                  child: Semantics(button: true, label: 'Change the picture', child: BillPic.entry(e, size: 56)),
                ),
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.isExpense ? e.title : paymentWords(g, e, meId), style: Type.heading),
                  OneLine(formatMoney(e.handed, e.currency), style: Type.title.copyWith(fontSize: 30)),
                  // What it comes to for you, on its own: not what is still open.
                  if (e.isExpense && net != 0 && !e.deleted)
                    Text(
                      '${net > 0 ? 'You get' : 'You owe'} ${formatMoney(net.abs(), e.currency)} for this',
                      style: Type.strong.copyWith(color: c.forAmount(net)),
                    ),
                  if (interestWords(e) case final words?) Text(words, style: Type.small.copyWith(color: c.muted)),
                  if (e.currency != g.currency)
                    Text(
                      '${formatMoney(convertMinor(e.amount, e.currency, g.currency, e.rate), g.currency)} at ${Currency.of(g.currency).symbol}${_rate(e.rate)} per ${e.currency}',
                      style: Type.small.copyWith(color: c.muted),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      friendlyDay(e.date),
                      if (!e.isExpense) ?methodWords(e.method) else if (e.category != 'other') e.categoryInfo.label,
                      if (!g.isDirect) g.name,
                    ].join(', '),
                    style: Type.small.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (repeat != null) ...[
          const SizedBox(height: 14),
          Notice(
            '${repeat.repeat.label}, next ${shortDay(repeat.repeat.next(repeat.start, addDays(repeat.last, 1)))}',
            icon: LucideIcons.repeat,
            action: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () async {
                if (await confirm(
                  context,
                  title: 'Stop repeating?',
                  text: 'Bills already added stay',
                  action: 'Stop',
                )) {
                  attempt(() => ledger.stopRepeating(gid, repeat.id));
                }
              },
              child: const Text('Stop repeating'),
            ),
          ),
        ],
        if (e.isExpense) ...[
          NotedTitle(_split(e.split.mode), each == null ? null : '${formatMoney(each, e.currency)} each'),
          Panel.rows([
            for (final id in people)
              RowTile(
                dense: true,
                leading: id == 'pool'
                    ? const IconBadge(LucideIcons.piggyBank, size: 36)
                    : Avatar(g.nameOf(id), photoUrl: g.members[id]?.photoUrl, size: 36),
                title: who(id),
                // The heading says it once for all of them.
                said: each == null || id == poolId ? null : '${who(id)}, share ${formatMoney(each, e.currency)}',
                subtitle: each == null ? paid(id) : null,
                trailing: each != null
                    ? Text(paid(id) ?? '', style: Type.small.copyWith(color: c.muted))
                    : (e.owed[id] ?? 0) == 0
                    ? null
                    : ToldAmount('share', formatMoney(e.owed[id]!, e.currency)),
              ),
          ]),
        ],
        if (e.terms != null && e.isExpense && !e.deleted && book != null)
          Padding(padding: const EdgeInsets.only(top: 14), child: _InterestPanel(book, e)),
        if (e.split.mode == SplitMode.items && e.split.items.isNotEmpty) ...[
          const SectionTitle('Items'),
          Panel.rows([
            for (final i in e.split.items)
              RowTile(
                dense: true,
                title: i.qty > 1 ? '${i.qty} × ${i.name}' : i.name,
                subtitle: sharers.length > 2 && sharers.every((id) => i.shares[id] == 1)
                    ? 'Everyone'
                    : nameList([
                        for (final s in i.shares.entries)
                          if (s.value > 0) s.value > 1 ? '${who(s.key)} ×${s.value}' : who(s.key),
                      ], show: 5),
                trailing: Text(formatMoney(i.amount, e.currency), style: Type.amount),
              ),
            for (final (label, v) in [
              ('Tax', e.split.extras.tax),
              ('Charges', e.split.extras.service),
              ('Tip', e.split.extras.tip),
              ('Discount', -e.split.extras.discount),
            ])
              if (v != 0)
                RowTile(
                  dense: true,
                  title: label,
                  titleStyle: Type.body,
                  trailing: Text(formatMoney(v, e.currency), style: Type.amount),
                ),
          ]),
        ],
        if (e.note != null) ...[
          const SpokenTitle('Note'),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(LucideIcons.pencilLine, size: 20, color: c.muted),
                ),
                const SizedBox(width: 14),
                Expanded(child: SelectableText(e.note!, style: Type.body)),
              ],
            ),
          ),
        ],
        if (e.photoId != null) ...[
          const SpokenTitle('Photo'),
          Panel(
            child: PhotoStrip(owner: 'groups/$gid', photoId: e.photoId),
          ),
        ],
        const SpokenTitle('Comments', room: 22),
        for (final x in comments) _CommentBubble(x, mine: x.byUid == ref.watch(meProvider).uid),
        TextField(
          controller: _comment,
          minLines: 1,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Add a comment',
            suffixIcon: IconButton(
              icon: const Icon(LucideIcons.sendHorizontal, size: 20),
              tooltip: 'Send',
              onPressed: () => _send(g, e),
            ),
          ),
          onSubmitted: (_) => _send(g, e),
        ),
        if (history.any((a) => later.contains(a.type))) ...[
          const SectionTitle('History'),
          Panel.rows([for (final a in history) ActivityRow(a, group: g, history: true)]),
          if (added == null) ?_added(e, null),
        ] else
          ?_added(e, added),
      ],
    );
  }

  void _send(Group g, Entry e) {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    _comment.clear();
    attempt(() => ref.read(ledgerProvider).addComment(g, e, text));
  }

  Future<void> _pickPicture(Group g, Entry e) async {
    final now = isPicture(e.pic) ? e.pic! : billPicture(e.title, e.category, seed: e.id);
    final look = lookAt(e.title);
    final id = await pickBillPicture(context, title: e.title, picture: now, look: look);
    if (id == null || id == now) return;
    final ledger = ref.read(ledgerProvider);
    attempt(
      () => ledger.saveEntry(
        g,
        e.copyWith(pic: id, category: categoryOfPicture(id)),
        before: e.copyWith(pic: now),
      ),
    );
    final words = billKey(e.title);
    if (words.isNotEmpty && !(look?.pictures.contains(id) ?? false)) {
      attempt(() => ledger.rememberPicture(words, id));
    }
  }

  /// `Added by you, 11 Dec`, at the end of the page.
  Widget? _added(Entry e, Activity? a) {
    final by = a?.by ?? e.createdBy, at = a?.at ?? e.createdAt;
    if (by == null) return null;
    final mine = a == null ? by == ref.read(ledgerProvider).myName : a.byUid == ref.read(meProvider).uid;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
      child: Text(
        ['Added by ${mine ? 'you' : by}', if (at != null) whenDone(at)].join(', '),
        style: Type.small.copyWith(color: context.c.muted),
      ),
    );
  }

  static String _split(SplitMode m) => switch (m) {
    SplitMode.equal => 'Split equally',
    SplitMode.exact => 'Split by amount',
    SplitMode.percent => 'Split by percent',
    SplitMode.shares => 'Split by shares',
    SplitMode.adjust => 'Split with adjustments',
    SplitMode.items => 'Split by item',
  };

  static String _rate(double r) => r >= 10 ? r.toStringAsFixed(2) : r.toStringAsFixed(4);
}

/// Until when a bill is free, and how that is going. Whoever has to pay reads
/// what it means for them, whoever paid reads who is left and can be kind about
/// it. Everyone else only sees what was agreed.
class _InterestPanel extends ConsumerWidget {
  const _InterestPanel(this.book, this.bill);
  final GroupBook book;
  final Entry bill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final terms = bill.terms!;
    final g = book.group, cur = g.currency, me = book.meId;
    final open = book.openOf(bill.id);
    final cost = book.interest.soFar[bill.id] ?? const <String, int>{};
    final over = terms.overOn(today());
    final paid = bill.paid.containsKey(me);
    String money(int v) => formatMoney(v, cur);
    Widget say(String words) => Text(words, style: Type.small.copyWith(color: c.muted));

    /// Followed by faces, with what each of them has to pay in [amounts]. A screen
    /// reader says their names.
    Widget about(String words, Iterable<String> ids, {Map<String, int> amounts = const {}}) {
      final who = [for (final id in ids) (id, g.nameOf(id), amounts[id])]..sort((a, b) => a.$2.compareTo(b.$2));
      return Semantics(
        label: '$words: ${nameList([for (final (_, name, v) in who) v == null ? name : '$name ${money(v)}'], show: 5)}',
        excludeSemantics: true,
        child: Wrap(
          spacing: amounts.isEmpty ? 6 : 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            say(words),
            for (final (id, name, v) in who)
              // A face and its amount stay on one line.
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 5,
                children: [
                  Tooltip(
                    message: name,
                    child: Avatar(name, photoUrl: g.members[id]?.photoUrl, size: 22),
                  ),
                  if (v != null) say(money(v)),
                ],
              ),
          ],
        ),
      );
    }

    final sum = cost.values.fold(0, (a, v) => a + v);
    final my = open.where((x) => x.$1 == me).firstOrNull?.$2;
    final mine = cost[me] ?? 0;
    final owers = {for (final (id, _) in open) id};
    final lines = [
      if (my != null) ...[
        if (!over)
          say('${money(my.left)} left to pay')
        else if (my.left == 0)
          say("Only ${money(my.interest)} interest left. It won't grow.")
        else if (mine == 0)
          say("That's about ${money(_monthly(my))} a month")
        else
          say('${money(mine)} interest so far, about ${_pace(my)} more'),
      ] else if (bill.owed.containsKey(me) && !paid)
        say(mine > 0 ? 'All paid, with ${money(mine)} interest' : 'You paid in time'),
      if (paid)
        if (open.isEmpty)
          say(sum == 0 ? 'Everyone paid in time' : 'All paid, with ${money(sum)} interest')
        else if (!over || sum == 0)
          about('Still to pay', owers)
        else
          about('${money(sum)} interest so far', cost.keys, amounts: cost.length == 1 ? const {} : cost),
    ];
    // A name that nobody has taken yet can't do it.
    final mayEase = open.isNotEmpty && (paid || bill.paid.keys.every((id) => !(g.members[id]?.joined ?? true)));

    return Panel(
      child: Semantics(
        button: mayEase,
        hint: mayEase ? 'Change or remove it' : null,
        child: InkWell(
          onTap: mayEase ? () => _change(context, ref) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Row(
              children: [
                Icon(LucideIcons.percent, size: 20, color: c.muted),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(terms.text(), style: Type.strong),
                      ...lines,
                    ],
                  ),
                ),
                if (mayEase) ...[const SizedBox(width: 8), Icon(LucideIcons.chevronRight, size: 18, color: c.faint)],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// What whoever paid can still do about it: move the day, or take all of it away.
  Future<void> _change(BuildContext context, WidgetRef ref) => showSheet<void>(
    context,
    (sheet) => SheetBody(
      title: 'Interest',
      padded: false,
      children: [
        ChoiceField(
          icon: LucideIcons.calendar,
          label: 'Free until',
          value: shortDay(bill.terms!.freeUntil),
          onTap: () => _moreTime(sheet, ref),
        ),
        ChoiceField(icon: LucideIcons.trash2, label: 'Remove interest', value: null, onTap: () => _remove(sheet, ref)),
      ],
    ),
  );

  int _monthly(OpenPart p) {
    final t = p.terms!, step = interestStep(book.group.currency);
    return (p.left * (t.monthly ? t.rate : t.rate / 12) / 100 / step).round() * step;
  }

  /// `₹2 a day`, or `₹6 a month` when a day is less than one.
  String _pace(OpenPart p) {
    final month = _monthly(p), step = interestStep(book.group.currency);
    final day = month ~/ 30 ~/ step * step;
    return day >= step
        ? '${formatMoney(day, book.group.currency)} a day'
        : '${formatMoney(month, book.group.currency)} a month';
  }

  Future<void> _moreTime(BuildContext sheet, WidgetRef ref) async {
    final now = bill.terms!;
    final first = addDays(today(), 1);
    final later = addDays(now.freeUntil.isAfter(today()) ? now.freeUntil : today(), 14);
    final day = await pickDate(sheet, later, first: first);
    if (day == null || dayKey(day) == dayKey(now.freeUntil)) return;
    if (sheet.mounted) Navigator.pop(sheet);
    attempt(() async {
      await ref.read(ledgerProvider).saveEntry(book.group, bill.withTerms(now.until(day)), before: bill);
      toast('Free until ${shortDay(day)}');
    });
  }

  Future<void> _remove(BuildContext sheet, WidgetRef ref) async {
    if (!await confirm(
      sheet,
      title: 'Remove the interest?',
      text: 'Everyone owes only their share',
      action: 'Remove',
    )) {
      return;
    }
    if (sheet.mounted) Navigator.pop(sheet);
    attempt(() async {
      await ref.read(ledgerProvider).saveEntry(book.group, bill.withTerms(null), before: bill);
      toast('Interest removed');
    });
  }
}

class _CommentBubble extends StatelessWidget {
  const _CommentBubble(this.x, {required this.mine});
  final Comment x;
  final bool mine;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Avatar(x.by, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: mine ? 'You' : x.by, style: Type.smallStrong),
                    TextSpan(
                      text: '   ${friendlyTime(x.at)}',
                      style: Type.tiny.copyWith(color: context.c.muted),
                    ),
                  ],
                ),
              ),
              Text(x.text, style: Type.body),
            ],
          ),
        ),
      ],
    ),
  );
}
