import 'package:collection/collection.dart';

import '../app/state.dart';
import '../core/dates.dart';
import '../core/loans.dart';
import '../core/money.dart';
import '../core/remind.dart';
import '../data/books.dart';
import '../data/models.dart';
import '../services/pay.dart';
import 'balance_line.dart';
import 'kit.dart';
import 'make_public.dart';
import 'parts.dart';
import 'prefill.dart';
import 'private_actions.dart';
import 'wall_hero.dart';

/// Under the title when large text leaves no room beside it.
const _onlyYou = Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 14), child: OnlyYou());

/// Debts only you know about.
class PrivatePage extends ConsumerWidget {
  const PrivatePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(privateBooksProvider);
    final open = books.where((b) => !b.settled).toList();
    final done = books.where((b) => b.settled).toList();
    final sums = ref.watch(privateOverviewProvider);
    final cur = ref.watch(currencyProvider);
    final totals = [
      if (sums.owedPrivate != 0) _total('You get', sums.owedPrivate, cur, context.c.jade),
      if (sums.owePrivate != 0) _total('You owe', sums.owePrivate, cur, context.c.orange),
    ];
    final add = _AddButton(() => context.push('/private/add'));
    final below = largeText(context);

    return Scaffold(
      appBar: PageBar(
        leading: const BackLink(fallback: '/friends'),
        title: const OneLine('Personal'),
        actions: [
          if (!below) const OnlyYou(),
          IconButton(icon: const Icon(LucideIcons.search), tooltip: 'Search', onPressed: () => context.push('/search')),
        ],
      ),
      body: PageList(
        children: [
          if (below) _onlyYou,
          if (books.isEmpty) ...[
            Panel(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(alignment: Alignment.centerLeft, child: BillPic.of('lock', size: 60)),
                  const SizedBox(height: 14),
                  Text('Write down who owes you', style: Type.heading),
                  const SizedBox(height: 4),
                  Text('Only you see it. They get no message.', style: Type.body.copyWith(color: context.c.muted)),
                  const SizedBox(height: 18),
                  add,
                ],
              ),
            ),
          ] else ...[
            if (totals.isNotEmpty) ...[
              Panel(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                child: below
                    ? Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: totals)
                    : Row(spacing: 12, children: [for (final t in totals) Expanded(child: t)]),
              ),
              const SizedBox(height: 12),
            ],
            add,
            if (open.isNotEmpty) ...[
              const SizedBox(height: 12),
              Panel.rows([for (final b in open) PrivateRow(b)]),
            ],
            if (done.isNotEmpty) ...[
              const SectionTitle('All settled'),
              Panel.rows([for (final b in done) PrivateRow(b)]),
            ],
          ],
          const _Deleted(),
        ],
      ),
    );
  }

  Widget _total(String label, int amount, String cur, Color tone) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Type.small),
      OneLine(formatMoney(amount, cur), style: Type.amountBig.copyWith(color: tone)),
    ],
  );
}

class _AddButton extends StatelessWidget {
  const _AddButton(this.onPressed);
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    icon: const Icon(LucideIcons.plus, size: 20),
    label: const Text('Add', semanticsLabel: 'Add a personal debt'),
  );
}

class PrivateRow extends StatelessWidget {
  const PrivateRow(this.book, {super.key});
  final PrivateBook book;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final due = book.nextDue?.$1.event.due;
    final latest = book.loans.first;
    return RowTile(
      leading: Avatar(book.person.name),
      title: book.person.name,
      subtitle: due != null ? dueText(due) : [if (!book.settled) ?latest.note, friendlyDay(latest.date)].join(', '),
      subtitleColor: due != null && due.isBefore(today()) ? c.orange : null,
      trailing: book.settled ? null : OwedAll(book.balances),
      onTap: () => context.push('/private/${book.person.id}'),
    );
  }
}

/// Everything between you and one person that only you can see.
class PrivatePersonPage extends ConsumerWidget {
  const PrivatePersonPage(this.pid, {super.key});
  final String pid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = ref.watch(personProvider(pid));
    final book = ref.watch(privateBookProvider(pid));
    if (person == null) {
      return AppPage(
        title: 'Personal',
        fallback: '/private',
        children: [
          if (ref.watch(allPeopleProvider).hasValue)
            Panel(
              padding: const EdgeInsets.all(24),
              child: Text("Can't find this person", style: Type.heading),
            )
          else
            const Loading(),
        ],
      );
    }

    void add(LoanKind k) => context.push(
      '/private/add',
      extra: Prefill(personId: pid, kindName: k.name),
    );

    final contact = IconButton(
      icon: const Icon(LucideIcons.contact),
      tooltip: 'Contact details',
      onPressed: () => editPersonSheet(context, person),
    );
    if (book == null) {
      return AppPage(
        title: person.name,
        fallback: '/private',
        actions: [contact],
        children: [
          EmptyNote(
            pictures: const ['lock', 'notebook', 'pencil'],
            title: 'Nothing written down',
            text: person.open ? "It's all in your shared bills" : 'Only you see what you add here',
            action: _AddButton(() => add(LoanKind.lent)),
          ),
          if (person.open) ShowsNew(person),
          _Deleted(pid),
        ],
      );
    }

    final first = person.name.split(' ').first;
    final balances = book.balances;
    final owesMe = balances.values.any((v) => v > 0);
    final iOwe = balances.values.any((v) => v < 0);
    final due = book.nextDue;
    final interest = {
      for (final e in book.byCurrency.entries)
        if (e.value.interest != 0) e.key: e.value,
    };
    final friend = ref.watch(friendProvider('p-$pid'));
    final loans = {for (final l in book.loans) l.id: l};
    final running = _running[book] ??= _runningBalances(book);
    final side = owesMe == iOwe ? 0 : (owesMe ? 1 : -1);
    final canShow = !showable(book).isEmpty;
    final open = [
      for (final MapEntry(key: cur, value: sum) in book.byCurrency.entries)
        for (final o in sum.open) (o, cur),
    ];
    final below = largeText(context);
    final settled = balances.isEmpty;
    // Only one currency can be drawn as one line, and it takes two days to make one.
    final currency = book.byCurrency.keys.first;
    final (steps, end) = book.byCurrency.length == 1
        ? _course[book] ??= _steps(book, currency)
        : (const <BalanceStep>[], null);

    return AppPage(
      title: person.name,
      fallback: '/private',
      actions: [if (!below) const OnlyYou(), contact],
      bottom: FilledButton.icon(
        onPressed: () => add(
          owesMe
              ? LoanKind.gotBack
              : iOwe
              ? LoanKind.paidBack
              : LoanKind.lent,
        ),
        icon: Icon(owesMe ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight, size: 19),
        label: Text(
          owesMe
              ? 'Got back'
              : iOwe
              ? 'Paid back'
              : 'Lent',
          semanticsLabel: owesMe
              ? '$first paid back'
              : iOwe
              ? 'I paid back'
              : 'I lent money',
        ),
      ),
      children: [
        if (below) _onlyYou,
        if (settled)
          QuietHero(name: person.name)
        else
          PassWall(
            name: person.name,
            tone: side,
            amounts: PassWall.of(balances),
            said: [
              for (final e in balances.entries)
                '${e.value > 0 ? '$first owes you' : 'You owe $first'} ${formatMoney(e.value.abs(), e.key)}',
            ].join('. '),
            notes: [
              if (due != null) dueText(due.$1.event.due!),
              // It's in the sum already, or taken off it if it goes the other way.
              for (final MapEntry(key: cur, value: sum) in interest.entries)
                '${sum.interest.sign == sum.balance.sign ? 'With' : 'Less'} ${formatMoney(sum.interest.abs(), cur)} interest',
            ],
          ),
        const SizedBox(height: 18),
        RoundTools([
          RoundTool(
            LucideIcons.plus,
            settled
                ? 'Borrowed'
                : owesMe
                ? 'Lent more'
                : 'Borrowed',
            () => add(owesMe && !settled ? LoanKind.lent : LoanKind.borrowed),
            said: owesMe && !settled ? 'I lent more' : 'I borrowed',
          ),
          if (owesMe) RoundTool(LucideIcons.messageCircle, 'Remind', () => remindSheet(context, ref, book)),
          if (owesMe)
            RoundTool(
              LucideIcons.qrCode,
              'My QR',
              () => myUpiSheet(context, ref, amount: balances['INR'] ?? 0),
              said: 'My QR code',
            ),
          if ((balances['INR'] ?? 0) < 0)
            RoundTool(
              hasPayApps ? LucideIcons.wallet : LucideIcons.qrCode,
              'Pay',
              () => payPerson(context, ref, book, amount: -balances['INR']!),
              said: 'Pay by UPI',
            ),
          for (final e in balances.entries)
            RoundTool(
              LucideIcons.eraser,
              balances.length > 1 ? 'Write off ${Currency.of(e.key).symbol}' : 'Write off',
              () => writeOff(context, ref, person, e.value, e.key),
              said: balances.length > 1 ? 'Write off ${e.key}' : null,
            ),
          if (canShow)
            RoundTool(
              LucideIcons.eye,
              'Make public',
              () => context.push('/private/$pid/show'),
              said: 'Make it public for $first',
            ),
        ]),
        if (person.open) ShowsNew(person),
        if (friend != null && !friend.settled) ...[
          const SizedBox(height: 12),
          Panel(
            child: RowTile(
              leading: const IconBadge(LucideIcons.usersRound),
              title: 'Shared bills',
              trailing: OwedAll(friend.byCurrency),
              onTap: () => context.push('/people/p-$pid'),
            ),
          ),
        ],
        if (open.isNotEmpty) ...[
          const SizedBox(height: 16),
          Panel.rows([for (final (o, cur) in open) _OpenRow(o, loans[o.event.id], cur)]),
        ],
        if (steps.length > 1) ...[
          const SizedBox(height: 10),
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BalanceLine(steps, currency, end: end),
                if (book.usualPayback case final days?)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Usually pays back in ${days == 1 ? '1 day' : '$days days'}',
                      style: Type.small.copyWith(color: context.c.muted),
                    ),
                  ),
              ],
            ),
          ),
        ],
        // A single loan is on the page already.
        if (book.loans.length > 1 || open.isEmpty) ...[
          const SectionTitle('History'),
          Panel.rows([for (final l in book.loans) LoanRow(l, after: running[l.id])]),
        ],
        _Deleted(pid),
      ],
    );
  }

  // Worked out once for each state of the book: with interest that goes day by day.
  static final _running = Expando<Map<String, int>>();
  static final _course = Expando<(List<BalanceStep>, BalanceStep)>();

  /// The same as steps of a line, oldest first, one for each day, and where it is today.
  static (List<BalanceStep>, BalanceStep) _steps(PrivateBook b, String currency) {
    final events = [
      for (final l in b.loans)
        if (l.currency == currency) l.event,
    ];
    int sum(bool Function(LoanEvent) which, DateTime on) =>
        summariseLoans(events.where(which), currency, asOf: on).balance;
    int at(DateTime day) => sum((e) => !e.date.isAfter(day), day);

    /// What interest did between two days, in a few places.
    List<int> way(DateTime from, DateTime to) {
      final days = daysBetween(from, to);
      return days < 2 ? const [] : [for (var i = 1; i < 8; i++) at(addDays(from, days * i ~/ 8))];
    }

    final out = <BalanceStep>[];
    final days = {for (final e in events) dayKey(e.date): e.date}.values.sortedBy((d) => d);
    final grows = events.any((e) => e.terms != null);
    for (final (i, day) in days.indexed) {
      final before = sum((e) => e.date.isBefore(day), day), after = at(day);
      if (before == after) continue;
      // Only the last ones are drawn, see BalanceLine.
      final bent = grows && out.isNotEmpty && i >= days.length - BalanceLine.most;
      out.add(BalanceStep(day, before, after, way: bent ? way(out.last.date, day) : const []));
    }
    final now = b.byCurrency[currency]!.balance;
    return (out, BalanceStep(today(), now, now, way: grows && out.isNotEmpty ? way(out.last.date, today()) : const []));
  }

  /// The balance as it stood after each event.
  static Map<String, int> _runningBalances(PrivateBook b) {
    final out = <String, int>{};
    for (final cur in b.byCurrency.keys) {
      final events = b.loans.where((l) => l.currency == cur).toList().reversed.map((l) => l.event).toList();
      for (var i = 0; i < events.length; i++) {
        out[events[i].id] = summariseLoans(events.take(i + 1), cur, asOf: events[i].date).balance;
      }
    }
    return out;
  }
}

class _OpenRow extends StatelessWidget {
  const _OpenRow(this.open, this.loan, this.currency);
  final OpenLoan open;
  final Loan? loan;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final e = open.event;
    final words = loan?.note?.trim().split('\n').first ?? '';
    final left = formatMoney(open.left, currency), whole = formatMoney(e.amount, currency);
    return RowTile(
      leading: SizedBox(
        width: 44,
        child: Center(child: BillPic.loan(words, seed: e.id)),
      ),
      title: words.isEmpty ? e.kind.word : words,
      subtitle: [
        if (e.due != null) dueText(e.due!) else friendlyDay(e.date),
        if (e.terms case final t?) t.overOn(today()) ? t.rateText : 'free until ${shortDay(t.freeUntil)}',
      ].join(', '),
      subtitleColor: open.isOverdue(today()) ? c.orange : null,
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: largeText(context) ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Text(
            left,
            semanticsLabel: '$left left',
            style: Type.amount.copyWith(color: e.kind == LoanKind.lent ? c.jade : c.orange),
          ),
          if (open.left < e.amount) Text('of $whole', style: Type.small.copyWith(color: c.muted)),
        ],
      ),
      onTap: loan == null ? null : () => context.push('/private/loan/${loan!.id}'),
    );
  }
}

/// What happened, where a note doesn't say what it was about. The arrow next to it
/// shows which way the money went.

/// One line of the private history.
class LoanRow extends StatelessWidget {
  const LoanRow(this.loan, {super.key, this.after, this.name});
  final Loan loan;

  /// Balance once this happened. Small under the amount, like in a bank book.
  final int? after;

  /// Shown when the list isn't about one person.
  final String? name;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = loan;
    final money = formatMoney(l.amount, l.currency);
    final words = l.note?.trim().split('\n').first ?? '';
    final what = words.isEmpty ? l.kind.word : words;
    // The first one leaves exactly its own amount.
    final after = this.after?.abs() == l.amount ? null : this.after;
    final then = after == null ? null : formatMoney(after.abs(), l.currency);
    final inwards = l.kind == LoanKind.gotBack || l.kind == LoanKind.borrowed;
    void open() => context.push('/private/loan/${l.id}');
    return Said(
      label: [
        '${l.date.day} ${monthNames[l.date.month - 1]}',
        ?name,
        '${l.kind.label} $money',
        ?l.note,
        if (l.photoId != null) 'has a photo',
        if (after case final v?)
          v == 0
              ? 'then settled'
              : v > 0
              ? 'then owed you $then'
              : 'then you owed $then',
      ].join(', '),
      onTap: open,
      child: RowTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DayMark(l.date, month: true),
            const SizedBox(width: 10),
            IconBadge(switch (l.kind) {
              LoanKind.forgiven => LucideIcons.eraser,
              LoanKind.moved => LucideIcons.usersRound,
              _ => inwards ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
            }, size: 38),
          ],
        ),
        title: name ?? what,
        subtitle: [
          if (name != null) what,
          // Money that came back looks like money that went, so that's said.
          if (words.isNotEmpty && !l.kind.isLoan) l.kind.word,
          if (name != null) 'only you',
        ].join(', '),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (l.photoId != null) ...[Icon(LucideIcons.camera, size: 17, color: c.muted), const SizedBox(width: 8)],
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: largeText(context) ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                Text(money, style: Type.amount),
                if (after case final v?)
                  v == 0
                      ? Icon(LucideIcons.check, size: 18, color: c.faint)
                      : Text(then!, style: Type.small.copyWith(color: c.forAmount(v))),
              ],
            ),
          ],
        ),
        onTap: open,
      ),
    );
  }
}

final _deletedLoansProvider = Provider.family<List<Loan>, String?>(
  (ref, pid) => (ref.watch(allLoansProvider).value ?? const <Loan>[])
      // What was made public is in the shared bills now, not gone.
      .where((l) => l.deleted && l.shownIn == null && (pid == null || l.personId == pid))
      .sortedBy((l) => l.date)
      .reversed
      .toList(),
);

/// The way to what was deleted, only when there is something.
class _Deleted extends ConsumerWidget {
  const _Deleted([this.pid]);
  final String? pid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(_deletedLoansProvider(pid)).length;
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Center(
        child: TextButton(
          style: TextButton.styleFrom(
            foregroundColor: context.c.muted,
            overlayColor: Colors.transparent,
            textStyle: Type.smallStrong,
          ),
          onPressed: () => context.push('/private/deleted${pid == null ? '' : '?who=$pid'}'),
          child: Text('$count deleted'),
        ),
      ),
    );
  }
}

/// Personal entries that were deleted, each with a way back.
class DeletedLoansPage extends ConsumerWidget {
  const DeletedLoansPage(this.pid, {super.key});

  /// Only about one person, or everyone.
  final String? pid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gone = ref.watch(_deletedLoansProvider(pid));
    final people = {for (final p in ref.watch(allPeopleProvider).value ?? const <Person>[]) p.id: p.name};
    return AppPage(
      title: 'Deleted',
      fallback: pid == null ? '/private' : '/private/$pid',
      actions: const [OnlyYou(), SizedBox(width: 8)],
      children: [
        if (gone.isEmpty)
          const EmptyNote(pictures: ['bin'], title: 'Nothing deleted')
        else
          Panel.rows([
            for (final l in gone)
              RowTile(
                leading: DayMark(l.date, month: true),
                title: (l.note?.trim() ?? '').isEmpty ? l.kind.word : l.note!.trim().split('\n').first,
                subtitle: [
                  if (pid == null) ?people[l.personId],
                  '${l.kind.word} ${formatMoney(l.amount, l.currency)}',
                ].join(', '),
                trailing: TextButton(
                  onPressed: () {
                    attempt(() => ref.read(ledgerProvider).setLoanDeleted(l, false));
                    toast('Restored');
                  },
                  child: const Text('Restore'),
                ),
              ),
          ]),
      ],
    );
  }
}
