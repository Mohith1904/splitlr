import '../app/state.dart';
import '../core/dates.dart';
import '../core/interest.dart';
import '../core/loans.dart';
import '../core/money.dart';
import '../data/books.dart';
import '../data/ledger.dart' show publicTerms;
import '../data/models.dart';
import 'group_settings.dart' show SwitchRow;
import 'kit.dart';
import 'private_actions.dart';
import 'wall_hero.dart';

/// The space you two share, made if there isn't one yet, with them in it if they can be.
Future<Group> sharedWith(WidgetRef ref, Person p) async {
  final ledger = ref.read(ledgerProvider);
  final all = ref.read(recentGroupsProvider);
  final g = ledger.existingDirect(p, all) ?? await ledger.loadGroup(await ledger.directWith(p, all));
  return ledger.withFriendIn(p, g);
}

/// Shows someone what you wrote down about the two of you: all of it or some,
/// every entry with its own date, note and photo.
class MakePublicPage extends ConsumerStatefulWidget {
  const MakePublicPage(this.pid, {super.key});
  final String pid;

  @override
  ConsumerState<MakePublicPage> createState() => _MakePublicPageState();
}

class _MakePublicPageState extends ConsumerState<MakePublicPage> {
  /// Ticked entries. Null until the page has something to tick.
  Set<String>? _picked;
  bool _terms = true, _interest = false;
  bool? _open;
  int _tries = 0;

  void _toggle(Loan l) => setState(() => _picked!.contains(l.id) ? _picked!.remove(l.id) : _picked!.add(l.id));

  @override
  Widget build(BuildContext context) {
    final person = ref.watch(personProvider(widget.pid));
    final book = ref.watch(privateBookProvider(widget.pid));
    final can = book == null ? null : showable(book);
    final fallback = '/private/${widget.pid}';
    if (person == null || can == null || can.isEmpty) {
      return AppPage(
        title: 'Make it public',
        fallback: fallback,
        children: [
          if (ref.watch(allLoansProvider).hasValue && ref.watch(allPeopleProvider).hasValue)
            Panel(
              padding: const EdgeInsets.all(24),
              child: Text('Nothing personal left here', style: Type.heading),
            )
          else
            const Loading(),
        ],
      );
    }

    final first = person.name.split(' ').first;
    final picked = _picked ??= {for (final l in can.open) l.id};
    final all = [...can.open, ...can.settled];
    final chosen = all.where((l) => picked.contains(l.id)).toList();
    final interest = can.interestOn(chosen);
    final sums = can.sums(chosen);
    if (_interest) interest.forEach((cur, v) => sums[cur] = (sums[cur] ?? 0) + v);
    // As your friend gets it: shared bills have a lower limit than your own notes.
    final terms = chosen.map((l) => publicTerms(l.terms)).nonNulls.toSet();
    final rest = <String, int>{
      for (final cur in book!.byCurrency.keys)
        if (summariseLoans(
              book.loans.where((l) => l.currency == cur && !picked.contains(l.id)).map((l) => l.event),
              cur,
            ).balance
            case final b when b != 0)
          cur: b,
    };
    String money(Map<String, int> m) => [for (final e in m.entries) formatMoney(e.value.abs(), e.key)].join(' + ');
    sums.removeWhere((_, v) => v == 0);
    final side = sums.isEmpty || sums.values.any((v) => v > 0) == sums.values.any((v) => v < 0)
        ? 0
        : sums.values.first.sign;
    final direct = ref.watch(ledgerProvider).existingDirect(person, ref.watch(recentGroupsProvider));
    final joined = person.uid != null || (direct?.active.any((m) => m.uid != null && !_isMe(m)) ?? false);
    final open = _open ?? person.open;
    Widget row(Loan l) => _PickRow(
      l,
      on: picked.contains(l.id),
      terms: _terms ? publicTerms(l.terms) : null,
      // So the list adds up to the amount on top.
      less: can.givenByMe(l) != (side >= 0),
      onTap: () => _toggle(l),
    );

    return AppPage(
      title: 'Make it public',
      fallback: fallback,
      problem: _tries > 0 && chosen.isEmpty ? 'Tick at least one' : null,
      tries: _tries,
      bottom: BusyButton(
        label: 'Show $first',
        icon: LucideIcons.eye,
        onPressed: () => _show(person, can, chosen, _interest ? interest : const {}, joined: joined, open: open),
      ),
      children: [
        WallHero(
          name: person.name,
          tone: side,
          line: '$first will see',
          // Everyone else can tell by the colour of the wall.
          said: side == 0 ? null : '$first will see that ${side > 0 ? 'they owe you' : 'you owe them'}',
          amount: sums.isEmpty ? formatMoney(0, all.first.currency) : money(sums),
          notes: [
            if (chosen.isNotEmpty) joined ? 'They get one message' : 'Once they join',
            if (rest.isNotEmpty) '${money(rest)} stays personal',
          ],
        ),
        if (can.open.isNotEmpty) ...[
          _heading(first, can.settled.isEmpty ? null : 'Open', can.open),
          Panel.rows([for (final l in can.open) row(l)]),
        ],
        if (can.settled.isNotEmpty) ...[
          _heading(first, 'Settled', can.settled),
          Panel.rows([for (final l in can.settled) row(l)]),
        ],
        const SizedBox(height: 14),
        Panel.rows([
          if (terms.isNotEmpty)
            SwitchRow(
              icon: LucideIcons.percent,
              title: terms.map((t) => t.rateText).toSet().length == 1
                  ? 'Keep the ${terms.first.rateText}'
                  : 'Keep the interest',
              text: _terms ? 'Free until at least ${shortDay(addDays(today(), 7))}' : null,
              value: _terms,
              onChanged: (v) => setState(() => _terms = v),
            ),
          if (interest.isNotEmpty)
            SwitchRow(
              icon: LucideIcons.history,
              title: 'Add the interest so far, ${money(interest)}',
              text: '$first may not know about it yet',
              value: _interest,
              onChanged: (v) => setState(() => _interest = v),
            ),
          SwitchRow(
            icon: LucideIcons.eye,
            title: 'Show $first new ones too',
            value: open,
            onChanged: (v) => setState(() => _open = v),
          ),
          for (final e in book.balances.entries)
            ChoiceField(
              icon: LucideIcons.usersRound,
              label: 'Only show the sum, ${formatMoney(e.value.abs(), e.key)}',
              value: null,
              onTap: () => moveToShared(context, ref, person, e.value, e.key, _reason(book, e.key)),
            ),
        ]),
      ],
    );
  }

  /// What the only open loan was for, to use as the bill's name.
  static String? _reason(PrivateBook b, String cur) {
    final open = b.byCurrency[cur]?.open ?? const [];
    if (open.length != 1) return null;
    return b.loans.where((l) => l.id == open.single.event.id).firstOrNull?.note;
  }

  bool _isMe(Member m) => m.uid == ref.read(meProvider).uid;

  /// How many of a list are ticked, and a button to tick all or none. Only one
  /// list needs no name.
  Widget _heading(String first, String? name, List<Loan> list) {
    final ticked = list.where((l) => _picked!.contains(l.id)).length;
    final every = ticked == list.length;
    final count = '$ticked of ${list.length}';
    return Semantics(
      label: 'Tick what $first may see',
      child: SectionTitle(
        name ?? count,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (name != null) Text(count, style: Type.small.copyWith(color: context.c.muted)),
            TextButton(
              onPressed: () => setState(() {
                for (final l in list) {
                  every ? _picked!.remove(l.id) : _picked!.add(l.id);
                }
              }),
              child: Text(every ? 'None' : 'All'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _show(
    Person p,
    Showable can,
    List<Loan> chosen,
    Map<String, int> interest, {
    required bool joined,
    required bool open,
  }) async {
    if (chosen.isEmpty) return setState(() => _tries++);
    final first = p.name.split(' ').first;
    final one = chosen.length == 1;
    final what = chosen.any((l) => l.photoId != null) ? 'date, note and photo' : 'date and note';
    final ok = await confirm(
      context,
      title: 'Show $first ${one ? '1 entry' : '${chosen.length} entries'}?',
      text:
          '${one ? 'With' : 'Each with'} its $what. '
          "You can't make ${one ? 'it' : 'them'} personal again.",
      action: one ? 'Show it' : 'Show them',
    );
    if (!ok || !mounted) return;

    final ledger = ref.read(ledgerProvider);
    final photos = ref.read(photosProvider);
    final exchange = ref.read(ratesProvider);
    final mine = 'users/${ref.read(meProvider).uid}';
    final group = await sharedWith(ref, p);
    final rates = <String, double>{};
    for (final (id, cur, day) in [
      for (final l in chosen) (l.id, l.currency, l.date),
      for (final cur in interest.keys) (cur, cur, today()),
    ]) {
      final rate = await exchange.rate(cur, group.currency, day: day);
      if (rate == null) return toast('Go online to get the exchange rate');
      rates[id] = rate;
    }
    final copies = {
      for (final l in chosen)
        if (l.photoId case final id?) l.id: await photos.copy(mine, id, 'groups/${group.id}'),
    };
    await ledger.showLoans(
      person: p,
      group: group,
      loans: chosen,
      givenByMe: can.givenByMe,
      terms: _terms,
      interest: interest,
      rates: rates,
      photos: copies,
    );
    if (open != p.open) await ledger.editPerson(p, open: open);
    if (!mounted) return;
    context.pushReplacement('/people/p-${p.id}');
    toast(
      joined ? '$first can see ${one ? 'it' : 'them'} now' : '$first will see ${one ? 'it' : 'them'} once they join',
      done: true,
    );
  }
}

/// On the page about someone who sees new entries at once, to stop that again.
class ShowsNew extends ConsumerWidget {
  const ShowsNew(this.person, {super.key});
  final Person person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = person.name.split(' ').first;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        child: SwitchRow(
          icon: LucideIcons.eye,
          title: 'Show $first new ones too',
          value: person.open,
          onChanged: (v) => attempt(() async {
            await ref.read(ledgerProvider).editPerson(person, open: v);
            if (!v) toast('New ones about $first stay personal');
          }),
        ),
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow(this.loan, {required this.on, required this.terms, required this.less, required this.onTap});
  final Loan loan;

  /// The interest that goes with it, if any.
  final Terms? terms;
  final bool on, less;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = loan;
    final words = l.note?.split('\n').first.trim() ?? '';
    final amount = '${less ? '\u2212' : ''}${formatMoney(l.amount, l.currency)}';
    // Whether it was lent or borrowed shows in the amount.
    final plain = words.isNotEmpty && l.kind.isLoan;
    final more = [
      if (words.isNotEmpty && !plain) l.kind.word,
      if (l.due != null) 'Due ${friendlyDay(l.due!)}',
      if (terms case final t?) t.overOn(today()) ? t.rateText : t.text(start: l.date),
    ];
    return MergeSemantics(
      child: RowTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(value: on, onChanged: (_) => onTap()),
            const SizedBox(width: 4),
            DayMark(l.date, month: true),
          ],
        ),
        title: words.isEmpty ? l.kind.word : words,
        said: words.isEmpty ? l.kind.label : null,
        subtitle: [for (final (i, m) in more.indexed) i == 0 ? m : m[0].toLowerCase() + m.substring(1)].join(', '),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (l.photoId != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(LucideIcons.camera, size: 17, color: c.muted, semanticLabel: 'with its photo'),
              ),
            Text(
              amount,
              semanticsLabel: plain ? '${l.kind.label} $amount' : null,
              style: Type.amount.copyWith(color: on ? null : c.muted),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
