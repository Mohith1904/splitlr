import 'package:collection/collection.dart';

import '../app/state.dart';
import '../core/dates.dart';
import '../core/loans.dart';
import '../data/books.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import 'group_bits.dart';
import 'kit.dart';
import 'wall_hero.dart' show PassWall;

/// What payments bring to an end, in words, or null for most of them.
///
/// Only two things count: nobody in a whole group owes anybody any more, or
/// there is nothing left between you and anyone. This is the only thing in the
/// app that is celebrated, so it stays worth something.
String? whatSettles(ProviderContainer app, List<(GroupBook, Entry)> payments, {List<Loan> notes = const []}) {
  if (!_even(app) && _even(app, payments, notes)) return "You're settled with everyone";
  final groups = [
    for (final book in {for (final (book, _) in payments) book.group.id: book}.values)
      if (!book.group.isDirect && !_done(book) && _done(_after(book, payments))) book.group.name,
  ];
  return switch (groups) {
    [] => null,
    [final one] => '$one is all settled',
    _ => '${nameList(groups)} are all settled',
  };
}

/// Nobody owes anybody a bill, nor you or anyone interest that is yours to know of.
bool _done(GroupBook b) => b.isSettled && b.myInterest.isEmpty;

/// Whether nothing is left between you and anyone, with [payments] and [notes]
/// counted in. Personal debts count as well, even while they are hidden.
bool _even(ProviderContainer app, [List<(GroupBook, Entry)> payments = const [], List<Loan> notes = const []]) {
  final books = app.read(booksProvider);
  final people = app.read(allPeopleProvider).value;
  // While something is still loading, nobody can say.
  if (books.length < app.read(groupsProvider).length || people == null || !app.read(allLoansProvider).hasValue) {
    return false;
  }
  // Paying back someone new only opens something with them.
  if (notes.any((n) => people.every((p) => p.id != n.personId))) return false;
  return books.map((b) => _after(b, payments)).every((b) => b.myDebts.isEmpty && b.myInterest.isEmpty) &&
      buildPrivateBooks([...notes, ...app.read(loansProvider)], people).every((b) => b.settled);
}

/// [book] once [payments] are in it, leaving out those in other groups.
GroupBook _after(GroupBook book, List<(GroupBook, Entry)> payments) =>
    payments.where((p) => p.$1.group.id == book.group.id).fold(book, (b, p) => b.plus(p.$2));

/// Records that everything in [s] has been paid back, group by group, and
/// offers to undo it. [money] is the amount in words, for the message. With [all] it's known
/// that the interest was in it, so nobody is asked.
Future<void> markPaid(BuildContext context, Standing s, String money, {bool all = false}) async {
  // Friends often settle for what the bills came to, so with interest this asks.
  // Unless it's more than the rest and turns that around: then all of it just stays open.
  final sums = s.sums, wholes = s.wholes, wall = PassWall.of(wholes);
  final turns = wall.length != 1 || sums.keys.any((c) => (wholes[c] ?? 0).sign != sums[c]!.sign);
  var bare = turns, letGo = false;
  if (!turns && !all && s.parts.any((p) => p.interest > 0)) {
    final first = s.name.split(' ').first, whole = wall.single.$1;
    // Only what somebody owes you can be waived.
    final yours = s.parts.any((p) => p.amount < 0 && p.interest > 0);
    final picked = await pickOne<bool>(
      context,
      title: s.side < 0 ? 'How much did you pay?' : 'How much did $first pay?',
      options: [(false, whole), (true, money)],
      subtitle: (b) => !b
          ? 'With interest'
          : yours
          ? 'Without interest'
          : 'Interest waived',
    );
    if (picked == null || !context.mounted) return;
    bare = letGo = picked;
    if (!bare) money = whole;
  }
  // Whoever this was pressed for may be off the page before it's all saved.
  final page = Overlay.of(context, rootOverlay: true);
  // Undo still has to work after leaving the page this was started from.
  final app = ProviderScope.containerOf(context, listen: false);
  final ledger = app.read(ledgerProvider);
  final loans = [
    for (final p in s.parts)
      if (p.private case final b?)
        Loan(
          id: '',
          personId: b.person.id,
          kind: p.amount > 0 ? LoanKind.gotBack : LoanKind.paidBack,
          amount: p.amount.abs(),
          currency: p.currency,
          date: today(),
        ),
  ];
  final payments = [
    for (final p in s.parts)
      if (p.book case final book?)
        (
          book,
          paymentEntry(
            book.group,
            from: p.amount > 0 ? p.memberId! : book.meId!,
            to: p.amount > 0 ? book.meId! : p.memberId!,
            amount: p.amount.abs(),
            date: today(),
            // They must not wonder what else there was, when that is only yours.
            note: s.parts.where((p) => p.book != null).length > 1 ? 'Settled together' : null,
            interest: bare ? 0 : p.interest,
            letGo: letGo && p.amount > 0 ? p.interest : 0,
          ),
        ),
  ];
  final settles = whatSettles(app, payments, notes: loans);

  final notes = [for (final l in loans) await ledger.saveLoan(l)];
  final entries = [for (final (book, e) in payments) (book.group.id, await ledger.saveEntry(book.group, e))];

  Future<void> undo() async {
    for (final (gid, id) in entries) {
      final group = app.read(groupProvider(gid));
      final entry = app.read(entriesProvider(gid)).value?.firstWhereOrNull((e) => e.id == id);
      if (group != null && entry != null) await ledger.setEntryDeleted(group, entry, true);
    }
    for (final id in notes) {
      final loan = app.read(allLoansProvider).value?.firstWhereOrNull((l) => l.id == id);
      if (loan != null) await ledger.setLoanDeleted(loan, true);
    }
  }

  final first = s.name.split(' ').first;
  final said = s.side < 0 ? 'Paid $first $money' : '$first paid you $money';
  toast(settles == null ? said : '$said. $settles', action: 'Undo', onAction: () => attempt(undo), done: true);
  if (settles != null) celebrate(page, landing: toastRect);
}
