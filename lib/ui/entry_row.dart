import '../core/balances.dart';
import '../core/dates.dart';
import '../core/interest.dart';
import '../core/money.dart';
import '../data/books.dart';
import '../data/models.dart';
import 'group_bits.dart';
import 'kit.dart';

/// One expense or payment in a list, with what it means for you.
class EntryRow extends StatelessWidget {
  const EntryRow(
    this.group,
    this.entry, {
    super.key,
    required this.meId,
    this.showGroup = false,
    this.underMonth = false,
    this.book,
  });

  final Group group;
  final Entry entry;
  final String? meId;

  /// Adds the group's name, for lists that mix groups.
  final bool showGroup;

  /// In a list that has the month as a heading, so the day is enough.
  final bool underMonth;

  /// For saying until when a bill that is still open costs nothing.
  final GroupBook? book;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final e = entry;
    final involved = e.paid.containsKey(meId) || e.owed.containsKey(meId);
    void open() => context.push('/groups/${group.id}/e/${e.id}');

    if (!e.isExpense) {
      final tone = e.owed.containsKey(meId)
          ? c.jade
          : involved
          ? c.ink
          : c.muted;
      return _frame(
        context,
        open,
        icon: BillPic.of(e.kind == EntryKind.payment ? 'paid' : 'trip'),
        title: paymentWay(group, e, meId),
        said: paymentWords(group, e, meId),
        // What goes in and out of the pool is about everyone.
        faint: !involved && e.kind == EntryKind.payment,
        subtitle: [if (showGroup && !group.isDirect) group.name, if (involved) ?interestWords(e)].join('. '),
        trailing: Text(formatMoney(e.handed, e.currency), style: Type.amount.copyWith(color: tone)),
      );
    }

    final net = e.line.net[meId] ?? 0;
    final payer = paidBy(group, e.paid, meId);
    final terms = e.terms != null && (book?.openOf(e.id).any((x) => x.$1 == meId || net > 0) ?? false) ? e.terms : null;
    String about(String paid) => [
      // Without a group it says who it was with, unless they paid.
      if (showGroup && !group.isDirect) group.name else if (showGroup && e.paid.containsKey(meId)) 'With $_friend',
      paid,
      if (terms != null) _about(terms),
    ].join('. ');
    return _frame(
      context,
      open,
      icon: BillPic.entry(e),
      title: e.title,
      faint: !involved,
      subtitle: about('$payer$together${formatMoney(e.amount, e.currency)}'),
      subtitleSaid: about('${payer == 'You' ? 'you' : payer} paid ${formatMoney(e.amount, e.currency)}'),
      trailing: involved
          ? Owed(net, e.currency, positive: 'you lent', negative: 'you owe')
          : Semantics(label: 'not involved', child: const SizedBox.shrink()),
    );
  }

  /// The other one, between two people.
  String get _friend => firstName(group, group.members.keys.firstWhere((id) => id != meId, orElse: () => ''));

  /// Free time that is left, or what the interest comes to: yours, or that of
  /// everyone when you're the one who paid.
  String _about(Terms t) {
    if (!t.overOn(today())) return 'Free until ${shortDay(t.freeUntil)}';
    final cost = book!.interest.soFar[entry.id] ?? const <String, int>{};
    final sum = entry.paid.containsKey(meId) ? cost.values.fold(0, (a, v) => a + v) : cost[meId] ?? 0;
    return sum == 0 ? 'Was free until ${shortDay(t.freeUntil)}' : '${formatMoney(sum, book!.group.currency)} interest';
  }

  Widget _frame(
    BuildContext context,
    VoidCallback open, {
    required Widget icon,
    required String title,
    String? said,
    String? subtitle,
    String? subtitleSaid,
    required Widget trailing,
    required bool faint,
  }) => RowTile(
    leading: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DayMark(entry.date, month: !underMonth),
        const SizedBox(width: 10),
        icon,
      ],
    ),
    title: title,
    said: said,
    // Grey for what has nothing to do with you.
    titleStyle: faint ? Type.strong.copyWith(color: context.c.muted) : null,
    subtitle: subtitle,
    subtitleSaid: subtitleSaid,
    trailing: trailing,
    onTap: open,
  );
}

/// `Meena`, or the whole name when there are two of them in the group.
String firstName(Group g, String id) {
  final name = g.nameOf(id), first = name.split(' ').first;
  final same = g.members.values.where((m) => m.name.split(' ').first == first);
  return id == poolId || same.length > 1 ? name : first;
}

/// `Ravi paid you`, `You paid the pool`, or `You let Ravi off` for an amount that
/// was written off.
String paymentWords(Group g, Entry e, String? meId) {
  String names(Map<String, int> who, String me) => who.keys.map((id) => id == meId ? me : firstName(g, id)).join(', ');
  return switch (e.kind) {
    EntryKind.poolIn => '${names(e.paid, 'You')} paid the pool',
    EntryKind.poolOut => 'Pool paid ${names(e.owed, 'you')}',
    _ when e.method == 'writeOff' => '${names(e.owed, 'You')} let ${names(e.paid, 'you')} off',
    _ => '${names(e.paid, 'You')} paid ${names(e.owed, 'you')}',
  };
}

/// The same with an arrow, for lists: `You → Meena`.
String paymentWay(Group g, Entry e, String? meId) {
  String names(Map<String, int> who, String me) => who.keys.map((id) => id == meId ? me : firstName(g, id)).join(', ');
  return switch (e.kind) {
    EntryKind.poolIn => '${names(e.paid, 'You')} \u2192 Pool',
    EntryKind.poolOut => 'Pool \u2192 ${names(e.owed, 'You')}',
    _ when e.method == 'writeOff' => paymentWords(g, e, meId),
    _ => '${names(e.paid, 'You')} \u2192 ${names(e.owed, 'You')}',
  };
}

/// The interest in a payment: `With ₹40 interest`, or only `Interest` when there
/// was nothing else in it.
String? interestWords(Entry e) {
  if (e.interest > 0) return e.amount == 0 ? 'Interest' : 'With ${formatMoney(e.interest, e.currency)} interest';
  return e.letGo > 0 ? '${formatMoney(e.letGo, e.currency)} interest waived' : null;
}

/// Expenses under month headings.
class EntryList extends StatelessWidget {
  const EntryList({super.key, required this.group, required this.entries, required this.meId, this.limit, this.book});
  final Group group;
  final GroupBook? book;
  final List<Entry> entries;
  final String? meId;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final byMonth = <String, List<Entry>>{};
    final now = today();
    for (final e in entries.take(limit ?? entries.length)) {
      final month = monthNames[e.date.month - 1];
      byMonth.putIfAbsent(e.date.year == now.year ? month : '$month ${e.date.year}', () => []).add(e);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, m) in byMonth.entries.indexed) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(12, i == 0 ? 4 : 20, 0, 8),
            child: Semantics(
              header: true,
              child: Text(m.key, style: Type.small.copyWith(color: context.c.muted, fontSize: 14)),
            ),
          ),
          Panel.rows([for (final e in m.value) EntryRow(group, e, meId: meId, underMonth: true, book: book)]),
        ],
      ],
    );
  }
}

/// Who still has to pay whom. Yours are a name and a colour, the others `Kabir →
/// Meena`. A screen reader says it in words.
class DebtRow extends StatelessWidget {
  const DebtRow(this.book, this.debt, {super.key, this.note, required this.onTap});
  final GroupBook book;
  final Debt debt;

  /// The interest that comes on top, for example.
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c, g = book.group;
    final Debt(:from, :to) = debt;
    final pay = from == book.meId, get = to == book.meId, face = pay ? to : from;
    final (payer, payee) = (firstName(g, from), firstName(g, to));
    final amount = formatMoney(debt.amount, g.currency);
    return Said(
      label: ['${pay ? 'You pay' : '$payer pays'} ${get ? 'you' : payee} $amount', ?note].join(', '),
      onTap: onTap,
      child: RowTile(
        leading: Avatar(g.nameOf(face), photoUrl: g.members[face]?.photoUrl, size: 36),
        title: pay
            ? payee
            : get
            ? payer
            : '$payer → $payee',
        titleStyle: pay || get ? Type.strong : Type.body,
        subtitle: note,
        trailing: Text(
          amount,
          style: Type.amount.copyWith(
            color: pay
                ? c.orange
                : get
                ? c.jade
                : c.ink,
          ),
        ),
        chevron: true,
        onTap: onTap,
      ),
    );
  }
}

/// A heading with a few quiet words at its right.
class NotedTitle extends StatelessWidget {
  const NotedTitle(this.text, this.note, {super.key, this.top = 26});
  final String text;
  final String? note;
  final double top;

  @override
  Widget build(BuildContext context) => note == null
      ? SectionTitle(text, top: top)
      : MergeSemantics(
          child: SectionTitle(
            text,
            top: top - 8,
            trailing: Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Text(
                  note!,
                  textAlign: TextAlign.end,
                  style: Type.small.copyWith(color: context.c.muted),
                ),
              ),
            ),
          ),
        );
}

/// Room between two parts of a page that explain themselves. A screen reader still
/// hears a heading there.
class SpokenTitle extends StatelessWidget {
  const SpokenTitle(this.text, {super.key, this.room = 14});
  final String text;
  final double room;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    label: text,
    child: SizedBox(width: double.infinity, height: room),
  );
}
