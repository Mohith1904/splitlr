import 'dates.dart';
import 'interest.dart';

/// What happened between you and one person in your private record.
enum LoanKind {
  lent('You lent'),
  borrowed('You borrowed'),
  gotBack('They paid back'),
  paidBack('You paid back'),
  forgiven('Written off'),
  moved('Moved to shared');

  const LoanKind(this.label);
  final String label;

  static LoanKind parse(Object? v) => values.firstWhere((k) => k.name == v, orElse: () => LoanKind.lent);

  bool get isLoan => this == lent || this == borrowed;

  /// The same in a word or two, where it's clear who is meant.
  String get word => switch (this) {
    lent => 'Lent',
    borrowed => 'Borrowed',
    gotBack => 'Got back',
    paidBack => 'Paid back',
    forgiven || moved => label,
  };
}

class LoanEvent {
  const LoanEvent({
    required this.id,
    required this.kind,
    required this.amount,
    required this.date,
    this.due,
    this.terms,
    this.side,
    this.order = 0,
  });

  final String id;
  final LoanKind kind;
  final int amount;
  final DateTime date;
  final DateTime? due;

  /// Interest, and from when. Ordinary loans to friends have none.
  final Terms? terms;

  /// What a write-off was taken off: above zero what they owed you, below zero what you
  /// owed them. It stays that way when something older is added later. Null for ones from
  /// before this was kept, which go by the balance on their day.
  final int? side;

  /// Tie-breaker for events on the same day.
  final int order;
}

class OpenLoan {
  const OpenLoan(this.event, this.principal, this.interest);

  final LoanEvent event;
  final int principal;

  /// Not paid yet. Part of [left].
  final int interest;

  int get left => principal + interest;

  bool isOverdue(DateTime on) => event.due != null && event.due!.isBefore(on);
}

class LoanSummary {
  const LoanSummary({required this.balance, required this.interest, required this.open, required this.paybackDays});

  /// Positive when they owe you, negative when you owe them. Includes interest.
  final int balance;

  /// The part of [balance] that is interest.
  final int interest;

  /// Loans not fully repaid yet, oldest first.
  final List<OpenLoan> open;

  /// How long each finished loan took to come back, in days.
  final List<int> paybackDays;

  /// Average, once there are enough finished loans to mean anything.
  int? get usualPayback =>
      paybackDays.length < 2 ? null : (paybackDays.reduce((a, b) => a + b) / paybackDays.length).round();
}

/// Replays everything between you and one person, in one currency.
///
/// Repayments clear whatever costs interest first, then the oldest loan, and for
/// each its interest before the loan itself. Paying back too much is kept as
/// credit against the next loan. Once the two of you are even, everything before that is
/// done with, on both sides.
LoanSummary summariseLoans(Iterable<LoanEvent> events, String currency, {DateTime? asOf}) {
  final until = asOf ?? today();
  final sorted = events.toList()
    ..sort((a, b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : a.order.compareTo(b.order);
    });

  final step = interestStep(currency);
  final mine = Owing(step), theirs = Owing(step); // money I gave, money I took
  final byId = {for (final e in sorted) e.id: e};
  final payback = <int>[];
  int balance() => mine.total - mine.ahead - theirs.total + theirs.ahead;

  for (final (i, e) in sorted.indexed) {
    final part = OpenPart(e.id, e.amount, e.date, e.terms);
    switch (e.kind) {
      case LoanKind.lent:
        mine
          ..open(part)
          ..pay(0);
      case LoanKind.borrowed:
        theirs
          ..open(part)
          ..pay(0);
      case LoanKind.gotBack:
        payback.addAll([for (final p in mine.pay(e.amount)) daysBetween(p.date, e.date)]);
      case LoanKind.paidBack:
        theirs.pay(e.amount);
      case LoanKind.forgiven || LoanKind.moved:
        // Not counted as being paid back.
        ((e.side ?? balance()) < 0 ? theirs : mine).pay(e.amount);
    }
    if (balance() == 0) {
      final done = mine.close();
      theirs.close();
      if (e.kind != LoanKind.forgiven && e.kind != LoanKind.moved) {
        payback.addAll([for (final p in done) daysBetween(p.date, e.date)]);
      }
    }
    final next = i + 1 < sorted.length && sorted[i + 1].date.isBefore(until) ? sorted[i + 1].date : until;
    for (final side in [mine, theirs]) {
      side.growBetween(e.date, next);
    }
  }

  List<OpenLoan> open(Owing side) => [for (final p in side.parts) OpenLoan(byId[p.id]!, p.left, p.interest)];
  return LoanSummary(
    balance: balance(),
    interest: mine.interest - theirs.interest,
    open: [...open(mine), ...open(theirs)]..sort((a, b) => a.event.date.compareTo(b.event.date)),
    paybackDays: payback,
  );
}

/// All of it on [day], above zero when they pay: what was open between the two of you by
/// then. Interest stops with the money, so that is less than today. If more was paid back
/// since than was lent since, it's that much less.
int openOn(List<LoanEvent> events, String currency, DateTime day, {DateTime? asOf}) {
  if (!day.isBefore(asOf ?? today())) return summariseLoans(events, currency, asOf: asOf).balance;
  final by = events.where((e) => !e.date.isAfter(day));
  final then = summariseLoans(by, currency, asOf: day).balance, side = then.sign;
  final paid = [
    for (final e in events)
      if (e.date.isAfter(day) && !e.kind.isLoan) e.date,
  ]..sort();
  if (side == 0 || paid.isEmpty) return then;

  // Up to the last time money came back. What was lent after that has nothing to do with it.
  final last = paid.last, upTo = events.where((e) => !e.date.isAfter(last));
  int left(int paid) {
    final payment = LoanEvent(
      id: '',
      kind: side > 0 ? LoanKind.gotBack : LoanKind.paidBack,
      amount: paid,
      date: day,
      order: 9000000000000000,
    );
    return summariseLoans([...upTo, payment], currency, asOf: last).balance * side;
  }

  if (left(then.abs()) >= 0) return then;
  var low = 0, high = then.abs();
  while (low < high) {
    final middle = (low + high) ~/ 2;
    left(middle) <= 0 ? high = middle : low = middle + 1;
  }
  return side * low;
}

/// Days on which to remind the lender about a loan: the day before it is due,
/// the day itself, then 3 and 7 days late, then weekly.
List<DateTime> reminderDays(DateTime due, {required DateTime from, int max = 8}) {
  final out = <DateTime>[];
  for (final offset in [-1, 0, 3, 7, 14, 21, 28, 35, 42, 49, 56]) {
    final d = addDays(due, offset);
    if (!d.isBefore(from)) out.add(d);
    if (out.length == max) break;
  }
  return out;
}
