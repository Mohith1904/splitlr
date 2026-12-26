/// Turns raw records into the totals and lists the screens show.
library;

import 'dart:math' as math;

import 'package:collection/collection.dart';

import '../core/balances.dart';
import '../core/dates.dart';
import '../core/interest.dart';
import '../core/loans.dart';
import '../core/money.dart';
import '../core/remind.dart';
import 'models.dart';

int _newestFirst(Entry a, Entry b) {
  final d = b.date.compareTo(a.date);
  if (d != 0) return d;
  final far = DateTime(2100);
  return (b.createdAt ?? far).compareTo(a.createdAt ?? far);
}

class GroupBook {
  GroupBook(this.group, List<Entry> all, this.uid)
    : meId = group.memberOf(uid)?.id,
      entries = all.where((e) => !e.deleted).sorted(_newestFirst),
      deleted = all
          .where((e) => e.deleted)
          .sorted((a, b) => (b.updatedAt ?? DateTime(2100)).compareTo(a.updatedAt ?? DateTime(2100)));

  final Group group;
  final String uid;
  final String? meId;
  final List<Entry> entries;
  final List<Entry> deleted;

  /// What has built up on bills that weren't paid back in time. It stands next to
  /// the balances and is no part of them.
  late final GroupInterest interest = interestOn(_now);

  /// The same as it was at the end of [day].
  GroupInterest interestOn(DateTime day, {DateTime? keep}) =>
      groupInterest(entries.map((e) => e.dated()), group.currency, asOf: day, poolHolder: group.poolHolder, keep: keep);

  /// Today, or tomorrow when someone further east has paid on that day already.
  late final DateTime _now = () {
    final now = today(), next = addDays(now, 1);
    return entries.any((e) => !e.isExpense && dayKey(e.date) == dayKey(next)) ? next : now;
  }();

  /// Per member, in the group's currency. Positive means they should get money
  /// back. The trip pool shows up as its own member.
  late final Map<String, int> net = netBalances(entries.map((e) => e.line), group.currency);

  /// The same, with whatever is left in the pool put on whoever holds it.
  late final Map<String, int> settledNet = foldPool(net, group.poolHolder);

  late final List<Debt> debts = group.simplify
      ? simplifyDebts(settledNet)
      : pairwiseDebts(entries.map((e) => e.line), group.currency, poolHolder: group.poolHolder);

  int get mine => settledNet[meId] ?? 0;

  /// Bills someone still has to pay for, whether or not they have interest.
  List<Entry> get unpaid {
    final any = Terms(freeUntil: DateTime(2100), rate: 1);
    final open = groupInterest(
      [
        for (final e in entries)
          DatedLine(id: e.id, date: e.date, line: e.line, terms: e.isExpense ? e.terms ?? any : null),
      ],
      group.currency,
      asOf: today(),
      poolHolder: group.poolHolder,
    ).open;
    final ids = {
      for (final parts in open.values)
        for (final p in parts) p.id,
    };
    return entries.where((e) => e.isExpense && ids.contains(e.id)).toList();
  }

  /// What is still open of one bill, with who has to pay it.
  List<(String, OpenPart)> openOf(String bill) => _openByBill[bill] ?? const [];

  late final Map<String, List<(String, OpenPart)>> _openByBill = () {
    final out = <String, List<(String, OpenPart)>>{};
    interest.open.forEach((who, parts) {
      for (final p in parts) {
        // A rest below a rupee is never asked for.
        if (p.left > 0 || _whole(p.interest) > 0) (out[p.id] ??= []).add((who, p));
      }
    });
    return out;
  }();

  /// Interest is asked for in whole rupees.
  int _whole(int interest) => interest ~/ interestStep(group.currency) * interestStep(group.currency);

  /// The interest that goes with [d], on top of it. Someone who has to pay
  /// several people owes each of them their part.
  ///
  /// [paidOn] is for a payment that is written down later than it was made. What a later
  /// payment has covered since isn't asked for again.
  int extraOn(Debt d, {DateTime? paidOn}) {
    if (paidOn == null || !paidOn.isBefore(_now)) return _shareOf(interest, d);
    final then = _shareOf(interestOn(paidOn), d);
    return then == 0 ? 0 : math.min(then, _uncovered(d.from, d.amount, paidOn));
  }

  int _shareOf(GroupInterest now, Debt d) {
    final all = now.unpaid(d.from), step = interestStep(group.currency);
    if (all == 0) return 0;
    final to = {for (final x in debts.where((x) => x.from == d.from)) x.to: x.amount};
    return to.isEmpty ? _byCreditor(now, d.from)[d.to] ?? 0 : (allocate(all ~/ step, to)[d.to] ?? 0) * step;
  }

  /// The interest of [from] nobody has paid until now, if [bills] had been paid on [day].
  int _uncovered(String from, int bills, DateTime day) {
    final paid = Entry(
      id: '',
      groupId: group.id,
      kind: EntryKind.payment,
      title: '',
      amount: bills,
      currency: group.currency,
      date: day,
      paid: {from: bills},
      owed: {'': bills},
    );
    return _whole((bills == 0 ? this : plus(paid)).interestOn(_now, keep: day).unpaid(from));
  }

  /// What [from] has to pay [to]: the bills between them, and the interest that comes on top
  /// by the day it's paid.
  (int owed, int extra) between(String from, String to, {DateTime? paidOn}) {
    final d = debts.where((d) => d.from == from && d.to == to).firstOrNull ?? Debt(from, to, 0);
    return (d.amount, extraOn(d, paidOn: paidOn));
  }

  /// How much of [amount] is interest, when [from] paid it to [to]. Bills come first. Beyond
  /// what is between the two it pays off the rest of theirs: it doesn't matter whom somebody
  /// paid, and the fewest payments may name somebody else by now.
  int interestIn(int amount, String from, String to, {DateTime? paidOn}) {
    final (owed, extra) = between(from, to, paidOn: paidOn);
    if (amount <= owed + extra) return (amount - owed).clamp(0, extra);
    final bills = debts.where((d) => d.from == from).fold(0, (a, d) => a + d.amount);
    final all = paidOn == null || !paidOn.isBefore(_now)
        ? _whole(interest.unpaid(from))
        : math.min(_whole(interestOn(paidOn).unpaid(from)), _uncovered(from, bills, paidOn));
    return extra + (amount - bills - extra).clamp(0, math.max(0, all - extra));
  }

  /// Interest that is left although the bills themselves are paid. It belongs to
  /// whoever paid for those.
  late final List<Debt> justInterest = [
    for (final from in interest.open.keys)
      if (!debts.any((d) => d.from == from))
        for (final MapEntry(key: to, :value) in _byCreditor(interest, from).entries)
          if (value > 0) Debt(from, to, value),
  ];

  Map<String, int> _byCreditor(GroupInterest now, String from) {
    final to = <String, int>{}, step = interestStep(group.currency);
    for (final p in now.open[from] ?? const <OpenPart>[]) {
      final net = entries.firstWhere((e) => e.id == p.id).line.net;
      final got = {
        for (final x in net.entries)
          if (x.value > 0 && x.key != from) x.key: x.value,
      };
      allocate(p.interest ~/ step, got).forEach((id, n) => to[id] = (to[id] ?? 0) + n * step);
    }
    return to;
  }

  /// The part of that you are in.
  late final List<Debt> myInterest = justInterest.where((d) => d.from == meId || d.to == meId).toList();

  /// What interest means for what [member] owes: what comes on top so far, or
  /// until when it is free. Null when there's nothing to say.
  String? interestNote(String? member, {int? extra}) {
    final now = today(), step = interestStep(group.currency);
    // Less than a rupee of it is never asked for.
    final more = (extra ?? interest.unpaid(member)) ~/ step * step;
    if (more > 0) return '+ ${formatMoney(more, group.currency)} interest';
    final parts = (interest.open[member] ?? const <OpenPart>[]).where((p) => p.terms != null && p.left > 0).toList();
    if (parts.isEmpty) return null;
    final first = parts.first.terms!, day = shortDay(first.freeUntil);
    if (first.overOn(now)) return 'Was free until $day';
    final free = parts.where((p) => p.terms!.freeUntil == first.freeUntil).fold(0, (a, p) => a + p.left);
    return free >= -(settledNet[member] ?? 0)
        ? 'Free until $day'
        : '${formatMoney(free, group.currency)} is free until $day';
  }

  /// Nobody owes anybody anything any more. Money in the trip pool counts as
  /// owed by whoever holds it.
  bool get isSettled => debts.isEmpty;

  /// The book as it would be if [e] had never been written down.
  GroupBook without(Entry e) => GroupBook(group, entries.where((x) => x.id != e.id).toList(), uid);

  /// The book as it will be with [e] in it too.
  GroupBook plus(Entry e) => GroupBook(group, [...entries, e], uid);

  /// Money still in the trip pool.
  int get poolLeft => -(net[poolId] ?? 0);

  int get poolIn => _pool((l) => l.owed[poolId] ?? 0);

  int get poolSpent => _pool((l) => l.paid[poolId] ?? 0);

  int _pool(int Function(LedgerLine) f) => entries.fold<int>(0, (a, e) => a + f(e.line.inCurrency(group.currency)));

  /// What the whole group has spent, leaving out payments between people.
  late final int spent = entries
      .where((e) => e.isExpense)
      .fold<int>(0, (a, e) => a + e.line.inCurrency(group.currency).amount);

  /// Your own share of that.
  late final int myShare = entries
      .where((e) => e.isExpense)
      .fold<int>(0, (a, e) => a + (e.line.inCurrency(group.currency).owed[meId] ?? 0));

  List<Debt> get myDebts => debts.where((d) => d.from == meId || d.to == meId).toList();

  /// The other person in a one-to-one space.
  Member? get other => group.members.values.where((m) => m.id != meId).firstOrNull;

  /// Group name, or the friend's name for a one-to-one space.
  String get title => group.isDirect ? other?.name ?? 'Friend' : group.name;

  DateTime get lastUsed => entries
      .map((e) => e.updatedAt ?? DateTime(2100))
      .fold(group.updatedAt ?? DateTime(2100), (a, b) => b.isAfter(a) ? b : a);
}

/// When a group was made or last had something added or changed in it. Repeating
/// bills that added themselves don't count, or the rent would push your trip
/// aside every month. Nor do changes to the group itself: saving your UPI ID
/// touches every group you're in.
DateTime lastUse(Group g, List<Entry> entries) {
  // No time yet means it's still on its way to the server, so it's from just now.
  final now = DateTime(2100);
  var last = g.createdAt ?? now;
  for (final e in entries) {
    if (e.recurringId != null && e.id.startsWith('${e.recurringId}_')) continue;
    final at = e.updatedAt ?? now;
    if (at.isAfter(last)) last = at;
  }
  return last;
}

/// Someone you split with, added up over every group you share.
class Friend {
  Friend({required this.key, required this.name, this.person, this.uid, this.photoUrl, this.upiId});

  /// `p-<personId>`, `u-<uid>`, or `m-<group>-<member>` for a name someone
  /// else added.
  final String key;
  final String name;
  final Person? person;
  final String? uid;
  final String? photoUrl;
  final String? upiId;

  /// Per group: positive when they owe you.
  final byGroup = <(GroupBook, String memberId, int amount)>[];

  /// Every group you share, whether or not anything is owed.
  final books = <(GroupBook, String memberId)>[];

  Map<String, int> get byCurrency {
    final out = <String, int>{};
    for (final (book, _, amount) in byGroup) {
      out[book.group.currency] = (out[book.group.currency] ?? 0) + amount;
    }
    return out..removeWhere((_, v) => v == 0);
  }

  bool get settled => byCurrency.isEmpty;
}

/// Your own contact for someone in a group, if you have one.
Person? contactOf(Member m, List<Person> people, String uid) {
  final id = m.contactFor(uid);
  return people.where((p) => p.id == id || (m.uid != null && p.uid == m.uid)).firstOrNull;
}

List<Friend> buildFriends(List<GroupBook> books, List<Person> people, String uid) {
  final byId = {for (final p in people) p.id: p};
  final byUid = {for (final p in people) ?p.uid: p};
  final out = <String, Friend>{};

  for (final book in books) {
    for (final m in book.group.members.values) {
      if (m.id == book.meId) continue;
      final person = byId[m.contactFor(uid)] ?? (m.uid == null ? null : byUid[m.uid]);
      final key = person != null
          ? 'p-${person.id}'
          : m.uid != null
          ? 'u-${m.uid}'
          : 'm-${book.group.id}-${m.id}';
      final f = out.putIfAbsent(
        key,
        () => Friend(
          key: key,
          name: person?.name ?? m.name,
          person: person,
          uid: m.uid ?? person?.uid,
          photoUrl: m.photoUrl,
          upiId: m.upiId ?? person?.upiId,
        ),
      );
      f.books.add((book, m.id));
      var amount = 0;
      for (final d in book.debts) {
        if (d.from == m.id && d.to == book.meId) amount += d.amount;
        if (d.to == m.id && d.from == book.meId) amount -= d.amount;
      }
      if (amount != 0) f.byGroup.add((book, m.id, amount));
    }
  }
  return out.values.sortedBy((f) => f.name.toLowerCase());
}

/// Your private record with one person.
class PrivateBook {
  PrivateBook(this.person, this.loans)
    : byCurrency = {
        for (final cur in {for (final l in loans) l.currency})
          cur: summariseLoans(loans.where((l) => l.currency == cur).map((l) => l.event), cur),
      };

  final Person person;

  /// Newest first.
  final List<Loan> loans;
  final Map<String, LoanSummary> byCurrency;

  Map<String, int> get balances => {
    for (final e in byCurrency.entries)
      if (e.value.balance != 0) e.key: e.value.balance,
  };

  bool get settled => balances.isEmpty;

  /// All of it by [day], see [openOn].
  Map<String, int> openOnDay(DateTime day) => !day.isBefore(today())
      ? balances
      : _openOn[dayKey(day)] ??= {
          for (final cur in byCurrency.keys)
            cur: openOn(
              [
                for (final l in loans)
                  if (l.currency == cur) l.event,
              ],
              cur,
              day,
            ),
        };

  final _openOn = <String, Map<String, int>>{};

  /// Earliest date anything still open is due, in either direction.
  (OpenLoan, String currency)? get nextDue {
    (OpenLoan, String)? best;
    byCurrency.forEach((cur, s) {
      for (final o in s.open) {
        if (o.event.due != null && (best == null || o.event.due!.isBefore(best!.$1.event.due!))) best = (o, cur);
      }
    });
    return best;
  }

  bool get overdue => nextDue?.$1.isOverdue(today()) ?? false;

  /// Average days they take to pay you back, once there's enough history.
  int? get usualPayback {
    final days = [for (final s in byCurrency.values) ...s.paybackDays];
    return days.length < 2 ? null : (days.sum / days.length).round();
  }

  DateTime get lastUsed => loans.first.date;
}

List<PrivateBook> buildPrivateBooks(List<Loan> loans, List<Person> people) {
  final byId = {for (final p in people) p.id: p};
  final groups = groupBy(loans, (l) => l.personId);
  return [
    for (final e in groups.entries)
      if (byId[e.key] case final person?)
        PrivateBook(
          person,
          e.value.sorted((a, b) {
            final d = b.date.compareTo(a.date);
            return d != 0 ? d : b.event.order.compareTo(a.event.order);
          }),
        ),
  ].sorted((a, b) {
    if (a.settled != b.settled) return a.settled ? 1 : -1;
    // Whatever is due soonest comes first, then the most recent.
    final x = a.nextDue?.$1.event.due, y = b.nextDue?.$1.event.due;
    if (x != null && y != null) return x.compareTo(y);
    if (x != null || y != null) return x != null ? -1 : 1;
    return b.lastUsed.compareTo(a.lastUsed);
  });
}

/// The entries with someone that could still be shown to them.
class Showable {
  const Showable(this.open, this.settled, this._offTheirs);

  /// Since the two of you were last even. Newest first, like the history.
  final List<Loan> open;

  /// From before that, already squared up. Newest first.
  final List<Loan> settled;

  /// Amounts you let them off, as opposed to ones they let you off.
  final Set<String> _offTheirs;

  bool get isEmpty => open.isEmpty && settled.isEmpty;

  /// What they would see if only [picked] were shown, for each currency. Above
  /// zero when they owe you. Without interest: they start with none.
  Map<String, int> sums(Iterable<Loan> picked) {
    final out = <String, int>{};
    for (final l in picked) {
      out[l.currency] = (out[l.currency] ?? 0) + (givenByMe(l) ? l.amount : -l.amount);
    }
    return out;
  }

  /// What interest has added to [picked] so far, paid or not.
  Map<String, int> interestOn(Iterable<Loan> picked) {
    final plain = sums(picked);
    return {
      for (final MapEntry(key: cur, value: list) in groupBy(picked, (l) => l.currency).entries)
        if (summariseLoans(list.map((l) => l.event), cur).balance - plain[cur]! case final i when i != 0) cur: i,
    };
  }

  /// Whether an entry moves the balance your way.
  bool givenByMe(Loan l) => switch (l.kind) {
    LoanKind.lent || LoanKind.paidBack => true,
    LoanKind.borrowed || LoanKind.gotBack => false,
    LoanKind.forgiven || LoanKind.moved => !_offTheirs.contains(l.id),
  };
}

Showable showable(PrivateBook book) {
  final open = <Loan>[], settled = <Loan>[];
  final offTheirs = <String>{};
  for (final cur in book.byCurrency.keys) {
    final all = book.loans.where((l) => l.currency == cur).toList().reversed.toList();
    // Whatever was moved as one sum is in the shared bills already. That is all there was
    // at the time, whichever days it was for.
    // What was written down at the same moment goes by the day. Offline that is all of it.
    var at = -1;
    for (final (i, l) in all.indexed) {
      if (l.kind == LoanKind.moved && (at < 0 || l.event.order >= all[at].event.order)) at = i;
    }
    final list = [
      for (final (i, l) in all.indexed)
        if (at < 0 || l.event.order > all[at].event.order || l.event.order == all[at].event.order && i > at) l,
    ];
    var before = 0, even = 0;
    for (final (i, l) in list.indexed) {
      if (l.kind == LoanKind.forgiven && (l.side ?? before) >= 0) offTheirs.add(l.id);
      before = summariseLoans(list.take(i + 1).map((l) => l.event), cur, asOf: l.date).balance;
      if (before == 0) even = i + 1;
    }
    settled.addAll(list.take(even));
    open.addAll(list.skip(even));
  }
  int newest(Loan a, Loan b) {
    final d = b.date.compareTo(a.date);
    return d != 0 ? d : b.event.order.compareTo(a.event.order);
  }

  return Showable(open..sort(newest), settled..sort(newest), offTheirs);
}

class Reminder {
  const Reminder(this.at, this.title, this.body, this.path);
  final DateTime at;
  final String title;
  final String body;

  /// The page it opens.
  final String path;
}

/// What to remind you about and when, soonest first: private debts that are due,
/// and whatever is about to cost interest. With [hideDetails] it doesn't say who
/// or how much, for people who lock the app.
List<Reminder> planReminders(
  List<PrivateBook> books, {
  List<GroupBook> shared = const [],
  required DateTime now,
  bool hideDetails = false,
  int hour = 10,
  int max = 60,
}) {
  final out = <Reminder>[];
  void add(DateTime day, String title, String body, String path, {required String secret}) {
    final at = DateTime(day.year, day.month, day.day, hour);
    if (!at.isAfter(now)) return;
    out.add(hideDetails ? Reminder(at, 'Splitlr', secret, path) : Reminder(at, title, body, path));
  }

  /// A few days before free time is over, and on its last day. None after that:
  /// the app doesn't chase anyone.
  void free(DateTime until, String title, String what, String then, String path) {
    final day = shortDay(until, now: now);
    add(
      addDays(until, -3),
      title,
      'Free until $day$what, then $then',
      path,
      secret: 'Interest starts after $day. Open the app.',
    );
    add(until, title, 'Last free day$what, then $then', path, secret: 'Interest starts tomorrow. Open the app.');
  }

  for (final b in books) {
    final first = b.person.name.split(' ').first;
    b.byCurrency.forEach((cur, s) {
      for (final o in s.open) {
        final note = b.loans.firstWhereOrNull((l) => l.id == o.event.id)?.note?.trim() ?? '';
        final why = note.isEmpty ? '' : ', for $note';
        // The path says who it is about, so a locked app only goes to the list.
        final path = hideDetails ? '/private' : '/private/${b.person.id}';
        final title = o.event.kind == LoanKind.lent
            ? '$first owes you ${formatMoney(o.left, cur)}'
            : 'You owe $first ${formatMoney(o.left, cur)}';
        final due = o.event.due;
        if (due == null) {
          if (o.event.terms case final t? when t.freeUntil.isAfter(o.event.date)) {
            free(t.freeUntil, title, why, t.rateText, path);
          }
          continue;
        }
        for (final day in reminderDays(due, from: dayOf(now))) {
          final when = dueText(due, now: day);
          add(
            day,
            title,
            '$when$why',
            path,
            secret: 'A debt is ${when[0].toLowerCase()}${when.substring(1)}. Open the app.',
          );
        }
      }
    });
  }
  for (final b in shared) {
    // Soonest first already. What ends within a week of the first goes with it,
    // or a flat with many bills would hear something every day.
    final cur = b.group.currency;
    var rest = (b.interest.open[b.meId] ?? const <OpenPart>[])
        .where((p) => p.terms != null && p.left > 0 && !p.terms!.overOn(dayOf(now)))
        .toList();
    while (rest.isNotEmpty) {
      final until = rest.first.terms!.freeUntil;
      final near = rest.where((p) => daysBetween(until, p.terms!.freeUntil) < 7).toList();
      rest = rest.sublist(near.length);
      final month = near.fold(0.0, (a, p) => a + p.left * p.terms!.rate / (p.terms!.monthly ? 100 : 1200)).round();
      // Nobody needs to hear about less than one rupee.
      if (month < Currency.of(cur).unit) continue;
      final money = formatMoney(near.fold(0, (a, p) => a + p.left), cur);
      final bill = near.length > 1 ? null : b.entries.firstWhereOrNull((e) => e.id == near.single.id)?.title;
      free(
        until,
        b.group.isDirect ? 'You owe ${b.title.split(' ').first} $money' : 'You owe $money in ${b.title}',
        bill == null ? '' : ', for $bill',
        'about ${formatMoney(month ~/ Currency.of(cur).unit * Currency.of(cur).unit, cur)} more a month',
        '/groups/${b.group.id}',
      );
    }
  }
  return out.sorted((a, b) => a.at.compareTo(b.at)).take(max).toList();
}

/// The kinds of money Home can show, all together or one at a time.
enum Kind {
  all,

  /// Bills in groups.
  groups,

  /// Bills between just you and one friend.
  solo,

  /// Private debts only you can see.
  personal,
}

/// One thing a balance is made of: a group you share, the bills between just the
/// two of you, or a private debt.
class StandingPart {
  const StandingPart({required this.amount, required this.currency, this.book, this.memberId, this.private});

  /// Above zero when they owe you.
  final int amount;
  final String currency;
  final GroupBook? book;

  /// Who they are in that group.
  final String? memberId;
  final PrivateBook? private;

  /// Interest that comes on top of [amount].
  int get interest {
    final b = book;
    if (b == null) return 0;
    final (from, to) = amount > 0 ? (memberId!, b.meId!) : (b.meId!, memberId!);
    return b.extraOn(Debt(from, to, amount.abs()));
  }

  Kind get kind => private != null
      ? Kind.personal
      : book!.group.isDirect
      ? Kind.solo
      : Kind.groups;
}

/// One person, and everything between you two in one [Kind] of money.
class Standing {
  Standing({
    required this.key,
    required this.name,
    required this.parts,
    required this.total,
    this.photoUrl,
    this.friend,
    this.private,
  });

  /// The same as [Friend.key], also for people you only have private debts with.
  final String key;
  final String name;
  final String? photoUrl;

  /// Biggest first.
  final List<StandingPart> parts;

  /// Everything in your main currency, leaving out what has no exchange rate.
  final int total;
  final Friend? friend;
  final PrivateBook? private;

  Person? get person => friend?.person ?? private?.person;
  String? get upiId => friend?.upiId ?? private?.person.upiId;

  /// The one currency all of it is in, if there is only one.
  String? get currency {
    final all = {for (final p in parts) p.currency};
    return all.length == 1 ? all.single : null;
  }

  /// The same to the last unit, for each currency.
  Map<String, int> get sums {
    final out = <String, int>{};
    for (final p in parts) {
      out[p.currency] = (out[p.currency] ?? 0) + p.amount;
    }
    return out..removeWhere((_, v) => v == 0);
  }

  /// The same with the interest on top.
  Map<String, int> get wholes {
    final out = <String, int>{};
    for (final p in parts) {
      out[p.currency] = (out[p.currency] ?? 0) + p.amount + p.interest * p.amount.sign;
    }
    return out..removeWhere((_, v) => v == 0);
  }

  /// The total in [currency]. Only means something when there is one.
  int get exact => parts.fold(0, (a, p) => a + p.amount);

  /// Interest on top of that, below zero for what you have to pay. It can go the other way
  /// than [exact]. Zero unless there is one currency.
  int get interest => interests[currency] ?? 0;

  /// The same for each currency.
  Map<String, int> get interests {
    final out = <String, int>{};
    for (final p in parts) {
      out[p.currency] = (out[p.currency] ?? 0) + p.interest * p.amount.sign;
    }
    return out..removeWhere((_, v) => v == 0);
  }

  /// All of it, with interest.
  int get whole => exact + interest;

  /// Above zero when they owe you overall.
  int get side => total != 0 ? total.sign : (parts.firstOrNull?.amount ?? 0).sign;

  bool get hasPrivate => parts.any((p) => p.private != null);
}

/// Everyone you owe and everyone who owes you, biggest first.
class Standings {
  Standings(Iterable<Standing> all, {this.missing = const {}})
    : owe = all.where((s) => s.side < 0).sorted(_biggest),
      owed = all.where((s) => s.side > 0).sorted(_biggest);

  static int _biggest(Standing a, Standing b) {
    final d = b.total.abs().compareTo(a.total.abs());
    return d != 0 ? d : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  final List<Standing> owe, owed;

  /// Currencies left out of the totals because no exchange rate is known yet.
  final Set<String> missing;

  late final int oweTotal = owe.fold(0, (a, s) => a - s.total);
  late final int owedTotal = owed.fold(0, (a, s) => a + s.total);

  /// Above zero when you're owed more than you owe.
  int get net => owedTotal - oweTotal;
  bool get isEmpty => owe.isEmpty && owed.isEmpty;
}

/// Adds up everything between you and each person. Someone you share bills with
/// and also have a private debt with is one person here, not two.
Standings buildStandings(
  List<Friend> friends,
  List<PrivateBook> private,
  Kind kind,
  String currency,
  double? Function(String from) rate,
) {
  final parts = <String, List<StandingPart>>{};
  final friendOf = {for (final f in friends) f.key: f};
  final privateOf = {for (final b in private) 'p-${b.person.id}': b};
  bool wanted(StandingPart p) => kind == Kind.all || p.kind == kind;

  for (final f in friends) {
    for (final (book, id, amount) in f.byGroup) {
      final p = StandingPart(amount: amount, currency: book.group.currency, book: book, memberId: id);
      if (wanted(p)) (parts[f.key] ??= []).add(p);
    }
  }
  privateOf.forEach((key, b) {
    b.balances.forEach((cur, amount) {
      final p = StandingPart(amount: amount, currency: cur, private: b);
      if (wanted(p)) (parts[key] ??= []).add(p);
    });
  });

  final missing = <String>{};
  int value(StandingPart p) {
    final r = rate(p.currency);
    if (r != null) return convertMinor(p.amount, p.currency, currency, r);
    missing.add(p.currency);
    return 0;
  }

  final all = [
    for (final MapEntry(:key, value: list) in parts.entries)
      Standing(
        key: key,
        name: friendOf[key]?.name ?? privateOf[key]!.person.name,
        photoUrl: friendOf[key]?.photoUrl,
        friend: friendOf[key],
        private: privateOf[key],
        parts: list.sorted((a, b) => value(b).abs().compareTo(value(a).abs())),
        total: list.fold(0, (a, p) => a + value(p)),
      ),
  ];
  // Someone whose debts cancel out exactly is even, unless a rate is missing.
  return Standings(
    all.where((s) => s.total != 0 || s.parts.any((p) => missing.contains(p.currency))),
    missing: missing,
  );
}

/// What you owe and what you're owed, shared and private apart.
class Overview {
  const Overview({
    this.owedShared = 0,
    this.owedPrivate = 0,
    this.oweShared = 0,
    this.owePrivate = 0,
    this.missing = const {},
  });

  final int owedShared, owedPrivate, oweShared, owePrivate;

  /// Currencies left out because no exchange rate is known yet.
  final Set<String> missing;

  int get owed => owedShared + owedPrivate;
  int get owe => oweShared + owePrivate;
  int get net => owed - owe;

  static Overview of(
    List<Friend> friends,
    List<PrivateBook> private,
    String currency,
    double? Function(String from) rate,
  ) {
    var a = 0, b = 0, c = 0, d = 0;
    final missing = <String>{};
    int? convert(String from, int minor) {
      final r = rate(from);
      if (r == null) {
        missing.add(from);
        return null;
      }
      return convertMinor(minor, from, currency, r);
    }

    for (final f in friends) {
      f.byCurrency.forEach((cur, v) {
        final x = convert(cur, v) ?? 0;
        if (x > 0) a += x;
        if (x < 0) c -= x;
      });
    }
    for (final p in private) {
      p.balances.forEach((cur, v) {
        final x = convert(cur, v) ?? 0;
        if (x > 0) b += x;
        if (x < 0) d -= x;
      });
    }
    return Overview(owedShared: a, owedPrivate: b, oweShared: c, owePrivate: d, missing: missing);
  }
}

/// One line of what you personally spent: your share of a shared expense, or
/// something you bought alone.
class SpendLine {
  const SpendLine({
    required this.date,
    required this.title,
    required this.category,
    required this.amount,
    this.group,
    this.entry,
    this.spend,
  });

  final DateTime date;
  final String title;
  final String category;

  /// In your main currency.
  final int amount;
  final GroupBook? group;
  final Entry? entry;
  final Spend? spend;
}

/// Everything you spent, newest first, whoever paid at the time.
List<SpendLine> buildSpending(
  List<GroupBook> books,
  List<Spend> spends,
  String currency,
  double? Function(String from) rate,
) {
  final out = <SpendLine>[
    for (final s in spends)
      if (rate(s.currency) case final r?)
        SpendLine(
          date: s.date,
          title: s.title,
          category: s.category,
          amount: convertMinor(s.amount, s.currency, currency, r),
          spend: s,
        ),
  ];
  for (final b in books) {
    final cur = b.group.currency;
    final r = rate(cur);
    if (r == null) continue;
    for (final e in b.entries) {
      if (!e.isExpense) continue;
      final share = e.line.inCurrency(cur).owed[b.meId] ?? 0;
      if (share <= 0) continue;
      out.add(
        SpendLine(
          date: e.date,
          title: e.title,
          category: e.category,
          amount: convertMinor(share, cur, currency, r),
          group: b,
          entry: e,
        ),
      );
    }
  }
  return out..sort((a, b) => b.date.compareTo(a.date));
}
