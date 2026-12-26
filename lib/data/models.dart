import '../core/balances.dart';
import '../core/categories.dart';
import '../core/dates.dart';
import '../core/interest.dart';
import '../core/loans.dart';
import '../core/split.dart';
import 'doc_store.dart';

String _s(Object? v, [String or = '']) => v is String ? v : or;
String? _sn(Object? v) => v is String && v.isNotEmpty ? v : null;
int _i(Object? v) => v is num ? v.toInt() : 0;
DateTime? _t(Object? v) => v is DateTime ? v.toLocal() : null;
List<String> _ls(Object? v) => [
  if (v is List)
    for (final x in v)
      if (x is String) x,
];

/// The person using the app.
class Me {
  const Me({required this.uid, required this.name, this.email, this.photoUrl, this.guest = false});

  /// Used until someone signs in. Everything stays on the device.
  static const guestUid = 'local';

  final String uid;
  final String name;
  final String? email;
  final String? photoUrl;
  final bool guest;
}

class Profile {
  const Profile({
    this.name = '',
    this.upiId,
    this.currency = 'INR',
    this.budgets = const {},
    this.figures = const {},
    this.pictures = const {},
    this.seenActivity,
    this.phone,
    this.phoneKey,
    this.phoneLater = false,
    this.greeted = const {},
  });

  final String name;
  final String? upiId;
  final String currency;

  /// Your mobile number with its country code. Only you can read it.
  final String? phone;

  /// The one friends can find you by right now, see `numberKey`. It's behind [phone] until
  /// the server knows about a new number.
  final String? phoneKey;

  /// Asked for your number and you'd rather not.
  final bool phoneLater;

  /// Whose question whether it's you is out, and since when.
  final Map<String, DateTime> greeted;

  /// Monthly limits in [currency], by category ID. `all` is the overall one.
  final Map<String, int> budgets;

  /// Which wooden figure stands for whom, by name in small letters.
  final Map<String, int> figures;

  /// Pictures chosen by hand, by what the bill was called. The same words get
  /// the same picture next time.
  final Map<String, String> pictures;
  final DateTime? seenActivity;

  static Profile from(Json m) => Profile(
    name: _s(m['name']),
    upiId: _sn(m['upiId']),
    currency: _s(m['currency'], 'INR'),
    budgets: readInts(m['budgets']),
    figures: readInts(m['figures']),
    pictures: {
      if (m['pictures'] case final Map<Object?, Object?> all)
        for (final e in all.entries)
          if (e.value case final String id) '${e.key}': id,
    },
    seenActivity: _t(m['seenActivity']),
    phone: _sn(m['phone']),
    phoneKey: _sn(m['phoneKey']),
    phoneLater: m['phoneLater'] == true,
    greeted: {
      if (m['greeted'] case final Map<Object?, Object?> all)
        // No time yet means it's from just now.
        for (final e in all.entries) '${e.key}': _t(e.value) ?? DateTime(2100),
    },
  );
}

// ---- groups ----------------------------------------------------------------

enum GroupKind {
  trip('Trip'),
  home('Home'),
  couple('Couple'),
  event('Event'),
  other('Other'),

  /// Just you and one friend. Shown under the friend's name, not as a group.
  direct('One friend');

  const GroupKind(this.label);
  final String label;

  static GroupKind parse(Object? v) => values.firstWhere((k) => k.name == v, orElse: () => other);
}

class Member {
  const Member({
    required this.id,
    required this.name,
    this.uid,
    this.photoUrl,
    this.upiId,
    this.contact,
    this.left = false,
  });

  /// Expenses point at this ID, not at an account. That is what lets someone
  /// start as a plain name and take it over later without touching any expense.
  final String id;
  final String name;

  /// Set once a real account has taken this name.
  final String? uid;
  final String? photoUrl;
  final String? upiId;

  /// `<uid>/<personId>`: which of that account's private contacts this is.
  /// Only means anything to the account that added them.
  final String? contact;
  final bool left;

  bool get joined => uid != null;

  String? contactFor(String uid) =>
      contact != null && contact!.startsWith('$uid/') ? contact!.substring(uid.length + 1) : null;

  Json toMap() => {
    'name': name,
    'uid': uid,
    'photoUrl': photoUrl,
    // Someone who has joined keeps theirs in the group's `upi`, see [Group.from].
    'upiId': uid == null ? upiId : null,
    'contact': contact,
    'left': left,
  };

  static Member from(String id, Object? v, [Map<Object?, Object?> upi = const {}]) {
    final m = v is Map ? v : const {};
    final uid = _sn(m['uid']);
    return Member(
      id: id,
      name: _s(m['name'], 'Someone'),
      uid: uid,
      photoUrl: _sn(m['photoUrl']),
      upiId: _sn(uid == null ? m['upiId'] : upi[uid]),
      contact: _sn(m['contact']),
      left: m['left'] == true,
    );
  }
}

class Group {
  const Group({
    required this.id,
    required this.name,
    required this.kind,
    required this.currency,
    required this.members,
    required this.uids,
    this.simplify = true,
    this.defaultSplit,
    this.usualTerms,
    this.poolOn = false,
    this.poolHolder,
    this.code,
    this.cover,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.deleted = false,
  });

  final String id;
  final String name;
  final GroupKind kind;
  final String currency;
  final Map<String, Member> members;
  final List<String> uids;
  final bool simplify;
  final SplitSpec? defaultSplit;

  /// Interest that new bills start with.
  final UsualTerms? usualTerms;
  final bool poolOn;
  final String? poolHolder;

  /// Short group ID others can type to ask to join.
  final String? code;

  /// One of the photos that come with the app, or `photo:<id>` for one of your
  /// own. Null until someone picks.
  final String? cover;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool deleted;

  bool get isDirect => kind == GroupKind.direct;

  List<Member> get active =>
      members.values.where((m) => !m.left).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Member? memberOf(String uid) => members.values.where((m) => m.uid == uid).firstOrNull;

  String nameOf(String memberId) => memberId == poolId ? 'Trip pool' : members[memberId]?.name ?? 'Someone';

  static Group from(Doc d) {
    final m = d.data;
    final split = m['defaultSplit'];
    // Where to pay each account. The rules let only its owner change an entry,
    // so nobody can put their own UPI ID under a friend's name.
    final upi = m['upi'] is Map ? m['upi'] as Map : const {};
    return Group(
      id: d.id,
      name: _s(m['name'], 'Group'),
      kind: GroupKind.parse(m['kind']),
      currency: _s(m['currency'], 'INR'),
      members: {
        if (m['members'] is Map)
          for (final e in (m['members'] as Map).entries) '${e.key}': Member.from('${e.key}', e.value, upi),
      },
      uids: _ls(m['uids']),
      simplify: m['simplify'] != false,
      defaultSplit: split is Map ? SplitSpec.fromMap(split) : null,
      usualTerms: UsualTerms.from(m['interest']),
      poolOn: m['poolOn'] == true,
      poolHolder: _sn(m['poolHolder']),
      code: _sn(m['code']),
      cover: _sn(m['cover']),
      createdBy: _sn(m['createdBy']),
      createdAt: _t(m['createdAt']),
      updatedAt: _t(m['updatedAt']),
      deleted: m['deleted'] == true,
    );
  }
}

enum EntryKind {
  expense,
  payment,
  poolIn,
  poolOut;

  static EntryKind parse(Object? v) => values.firstWhere((k) => k.name == v, orElse: () => expense);
}

/// How a payment was made, as the end of a sentence. Null when it isn't said.
String? methodWords(String? method) => switch (method) {
  'upi' => 'by UPI',
  'cash' => 'in cash',
  'bank' => 'by bank',
  'writeOff' => 'written off',
  _ => null,
};

/// Anything that moves balances in a group: an expense, a payment, or money
/// going into or out of the trip pool.
class Entry {
  const Entry({
    required this.id,
    required this.groupId,
    required this.kind,
    required this.title,
    required this.amount,
    required this.currency,
    required this.date,
    required this.paid,
    required this.owed,
    this.rate = 1,
    this.category = 'other',
    this.pic,
    this.split = const SplitSpec(),
    this.terms,
    this.note,
    this.photoId,
    this.method,
    this.interest = 0,
    this.letGo = 0,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.recurringId,
    this.deleted = false,
  });

  final String id;
  final String groupId;
  final EntryKind kind;
  final String title;
  final int amount;
  final String currency;
  final double rate;
  final DateTime date;
  final Map<String, int> paid;
  final Map<String, int> owed;
  final String category;

  /// The picture it was saved with, so it looks the same to everyone. Null for
  /// bills from before there were several.
  final String? pic;
  final SplitSpec split;

  /// Free until a day, then interest. Only bills have this.
  final Terms? terms;
  final String? note;
  final String? photoId;
  final String? method;

  /// Interest that was paid on top of [amount]. It isn't part of the balance.
  final int interest;

  /// Interest that whoever got this payment did without.
  final int letGo;
  final String? createdBy; // member name at the time, for display
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? recurringId;
  final bool deleted;

  bool get isExpense => kind == EntryKind.expense;

  LedgerLine get line => LedgerLine(amount: amount, currency: currency, rate: rate, paid: paid, owed: owed);

  /// The same for working out interest. [as] is for one that has no ID yet.
  DatedLine dated([String? as]) {
    // A bill dated ahead is in the balance from the day it was written down, so
    // that's when it counts here too.
    final written = createdAt == null ? today() : dayOf(createdAt!.toUtc());
    return DatedLine(
      id: as ?? id,
      date: isExpense && written.isBefore(date) ? written : date,
      line: line,
      terms: isExpense ? terms : null,
      settled: kind == EntryKind.payment ? interest + letGo : 0,
    );
  }

  /// What changed hands, with the interest.
  int get handed => amount + interest;

  Category get categoryInfo => Category.of(category);

  Json toMap() => {
    'kind': kind.name,
    'title': title,
    'amount': amount,
    'currency': currency,
    'rate': rate,
    'date': dayKey(date),
    'paid': paid,
    'owed': owed,
    'category': category,
    'pic': pic,
    'split': split.toMap(),
    'interest': terms?.toMap(),
    'note': note,
    'photoId': photoId,
    'method': method,
    'paidInterest': interest > 0 ? interest : null,
    'letGo': letGo > 0 ? letGo : null,
    'recurringId': recurringId,
    'deleted': deleted,
  };

  static Entry from(String groupId, Doc d) {
    final m = d.data;
    return Entry(
      id: d.id,
      groupId: groupId,
      kind: EntryKind.parse(m['kind']),
      title: _s(m['title'], 'Bill'),
      amount: _i(m['amount']),
      currency: _s(m['currency'], 'INR'),
      rate: (m['rate'] as num?)?.toDouble() ?? 1,
      date: parseDay(m['date']),
      paid: readInts(m['paid']),
      owed: readInts(m['owed']),
      category: _s(m['category'], 'other'),
      pic: _sn(m['pic']),
      split: SplitSpec.fromMap(m['split']),
      terms: Terms.from(m['interest']),
      note: _sn(m['note']),
      photoId: _sn(m['photoId']),
      method: _sn(m['method']),
      interest: _i(m['paidInterest']),
      letGo: _i(m['letGo']),
      createdBy: _sn(m['createdBy']),
      createdAt: _t(m['createdAt']),
      updatedAt: _t(m['updatedAt']),
      recurringId: _sn(m['recurringId']),
      deleted: m['deleted'] == true,
    );
  }

  /// The same bill with other terms for interest, or none.
  Entry withTerms(Terms? terms) => Entry.from(groupId, Doc(id, {...toMap(), 'interest': terms?.toMap()}));

  Entry copyWith({
    String? id,
    DateTime? date,
    String? category,
    String? pic,
    String? recurringId,
    bool? deleted,
    String? photoId,
  }) => Entry(
    id: id ?? this.id,
    groupId: groupId,
    kind: kind,
    title: title,
    amount: amount,
    currency: currency,
    rate: rate,
    date: date ?? this.date,
    paid: paid,
    owed: owed,
    category: category ?? this.category,
    pic: pic ?? this.pic,
    split: split,
    terms: terms,
    note: note,
    photoId: photoId ?? this.photoId,
    method: method,
    interest: interest,
    letGo: letGo,
    createdBy: createdBy,
    createdAt: createdAt,
    updatedAt: updatedAt,
    recurringId: recurringId ?? this.recurringId,
    deleted: deleted ?? this.deleted,
  );
}

/// A bill that adds itself again on schedule.
class Recurring {
  const Recurring({
    required this.id,
    required this.repeat,
    required this.start,
    required this.last,
    required this.template,
    this.stopped = false,
  });

  final String id;
  final Repeat repeat;
  final DateTime start;
  final DateTime last; // most recent date already added
  final Json template;
  final bool stopped;

  static Recurring? from(Doc d) {
    final repeat = Repeat.parse(d.data['repeat']);
    final t = d.data['template'];
    if (repeat == null || t is! Map) return null;
    return Recurring(
      id: d.id,
      repeat: repeat,
      start: parseDay(d.data['start']),
      last: parseDay(d.data['last']),
      template: deepCopy(t),
      stopped: d.data['stopped'] == true,
    );
  }
}

class Activity {
  const Activity({
    required this.id,
    required this.groupId,
    required this.type,
    required this.by,
    required this.byUid,
    required this.at,
    this.entryId,
    this.title = '',
    this.amount,
    this.currency,
    this.changes = const [],
  });

  final String id;
  final String groupId;

  /// added, edited, deleted, restored, paid, poolIn, poolOut, joined, left,
  /// renamed, settings, commented
  final String type;
  final String by;
  final String byUid;
  final DateTime at;
  final String? entryId;
  final String title;
  final int? amount;
  final String? currency;
  final List<String> changes;

  static Activity from(String groupId, Doc d) {
    final m = d.data;
    return Activity(
      id: d.id,
      groupId: groupId,
      type: _s(m['type']),
      by: _s(m['by'], 'Someone'),
      byUid: _s(m['byUid']),
      at: _t(m['at']) ?? _t(m['updatedAt']) ?? timeNow(),
      entryId: _sn(m['entryId']),
      title: _s(m['title']),
      amount: m['amount'] is num ? _i(m['amount']) : null,
      currency: _sn(m['currency']),
      changes: _ls(m['changes']),
    );
  }
}

class Comment {
  const Comment({
    required this.id,
    required this.entryId,
    required this.text,
    required this.by,
    required this.byUid,
    required this.at,
  });

  final String id, entryId, text, by, byUid;
  final DateTime at;

  static Comment from(Doc d) => Comment(
    id: d.id,
    entryId: _s(d.data['entryId']),
    text: _s(d.data['text']),
    by: _s(d.data['by'], 'Someone'),
    byUid: _s(d.data['byUid']),
    at: _t(d.data['at']) ?? _t(d.data['updatedAt']) ?? timeNow(),
  );
}

/// Someone asking to join a group by its ID.
class JoinRequest {
  const JoinRequest({required this.uid, required this.name, this.photoUrl, this.at});
  final String uid;
  final String name;
  final String? photoUrl;
  final DateTime? at;

  static JoinRequest from(Doc d) => JoinRequest(
    uid: d.id,
    name: _s(d.data['name'], 'Someone'),
    photoUrl: _sn(d.data['photoUrl']),
    at: _t(d.data['updatedAt']),
  );
}

// ---- private to you --------------------------------------------------------

/// Someone in your own list. They need no account and never see this.
class Person {
  const Person({
    required this.id,
    required this.name,
    this.phone,
    this.upiId,
    this.uid,
    this.waits,
    this.open = false,
    this.updatedAt,
    this.deleted = false,
  });

  final String id;
  final String name;
  final String? phone;
  final String? upiId;

  /// Their account, once they joined under this name or you said it's them.
  final String? uid;

  /// The number you wait for them at, see `numberKey`. Only for people with shared bills:
  /// nobody can find out that you noted something down about them.
  final String? waits;

  /// Whether what you add about them from now on is shown to them as well.
  final bool open;
  final DateTime? updatedAt;
  final bool deleted;

  static Person from(Doc d) => Person(
    id: d.id,
    name: _s(d.data['name'], 'Someone'),
    phone: _sn(d.data['phone']),
    upiId: _sn(d.data['upiId']),
    uid: _sn(d.data['uid']),
    waits: _sn(d.data['waits']),
    open: d.data['open'] == true,
    updatedAt: _t(d.data['updatedAt']),
    deleted: d.data['deleted'] == true,
  );
}

/// Someone who signed in with a number you have in your list. Whether it's them only you
/// can say, so until then they see nothing.
class Hello {
  const Hello({required this.uid, required this.name, required this.phoneKey, this.photoUrl, this.no = false});
  final String uid;

  /// What they call themselves.
  final String name;
  final String? photoUrl;
  final String phoneKey;

  /// You said it isn't them.
  final bool no;

  static Hello from(Doc d) => Hello(
    uid: d.id,
    name: _s(d.data['name'], 'Someone'),
    photoUrl: _sn(d.data['photoUrl']),
    phoneKey: _s(d.data['phoneKey']),
    no: d.data['no'] == true,
  );
}

class Loan {
  const Loan({
    required this.id,
    required this.personId,
    required this.kind,
    required this.amount,
    required this.currency,
    required this.date,
    this.due,
    this.terms,
    this.side,
    this.note,
    this.photoId,
    this.createdAt,
    this.deleted = false,
    this.shownIn,
  });

  final String id;
  final String personId;
  final LoanKind kind;
  final int amount;
  final String currency;
  final DateTime date;
  final DateTime? due;

  /// Interest, and from when.
  final Terms? terms;

  /// Whose debt a write-off was taken off, see [LoanEvent.side].
  final int? side;
  final String? note;
  final String? photoId;
  final DateTime? createdAt;
  final bool deleted;

  /// The shared bills it went to when it was made public. It's [deleted] here then.
  final String? shownIn;

  LoanEvent get event => LoanEvent(
    id: id,
    kind: kind,
    amount: amount,
    date: date,
    due: due,
    terms: terms,
    side: side,
    order: createdAt?.millisecondsSinceEpoch ?? 9000000000000000,
  );

  Json toMap() => {
    'personId': personId,
    'kind': kind.name,
    'amount': amount,
    'currency': currency,
    'date': dayKey(date),
    'due': due == null ? null : dayKey(due!),
    'interest': terms?.toMap(),
    'yearlyRate': null,
    'side': side,
    'note': note,
    'photoId': photoId,
    'deleted': deleted,
  };

  /// Before there was a free time, interest was a yearly rate from the first day.
  static Terms? _fromTheStart(Json m) {
    final rate = readRate(m['yearlyRate'], monthly: false, private: true);
    return rate == null ? null : Terms(freeUntil: parseDay(m['date']), rate: rate, monthly: false);
  }

  static Loan from(Doc d) {
    final m = d.data;
    return Loan(
      id: d.id,
      personId: _s(m['personId']),
      kind: LoanKind.parse(m['kind']),
      amount: _i(m['amount']),
      currency: _s(m['currency'], 'INR'),
      date: parseDay(m['date']),
      due: m['due'] is String ? parseDay(m['due']) : null,
      terms: Terms.from(m['interest'], private: true) ?? _fromTheStart(m),
      side: m['side'] == null ? null : _i(m['side']),
      note: _sn(m['note']),
      photoId: _sn(m['photoId']),
      createdAt: _t(m['createdAt']),
      deleted: m['deleted'] == true,
      shownIn: _sn(m['shownIn']),
    );
  }
}

/// Something you bought for yourself, with nobody to split it with.
class Spend {
  const Spend({
    required this.id,
    required this.title,
    required this.amount,
    required this.currency,
    required this.date,
    this.category = 'other',
    this.pic,
    this.note,
    this.photoId,
    this.deleted = false,
  });

  final String id;
  final String title;
  final int amount;
  final String currency;
  final DateTime date;
  final String category;
  final String? pic;
  final String? note;
  final String? photoId;
  final bool deleted;

  Json toMap() => {
    'title': title,
    'amount': amount,
    'currency': currency,
    'date': dayKey(date),
    'category': category,
    'pic': pic,
    'note': note,
    'photoId': photoId,
    'deleted': deleted,
  };

  static Spend from(Doc d) => Spend(
    id: d.id,
    title: _s(d.data['title'], 'Spending'),
    amount: _i(d.data['amount']),
    currency: _s(d.data['currency'], 'INR'),
    date: parseDay(d.data['date']),
    category: _s(d.data['category'], 'other'),
    pic: _sn(d.data['pic']),
    note: _sn(d.data['note']),
    photoId: _sn(d.data['photoId']),
    deleted: d.data['deleted'] == true,
  );
}
