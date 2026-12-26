import 'package:collection/collection.dart';

import '../core/balances.dart';
import '../core/categories.dart';
import '../core/dates.dart';
import '../core/ids.dart';
import '../core/interest.dart';
import '../core/loans.dart';
import '../core/money.dart';
import '../core/numbers.dart';
import '../core/pictures.dart';
import '../core/split.dart';
import 'doc_store.dart';
import 'models.dart';

/// Someone being added to a group.
class NewMember {
  const NewMember(this.name, {this.person});
  final String name;

  /// Links the name to one of your private contacts, so their balance shows up
  /// under the right person.
  final Person? person;
}

/// Told after something happens in a group, to notify the other members.
typedef ActivitySink = void Function(String groupId, String activityId);
typedef AskSink = void Function(String groupId);

/// Told after you've let someone know that you're here, to tell their phone too.
typedef HelloSink = void Function(String uid);

/// Every change the app can make. Each method is one all-or-nothing write that
/// also records who did it, so the activity feed and edit history can't drift
/// from the data.
class Ledger {
  Ledger(this.store, this.me, {this.profile = const Profile(), this.onActivity, this.onAsk, this.onHello});

  final DocStore store;
  final Me me;
  final Profile profile;
  final ActivitySink? onActivity;
  final AskSink? onAsk;
  final HelloSink? onHello;

  String get _mine => 'users/${me.uid}';

  String get myName => profile.name.isNotEmpty ? profile.name : me.name;

  (Write, String) _activity(
    String gid,
    String type, {
    String? entryId,
    String title = '',
    int? amount,
    String? currency,
    List<String> changes = const [],
    String? by,
  }) {
    final id = newId();
    return (
      SetDoc('groups/$gid/activity/$id', {
        'type': type,
        'by': by ?? myName,
        'byUid': me.uid,
        'entryId': entryId,
        'title': title,
        'amount': amount,
        'currency': currency,
        'changes': changes,
        'at': const ServerNow(),
        'updatedAt': const ServerNow(),
      }),
      id,
    );
  }

  Future<void> _commit(
    String gid,
    List<Write> writes,
    (Write, String) activity, {
    bool wait = false,
    bool tell = true,
  }) async {
    final all = [...writes, activity.$1];
    await (wait ? store.commitAndWait(all) : store.commit(all));
    if (tell) onActivity?.call(gid, activity.$2);
  }

  Write _touch(String gid, Json fields) => EditDoc('groups/$gid', {...fields, 'updatedAt': const ServerNow()});

  // ---- groups ----

  Json _meAsMember() => Member(id: '', name: myName, uid: me.uid, photoUrl: me.photoUrl).toMap();

  Json _asMember(NewMember m) => Member(
    id: '',
    name: m.name.trim(),
    uid: m.person?.uid,
    upiId: m.person?.upiId,
    contact: m.person == null ? null : '${me.uid}/${m.person!.id}',
  ).toMap();

  Future<String> createGroup({
    required String name,
    required GroupKind kind,
    required String currency,
    List<NewMember> members = const [],
    String? id,

    /// Chosen in advance when an expense is being written before its group
    /// exists: yours first, then one per member.
    List<String>? memberIds,
  }) async {
    final gid = id ?? newId();
    final ids = memberIds ?? [for (var i = 0; i <= members.length; i++) newId()];
    final uids = {me.uid, for (final m in members) ?m.person?.uid};
    await _commit(
      gid,
      [
        SetDoc('groups/$gid', {
          'name': name.trim(),
          'kind': kind.name,
          'currency': currency,
          'members': {ids.first: _meAsMember(), for (final (i, m) in members.indexed) ids[i + 1]: _asMember(m)},
          'uids': uids.toList(),
          'upi': {if (profile.upiId != null) me.uid: profile.upiId},
          'simplify': true,
          'poolOn': false,
          'createdBy': me.uid,
          'createdAt': const ServerNow(),
          'updatedAt': const ServerNow(),
          'deleted': false,
        }),
        // A space for two is only made for something that goes in it, and that is
        // what the friend hears about.
      ],
      _activity(gid, 'created', title: name.trim()),
      tell: kind != GroupKind.direct,
    );
    return gid;
  }

  /// The one-to-one space already shared with a friend, if there is one.
  Group? existingDirect(Person person, List<Group> groups) {
    for (final g in groups) {
      if (!g.isDirect || g.deleted) continue;
      final other = g.members.values.where((m) => m.uid != me.uid).firstOrNull;
      if (other == null) continue;
      if (other.contactFor(me.uid) == person.id || (person.uid != null && other.uid == person.uid)) return g;
    }
    return null;
  }

  /// The same, made if it doesn't exist yet.
  Future<String> directWith(Person person, List<Group> groups) async {
    if (existingDirect(person, groups) case final g?) return g.id;
    return createGroup(
      name: '',
      kind: GroupKind.direct,
      currency: profile.currency,
      members: [NewMember(person.name, person: person)],
    );
  }

  Future<Group> loadGroup(String gid) async => Group.from((await store.read('groups/$gid'))!);

  Future<void> renameGroup(Group g, String name) => _commit(g.id, [
    _touch(g.id, {'name': name.trim()}),
    if (g.code != null) EditDoc('codes/${g.code}', {'name': name.trim(), 'updatedAt': const ServerNow()}),
  ], _activity(g.id, 'renamed', title: name.trim(), changes: ['Was ${g.name}']));

  Future<void> editGroup(
    Group g, {
    GroupKind? kind,
    bool? simplify,
    SplitSpec? defaultSplit,
    bool clearSplit = false,
    String? cover,
  }) => store.commit([
    _touch(g.id, {
      'kind': ?kind?.name,
      'simplify': ?simplify,
      'cover': ?cover,
      if (defaultSplit != null) 'defaultSplit': defaultSplit.toMap(),
      if (clearSplit) 'defaultSplit': null,
    }),
  ]);

  /// Interest for new bills, and for [also], bills that are there already. Those
  /// are free from today for as long as new ones are. Everyone hears about it.
  Future<void> setUsualTerms(Group g, UsualTerms? terms, {List<Entry> also = const []}) async {
    final own = terms?.startingOn(today()).toMap();
    const size = 200;
    for (var i = 0; i < also.length; i += size) {
      await store.commit([
        for (final e in also.skip(i).take(size))
          EditDoc('groups/${g.id}/entries/${e.id}', {'interest': own, 'updatedAt': const ServerNow()}),
      ]);
    }
    await _commit(
      g.id,
      [
        _touch(g.id, {'interest': terms?.toMap()}),
      ],
      _activity(
        g.id,
        'interest',
        title: g.name,
        changes: [
          terms == null ? 'No interest on new bills' : '${terms.text}, for new bills',
          if (also.isNotEmpty)
            terms == null
                ? 'Taken off ${also.length} ${also.length == 1 ? 'bill' : 'bills'}'
                : 'Also ${also.length} unpaid ${also.length == 1 ? 'bill' : 'bills'}, '
                      'free until ${shortDay(terms.startingOn(today()).freeUntil)}',
        ],
      ),
    );
  }

  Future<List<String>> addMembers(Group g, List<NewMember> people) async {
    if (people.isEmpty) return const [];
    final ids = [for (final _ in people) newId()];
    final uids = [for (final p in people) ?p.person?.uid];
    await _commit(g.id, [
      _touch(g.id, {
        for (var i = 0; i < people.length; i++) 'members.${ids[i]}': _asMember(people[i]),
        if (uids.isNotEmpty) 'uids': ArrayAdd(uids),
      }),
    ], _activity(g.id, 'membersAdded', title: people.map((p) => p.name.trim()).join(', ')));
    return ids;
  }

  Future<void> editMember(Group g, String memberId, {String? name, String? upiId}) => store.commit([
    _touch(g.id, {
      if (name != null) 'members.$memberId.name': name.trim(),
      if (upiId != null) 'members.$memberId.upiId': upiId.trim().isEmpty ? null : upiId.trim(),
    }),
  ]);

  /// Saves where to pay someone. A friend who has joined says that themselves,
  /// so for them it only goes in your own contacts, where nobody else sees it.
  Future<void> setUpiFor(Group g, Member m, String upiId, {Person? contact}) async {
    if (!m.joined) return editMember(g, m.id, upiId: upiId);
    if (contact != null) return editPerson(contact, upiId: upiId);
    await addPerson(m.name, uid: m.uid, upiId: upiId);
  }

  /// Lets everyone in a group see where to pay you.
  Future<void> shareUpi(Group g) => store.commit([
    _touch(g.id, {'upi.${me.uid}': profile.upiId}),
  ]);

  /// Keeps their name on past expenses but takes them out of new ones. If they
  /// have an account, they stop seeing the group.
  Future<void> removeMember(Group g, Member m) {
    final leaving = m.uid == me.uid;
    return _commit(g.id, [
      _touch(g.id, {
        'members.${m.id}.left': true,
        if (m.uid != null) 'uids': ArrayRemove([m.uid]),
        if (m.uid != null) 'members.${m.id}.uid': null,
        if (leaving) 'upi.${me.uid}': const RemoveField(),
      }),
      // A new link, so the old one can't bring them straight back.
      if (m.uid != null && !leaving)
        SetDoc('groups/${g.id}/secrets/invite', {'token': newInviteToken(), 'updatedAt': const ServerNow()}),
    ], _activity(g.id, leaving ? 'left' : 'removed', title: m.name));
  }

  Future<void> bringBack(Group g, Member m) => _commit(g.id, [
    _touch(g.id, {'members.${m.id}.left': false}),
  ], _activity(g.id, 'membersAdded', title: m.name));

  Future<void> setGroupDeleted(Group g, bool deleted) => _commit(g.id, [
    _touch(g.id, {'deleted': deleted}),
    if (g.code != null) EditDoc('codes/${g.code}', {'closed': deleted, 'updatedAt': const ServerNow()}),
  ], _activity(g.id, deleted ? 'groupDeleted' : 'groupRestored', title: g.name));

  Future<void> setPool(Group g, {required bool on, String? holder}) => store.commit([
    _touch(g.id, {'poolOn': on, 'poolHolder': holder}),
  ]);

  // ---- inviting and joining ----

  /// The secret in the group's invite link, made the first time it's needed.
  /// Making a new one stops the old link from working.
  Future<String> inviteToken(Group g, {bool renew = false}) async {
    final path = 'groups/${g.id}/secrets/invite';
    if (!renew) {
      final now = (await store.read(path))?.data['token'];
      if (now is String) return now;
    }
    final token = newInviteToken();
    await store.commitAndWait([
      SetDoc(path, {'token': token, 'updatedAt': const ServerNow()}),
    ]);
    return token;
  }

  /// The short group ID, made the first time it's needed.
  Future<String> groupCode(Group g) async {
    if (g.code != null) return g.code!;
    for (var i = 0; i < 5; i++) {
      final code = newGroupCode();
      final free = await store.createIfMissing('codes/$code', {
        'gid': g.id,
        'name': g.name,
        'updatedAt': const ServerNow(),
      });
      if (!free) continue;
      await store.commitAndWait([
        _touch(g.id, {'code': code}),
      ]);
      return code;
    }
    throw const StoreProblem("Couldn't make a group ID. Try again.");
  }

  /// Finds a group by its ID. Null if there isn't one.
  Future<({String gid, String name})?> findGroup(String code) async {
    final d = (await store.read('codes/$code'))?.data;
    final gid = d?['gid'];
    if (gid is! String || d!['closed'] == true) return null;
    return (gid: gid, name: '${d['name'] ?? 'Group'}');
  }

  /// Asks the people in a group to let you in.
  Future<void> askToJoin(String gid) async {
    await store.commitAndWait([
      SetDoc('groups/$gid/requests/${me.uid}', {
        'name': myName,
        'photoUrl': me.photoUrl,
        'updatedAt': const ServerNow(),
      }),
    ]);
    onAsk?.call(gid);
  }

  Future<void> stopAsking(String gid) => store.commit([DeleteDoc('groups/$gid/requests/${me.uid}')]);

  /// Shows the invite link's secret to the server. If it's right, you can see
  /// the group and choose which name is yours.
  Future<Group> openInvite(String gid, String token) async {
    try {
      await store.commitAndWait([
        SetDoc('groups/$gid/joins/${me.uid}', {'token': token, 'updatedAt': const ServerNow()}),
      ]);
      final g = await loadGroup(gid);
      if (g.deleted) throw const StoreProblem('This group has been deleted.');
      return g;
    } on StoreProblem catch (e) {
      if (e.denied) throw const StoreProblem('This link stopped working. Ask for a new one.');
      rethrow;
    }
  }

  /// Joins after [openInvite]. With [as], takes over a name that is already
  /// there, along with its balance.
  Future<void> takeSeat(Group g, String token, {String? as}) {
    final mid = as ?? newId();
    return _commit(
      g.id,
      [
        SetDoc('groups/${g.id}/joins/${me.uid}', {'token': token, 'memberId': mid, 'updatedAt': const ServerNow()}),
        _touch(g.id, {
          if (as == null)
            'members.$mid': _meAsMember()
          else ...{
            'members.$mid.uid': me.uid,
            'members.$mid.name': myName,
            'members.$mid.photoUrl': me.photoUrl,
            'members.$mid.left': false,
          },
          'uids': ArrayAdd([me.uid]),
        }),
      ],
      _activity(g.id, 'joined', title: myName),
      wait: true,
    );
  }

  /// Lets someone in who asked to join by group ID. With [as], they take over a
  /// name that is already in the group, along with its balance.
  Future<void> acceptRequest(Group g, JoinRequest r, {String? as}) => _commit(
    g.id,
    [
      _touch(g.id, {
        if (as != null) ...{
          'members.$as.uid': r.uid,
          'members.$as.photoUrl': r.photoUrl,
        } else
          'members.${newId()}': Member(id: '', name: r.name, uid: r.uid, photoUrl: r.photoUrl).toMap(),
        'uids': ArrayAdd([r.uid]),
      }),
      DeleteDoc('groups/${g.id}/requests/${r.uid}'),
    ],
    _activity(g.id, 'joined', title: as == null ? r.name : g.nameOf(as)),
    wait: true,
  );

  /// Opens a group to a friend who was only a name when you added them. Their account is
  /// known since they took over that name somewhere else. Nobody hears about it: they find
  /// what is in there, as they would have if they had joined earlier.
  Future<void> letIn(Group g, Member m, {required String uid, String? photoUrl}) =>
      store.commit([_seat(g, m, uid: uid, photoUrl: photoUrl)]);

  Write _seat(Group g, Member m, {required String uid, String? photoUrl}) => _touch(g.id, {
    'members.${m.id}.uid': uid,
    'members.${m.id}.photoUrl': ?photoUrl,
    'uids': ArrayAdd([uid]),
  });

  /// The space for two once [person] is in it, if they have an account by now.
  Future<Group> withFriendIn(Person person, Group g) async {
    final m = g.isDirect ? g.members[_seatOf(person, g)] : null;
    if (m == null || m.uid != null || m.left || person.uid == null) return g;
    await letIn(g, m, uid: person.uid!);
    return loadGroup(g.id);
  }

  Future<void> declineRequest(Group g, JoinRequest r) => store.commit([DeleteDoc('groups/${g.id}/requests/${r.uid}')]);

  // ---- bringing in another app's records ----

  /// Creates a group and all its past expenses in one go.
  Future<String> importGroup({
    required String name,
    required GroupKind kind,
    required String currency,
    required List<NewMember> members,
    required List<String> memberIds,
    required List<Entry> Function(String gid) entries,
    required String source,
  }) async {
    final gid = await createGroup(name: name, kind: kind, currency: currency, members: members, memberIds: memberIds);
    final all = entries(gid);
    final (activity, _) = _activity(gid, 'imported', title: '${all.length} bills from $source');
    await store.commitAndWait([
      for (final e in all)
        SetDoc('groups/$gid/entries/${newId()}', {
          ...e.toMap(),
          'createdBy': myName,
          'createdAt': const ServerNow(),
          'updatedAt': const ServerNow(),
        }),
      activity,
    ]);
    return gid;
  }

  // ---- expenses and payments ----

  Future<String> saveEntry(Group g, Entry e, {Entry? before, Repeat? repeat}) async {
    final id = before?.id ?? (e.id.isEmpty ? newId() : e.id);
    final path = 'groups/${g.id}/entries/$id';
    if (before != null) {
      final changes = describeChanges(g, before, e);
      if (changes.isEmpty && repeat == null) return id;
      if (e.terms case final t?) {
        // Someone who wasn't in it before gets a week to hear about it first.
        final fresh = e.owed.keys.where((m) => !before.owed.containsKey(m));
        if (fresh.isNotEmpty) e = e.withTerms(t.joining(fresh, addDays(today(), 7)));
      }
      await _commit(
        g.id,
        [
          EditDoc(path, {..._edits(before, e), 'updatedAt': const ServerNow()}),
        ],
        _activity(
          g.id,
          'edited',
          entryId: id,
          title: e.title,
          amount: e.handed,
          currency: e.currency,
          changes: changes,
        ),
      );
      return id;
    }
    final rid = repeat == null ? null : newId();
    final data = {
      ...e.toMap(),
      'recurringId': ?rid,
      'createdBy': myName,
      'createdAt': const ServerNow(),
      'updatedAt': const ServerNow(),
    };
    await _commit(
      g.id,
      [
        SetDoc(path, data),
        if (rid != null)
          SetDoc('groups/${g.id}/recurring/$rid', {
            'repeat': repeat!.name,
            'start': dayKey(e.date),
            'last': dayKey(e.date),
            'template': {
              ...e.toMap(),
              'recurringId': rid,
              'photoId': null,
              'createdBy': myName,
              // How long the next ones are free, not until which day.
              'interest': _freeDays(e)?.toMap(),
            },
            'stopped': false,
            'updatedAt': const ServerNow(),
          }),
      ],
      _activity(
        g.id,
        switch (e.kind) {
          EntryKind.expense => 'added',
          EntryKind.payment => 'paid',
          EntryKind.poolIn => 'poolIn',
          EntryKind.poolOut => 'poolOut',
        },
        entryId: id,
        title: e.isExpense ? e.title : _whoToWhom(g, e),
        amount: e.handed,
        currency: e.currency,
        changes: [
          if (e.interest > 0) 'With ${formatMoney(e.interest, e.currency)} interest',
          if (e.terms case final t? when e.isExpense) t.agreed,
          if (e.letGo > 0) '${formatMoney(e.letGo, e.currency)} interest waived',
        ],
      ),
    );
    return id;
  }

  static UsualTerms? _freeDays(Entry e) {
    final t = e.terms;
    if (t == null) return null;
    final from = e.date.isAfter(today()) ? e.date : today();
    final days = daysBetween(from, t.freeUntil);
    return UsualTerms(freeDays: days < 0 ? 0 : days, rate: t.rate, monthly: t.monthly);
  }

  /// What an edit has to save. Someone else may have changed other things in the
  /// meantime, so whatever stayed the same here is left alone. What makes up the
  /// sums only works together, so that always goes as a whole.
  static Json _edits(Entry before, Entry after) {
    const sums = {'kind', 'amount', 'currency', 'rate', 'paid', 'owed', 'split'};
    const same = DeepCollectionEquality();
    final a = before.toMap(), b = after.toMap()..remove('recurringId');
    final money = sums.any((k) => !same.equals(a[k], b[k]));
    return {
      for (final MapEntry(:key, :value) in b.entries)
        if (sums.contains(key) ? money : !same.equals(a[key], value)) key: value,
    };
  }

  String _whoToWhom(Group g, Entry e) {
    final from = e.paid.keys.map(g.nameOf).join(', ');
    final to = e.owed.keys.map(g.nameOf).join(', ');
    return '$from paid $to';
  }

  Future<void> setEntryDeleted(Group g, Entry e, bool deleted) => _commit(
    g.id,
    [
      EditDoc('groups/${g.id}/entries/${e.id}', {'deleted': deleted, 'updatedAt': const ServerNow()}),
    ],
    _activity(
      g.id,
      deleted ? 'deleted' : 'restored',
      entryId: e.id,
      title: e.isExpense ? e.title : _whoToWhom(g, e),
      amount: e.handed,
      currency: e.currency,
    ),
  );

  /// Records that [from] paid [to] outside the app.
  Future<String> recordPayment(
    Group g, {
    required String from,
    required String to,
    required int amount,
    required DateTime date,
    String method = 'cash',
    String? note,
  }) => saveEntry(g, paymentEntry(g, from: from, to: to, amount: amount, date: date, method: method, note: note));

  Future<void> addComment(Group g, Entry e, String text) => _commit(g.id, [
    SetDoc('groups/${g.id}/comments/${newId()}', {
      'entryId': e.id,
      'text': text.trim(),
      'by': myName,
      'byUid': me.uid,
      'at': const ServerNow(),
      'updatedAt': const ServerNow(),
    }),
  ], _activity(g.id, 'commented', entryId: e.id, title: e.title, changes: [text.trim()]));

  Future<void> stopRepeating(String gid, String recurringId) => store.commit([
    EditDoc('groups/$gid/recurring/$recurringId', {'stopped': true, 'updatedAt': const ServerNow()}),
  ]);

  /// Adds any repeating bills that have come due. There is no server doing this,
  /// so whoever opens the app first does it for the group. Each repeat has a
  /// fixed ID made from its date, so two phones can't both add it.
  Future<int> addDueBills(String gid, List<Recurring> bills, {DateTime? on}) async {
    var added = 0;
    final now = on ?? today();
    for (final r in bills) {
      if (r.stopped) continue;
      final due = r.repeat.due(r.start, after: r.last, until: now);
      final terms = UsualTerms.from(r.template['interest']);
      for (final day in due) {
        final id = '${r.id}_${dayKey(day).replaceAll('-', '')}';
        final fresh = await store.createIfMissing('groups/$gid/entries/$id', {
          ...r.template,
          'date': dayKey(day),
          // Counted from today, because nobody knew about it before.
          'interest': terms?.startingOn(now).toMap(),
          'createdAt': const ServerNow(),
          'updatedAt': const ServerNow(),
        });
        if (fresh) added++;
      }
      if (due.isNotEmpty) {
        await store.commit([
          EditDoc('groups/$gid/recurring/${r.id}', {'last': dayKey(due.last), 'updatedAt': const ServerNow()}),
        ]);
      }
    }
    return added;
  }

  // ---- your own list of people, and private debts ----

  Future<Person> addPerson(String name, {String? phone, String? upiId, String? uid}) async {
    final p = Person(id: newId(), name: name.trim(), phone: phone, upiId: upiId, uid: uid);
    await store.commit([
      SetDoc('$_mine/people/${p.id}', {
        'name': p.name,
        'phone': phone,
        'upiId': upiId,
        'uid': uid,
        'deleted': false,
        'createdAt': const ServerNow(),
        'updatedAt': const ServerNow(),
      }),
    ]);
    return p;
  }

  Future<void> editPerson(
    Person p, {
    String? name,
    String? phone,
    String? upiId,
    String? uid,
    bool? open,
    bool? deleted,
  }) {
    String? clean(String v) => v.trim().isEmpty ? null : v.trim();
    return store.commit([
      EditDoc('$_mine/people/${p.id}', {
        'name': ?name?.trim(),
        if (phone != null) 'phone': clean(phone),
        if (upiId != null) 'upiId': clean(upiId),
        'uid': ?uid,
        'open': ?open,
        'deleted': ?deleted,
        'updatedAt': const ServerNow(),
      }),
    ]);
  }

  Future<String> saveLoan(Loan loan, {bool isNew = true}) async {
    final id = loan.id.isEmpty ? newId() : loan.id;
    final path = '$_mine/loans/$id';
    await store.commit([
      if (isNew)
        SetDoc(path, {...loan.toMap(), 'createdAt': const ServerNow(), 'updatedAt': const ServerNow()})
      else
        EditDoc(path, {...loan.toMap(), 'updatedAt': const ServerNow()}),
    ]);
    return id;
  }

  Future<void> setLoanDeleted(Loan loan, bool deleted) => store.commit([
    EditDoc('$_mine/loans/${loan.id}', {'deleted': deleted, 'updatedAt': const ServerNow()}),
  ]);

  /// Their name's place in a group you share.
  String _seatOf(Person person, Group group) => group.members.values
      .firstWhere((m) => m.contactFor(me.uid) == person.id || (person.uid != null && m.uid == person.uid))
      .id;

  // ---- finding friends by number ----

  /// How others see you before they know it's you.
  Json get _card => {
    'name': myName,
    'photoUrl': _isGooglePhoto(me.photoUrl) ? me.photoUrl : null,
    'updatedAt': const ServerNow(),
  };

  /// Lets whoever has your number find you by it, and no longer by the one before. Null
  /// takes it away.
  Future<void> beFoundBy(String? key) => store.commitAndWait([
    if (profile.phoneKey case final old? when old != key) DeleteDoc('numbers/$old/owners/${me.uid}'),
    EditDoc(_mine, {
      'phoneKey': key,
      // Others wait at another number.
      if (profile.phoneKey != key) 'greeted': <String, Object?>{},
      'updatedAt': const ServerNow(),
    }),
    if (key != null) SetDoc('numbers/$key/owners/${me.uid}', _card),
  ]);

  /// Tells whoever waits at your number that you're here. They are asked whether it's you,
  /// and until they say so you see nothing of theirs.
  Future<void> greet(String uid) async {
    final noted = EditDoc(_mine, {'greeted.$uid': const ServerNow(), 'updatedAt': const ServerNow()});
    try {
      await store.commitAndWait([
        noted,
        SetDoc('users/$uid/hellos/${me.uid}', {..._card, 'phoneKey': profile.phoneKey}),
      ]);
      onHello?.call(uid);
    } on StoreProblem catch (e) {
      // They found you first.
      if (e.denied) await store.commitAndWait([noted]);
    }
  }

  /// Waits at the number of someone who has bills with you but no account, so that you're
  /// asked once they join. With null no longer. Whoever is there already is found now.
  Future<void> waitFor(Person p, String? key, {List<Person> people = const []}) async {
    // Somebody else in your list may have the same number.
    final alone = !people.any((o) => o.id != p.id && o.waits == p.waits);
    await store.commitAndWait([
      if (p.waits case final old? when old != key && alone) DeleteDoc('numbers/$old/waiting/${me.uid}'),
      if (key != null) SetDoc('numbers/$key/waiting/${me.uid}', {'updatedAt': const ServerNow()}),
      EditDoc('$_mine/people/${p.id}', {'waits': key, 'updatedAt': const ServerNow()}),
    ]);
    if (key == null) return;
    for (final d in await store.readAll('numbers/$key/owners')) {
      if (d.id == me.uid) continue;
      // Never over an answer you have given.
      await store.createIfMissing('$_mine/hellos/${d.id}', {
        'name': d.data['name'],
        'photoUrl': d.data['photoUrl'],
        'phoneKey': key,
        'updatedAt': const ServerNow(),
      });
    }
  }

  /// It's them: what you share with this person is theirs to see as well from now on, in
  /// every group and between the two of you. What's only yours stays that way.
  Future<void> connect(
    Person person,
    Hello hello, {
    required List<Group> groups,
    List<Person> people = const [],
  }) async {
    final same = [person, ...people.where((p) => p.id != person.id && p.uid == null && p.waits == hello.phoneKey)];
    final seats = [
      for (final g in groups)
        if (!g.deleted && !g.uids.contains(hello.uid))
          if (g.active.where((m) => m.uid == null && same.any((p) => m.contactFor(me.uid) == p.id)).firstOrNull
              case final m?)
            (g, m),
    ];
    // In one step, so that it can't stop half way. The rest follows by itself, see [letIn].
    await store.commit([
      for (final p in same)
        EditDoc('$_mine/people/${p.id}', {'uid': hello.uid, 'waits': null, 'updatedAt': const ServerNow()}),
      if (person.waits case final key?) DeleteDoc('numbers/$key/waiting/${me.uid}'),
      DeleteDoc('$_mine/hellos/${hello.uid}'),
      for (final (g, m) in seats.take(20)) _seat(g, m, uid: hello.uid, photoUrl: hello.photoUrl),
    ]);
    for (final (g, m) in seats.take(20)) {
      await _commit(g.id, const [], _activity(g.id, g.isDirect ? 'linked' : 'joined', title: m.name));
    }
  }

  /// It's someone else with that number. They won't be asked about again.
  Future<void> notThem(Hello hello) => store.commit([
    EditDoc('$_mine/hellos/${hello.uid}', {'no': true, 'updatedAt': const ServerNow()}),
  ]);

  /// Takes back [connect]: they see nothing of what you share any more. Their name stays
  /// everywhere, along with its bills.
  Future<void> disconnect(Person person, List<Group> groups) async {
    final uid = person.uid;
    if (uid == null) return;
    final seats = [
      for (final g in groups)
        if (g.members.values.where((m) => m.uid == uid && m.contactFor(me.uid) == person.id).firstOrNull case final m?)
          (g, m),
    ];
    final key = switch (fullNumber(person.phone, mine: profile.phone)) {
      final number? => numberKey(number),
      null => '',
    };
    await store.commit([
      EditDoc('$_mine/people/${person.id}', {'uid': null, 'updatedAt': const ServerNow()}),
      SetDoc('$_mine/hellos/$uid', {
        'name': person.name,
        'photoUrl': null,
        'phoneKey': key,
        'no': true,
        'updatedAt': const ServerNow(),
      }),
      for (final (g, m) in seats)
        _touch(g.id, {
          'members.${m.id}.uid': null,
          'members.${m.id}.photoUrl': null,
          'uids': ArrayRemove([uid]),
        }),
    ]);
    for (final (g, _) in seats) {
      // A new link, so the old one can't bring them straight back.
      await store.commit([
        SetDoc('groups/${g.id}/secrets/invite', {'token': newInviteToken(), 'updatedAt': const ServerNow()}),
      ]);
    }
  }

  /// Shows someone entries from your private record. Each one becomes an ordinary
  /// shared bill or payment with its own date, note and photo, and leaves the
  /// private record in the same step, so nothing is ever counted twice or lost.
  /// They hear about all of them at once.
  ///
  /// This, [showNew] and [shareLoan] are the only ways a private amount becomes
  /// visible to someone else.
  Future<void> showLoans({
    required Person person,
    required Group group,
    required List<Loan> loans,
    required bool Function(Loan) givenByMe,

    /// Whether what they owe goes on growing interest. It is free for a week
    /// first, because they haven't heard of it yet.
    bool terms = true,

    /// Interest for the time before, for each currency. It goes in as a bill of
    /// its own.
    Map<String, int> interest = const {},

    /// By entry, or by currency for that interest. Left out means one to one.
    Map<String, double> rates = const {},

    /// Copies of the photos that belong to the group, by entry.
    Map<String, String> photos = const {},
  }) async {
    final mine = group.memberOf(me.uid)!.id, theirs = _seatOf(person, group);
    final shown = [
      for (final l in loans.sorted((a, b) => a.date.compareTo(b.date)))
        (
          l.id,
          publicEntry(
            group,
            l,
            mine: mine,
            theirs: theirs,
            givenByMe: givenByMe(l),
            rate: rates[l.id] ?? 1,
            photoId: photos[l.id],
            terms: terms,
          ),
        ),
      for (final MapEntry(key: cur, :value) in interest.entries)
        (
          null,
          publicEntry(
            group,
            Loan(
              id: '',
              personId: person.id,
              kind: value > 0 ? LoanKind.lent : LoanKind.borrowed,
              amount: value.abs(),
              currency: cur,
              date: today(),
              note: 'Interest until ${shortDay(today())}',
            ),
            mine: mine,
            theirs: theirs,
            givenByMe: value > 0,
            rate: rates[cur] ?? 1,
          ),
        ),
    ];
    if (shown.isEmpty) return;

    final ids = [for (final _ in shown) newId()];
    final currencies = {for (final (_, e) in shown) e.currency};
    final sum = shown.fold(0, (a, x) => a + (x.$2.line.net[mine] ?? 0)).abs();
    final only = shown.length == 1 ? shown.single.$2 : null;
    final news = _activity(
      group.id,
      'shown',
      entryId: only == null ? null : ids.single,
      title: only == null
          ? '${shown.length} entries'
          : only.isExpense
          ? only.title
          : 'a payment',
      amount: currencies.length > 1 || sum == 0 ? null : sum,
      currency: currencies.first,
    );

    // The server only allows so much in one go. Every step holds both halves of
    // each entry it moves, so stopping in between leaves nothing half done.
    const size = 16;
    for (var i = 0; i < shown.length; i += size) {
      final last = i + size >= shown.length;
      final writes = <Write>[
        for (final (n, (id, e)) in shown.indexed.skip(i).take(size)) ...[
          SetDoc('groups/${group.id}/entries/${ids[n]}', {
            ...e.toMap(),
            'createdBy': myName,
            'createdAt': const ServerNow(),
            'updatedAt': const ServerNow(),
          }),
          if (id != null)
            EditDoc('$_mine/loans/$id', {'deleted': true, 'shownIn': group.id, 'updatedAt': const ServerNow()}),
        ],
      ];
      await (last ? _commit(group.id, writes, news) : store.commit(writes));
    }
  }

  /// For someone you show everything: a new entry goes straight to the shared
  /// bills and never into the private record. Returns its ID.
  Future<String> showNew({
    required Person person,
    required Group group,
    required Loan loan,
    double rate = 1,
    String? photoId,

    /// The part of a payment that is for interest.
    int interest = 0,
  }) => saveEntry(
    group,
    publicEntry(
      group,
      loan,
      interest: interest,
      mine: group.memberOf(me.uid)!.id,
      theirs: _seatOf(person, group),
      givenByMe: loan.kind == LoanKind.lent || loan.kind == LoanKind.paidBack,
      rate: rate,
      photoId: photoId,
    ),
  );

  /// Turns what is left of a private debt into one normal shared expense.
  Future<String> shareLoan({
    required Person person,
    required Group group,
    required int balance,
    required String currency,
    double rate = 1,
    String? note,
  }) async {
    final mine = group.memberOf(me.uid)!.id;
    final theirs = _seatOf(person, group);
    final amount = balance.abs();
    final (payer, ower) = balance > 0 ? (mine, theirs) : (theirs, mine);
    final id = await saveEntry(
      group,
      Entry(
        id: '',
        groupId: group.id,
        kind: EntryKind.expense,
        title: note == null || note.isEmpty ? 'Money lent' : note,
        amount: amount,
        currency: currency,
        rate: rate,
        date: today(),
        paid: {payer: amount},
        owed: {ower: amount},
        split: SplitSpec(mode: SplitMode.exact, values: {ower: amount}),
      ),
    );
    await saveLoan(
      Loan(
        id: '',
        personId: person.id,
        kind: LoanKind.moved,
        side: balance.sign,
        amount: amount,
        currency: currency,
        date: today(),
        note: 'Moved to shared bills',
      ),
    );
    return id;
  }

  // ---- personal spending ----

  Future<void> saveSpend(Spend s, {bool isNew = true}) {
    final path = '$_mine/spends/${s.id.isEmpty ? newId() : s.id}';
    return store.commit([
      if (isNew)
        SetDoc(path, {...s.toMap(), 'createdAt': const ServerNow(), 'updatedAt': const ServerNow()})
      else
        EditDoc(path, {...s.toMap(), 'updatedAt': const ServerNow()}),
    ]);
  }

  Future<void> setSpendDeleted(Spend s, bool deleted) => store.commit([
    EditDoc('$_mine/spends/${s.id}', {'deleted': deleted, 'updatedAt': const ServerNow()}),
  ]);

  // ---- you ----

  /// The profile, made on first use.
  Future<Profile> ensureProfile({String currency = 'INR'}) async {
    if (await store.read(_mine) case final there?) return Profile.from(there.data);
    final first = <String, Object?>{
      'name': me.name,
      'upiId': null,
      'currency': currency,
      'budgets': <String, Object?>{},
    };
    await store.commit([
      SetDoc(_mine, {...first, 'updatedAt': const ServerNow()}),
    ]);
    return Profile.from(first);
  }

  /// Your name and UPI ID are copied into each group so friends can see them. Your [phone]
  /// isn't: what lets friends find you by it is [beFoundBy].
  Future<void> editProfile({
    String? name,
    String? upiId,
    String? currency,
    String? phone,
    bool? phoneLater,
    List<Group> groups = const [],
  }) {
    final upi = upiId?.trim();
    return store.commit([
      EditDoc(_mine, {
        'name': ?name?.trim(),
        if (upi != null) 'upiId': upi.isEmpty ? null : upi,
        'currency': ?currency,
        if (phone != null) 'phone': fullNumber(phone),
        'phoneLater': ?phoneLater,
        'updatedAt': const ServerNow(),
      }),
      if (name != null)
        if (profile.phoneKey case final key?) SetDoc('numbers/$key/owners/${me.uid}', {..._card, 'name': name.trim()}),
      if (name != null || upi != null)
        for (final g in groups)
          if (g.memberOf(me.uid) case final m?)
            _touch(g.id, {
              if (name != null) 'members.${m.id}.name': name.trim(),
              if (upi != null) 'upi.${me.uid}': upi.isEmpty ? const RemoveField() : upi,
            }),
    ]);
  }

  Future<void> setBudget(String category, int? limit) => store.commit([
    EditDoc(_mine, {
      'budgets.$category': limit == null || limit <= 0 ? const RemoveField() : limit,
      'updatedAt': const ServerNow(),
    }),
  ]);

  /// Saved whole, because names can have dots in them.
  Future<void> setFigures(Map<String, int> figures) => store.commit([
    EditDoc(_mine, {'figures': figures, 'updatedAt': const ServerNow()}),
  ]);

  /// Keeps the picture someone chose by hand for these words. Saved whole, like
  /// the figures, and never more than fits comfortably in a profile.
  Future<void> rememberPicture(String words, String picture) {
    final kept = {...profile.pictures}..remove(words);
    while (kept.length >= 300) {
      kept.remove(kept.keys.first);
    }
    return store.commit([
      EditDoc(_mine, {
        'pictures': {...kept, words: picture},
        'updatedAt': const ServerNow(),
      }),
    ]);
  }

  Future<void> markActivitySeen() => store.commit([
    EditDoc(_mine, {'seenActivity': const ServerNow(), 'updatedAt': const ServerNow()}),
  ]);
}

String _startsLower(String s) => s[0].toLowerCase() + s.substring(1);

/// The rules let no other picture through, so nobody can find out who looks at theirs.
bool _isGooglePhoto(String? url) =>
    url != null && RegExp(r'^https://[a-z0-9.-]+\.googleusercontent\.com/.{1,1000}$').hasMatch(url);

/// What an edit changed, in words, for the history on each expense.
List<String> describeChanges(Group g, Entry a, Entry b) {
  String who(Map<String, int> m) => m.length == 1
      ? g.nameOf(m.keys.first)
      : m.entries.map((e) => '${g.nameOf(e.key)} ${formatMoney(e.value, a.currency)}').join(', ');
  bool same(Map<String, int> x, Map<String, int> y) =>
      x.length == y.length && x.entries.every((e) => y[e.key] == e.value);

  final amountChanged = a.amount != b.amount || a.currency != b.currency;
  return [
    if (a.title != b.title) '${a.title} → ${b.title}',
    if (a.handed != b.handed || a.currency != b.currency)
      '${formatMoney(a.handed, a.currency)} → ${formatMoney(b.handed, b.currency)}',
    if (dayKey(a.date) != dayKey(b.date)) '${shortDay(a.date)} → ${shortDay(b.date)}',
    if (a.paid.keys.toSet().difference(b.paid.keys.toSet()).isNotEmpty ||
        a.paid.length != b.paid.length ||
        (!amountChanged && !same(a.paid, b.paid)))
      'Paid by ${who(a.paid)}, now ${who(b.paid)}',
    if (a.split.mode != b.split.mode ||
        a.owed.keys.toSet().difference(b.owed.keys.toSet()).isNotEmpty ||
        a.owed.length != b.owed.length ||
        (!amountChanged && !same(a.owed, b.owed)))
      'Split changed',
    if (a.pic != null && b.pic != null && a.pic != b.pic && a.category == b.category) 'Picture changed',
    if (a.category != b.category) '${Category.of(a.category).label} → ${Category.of(b.category).label}',
    if (a.terms != b.terms)
      switch ((a.terms, b.terms)) {
        (final was?, null) => 'No interest any more, was ${was.rateText}',
        (null, final now?) => 'Interest: ${_startsLower(now.agreed)}',
        (final was?, final now?) when was.freeUntil == now.freeUntil =>
          'Interest from ${was.rateText} to ${now.rateText}',
        (final was?, final now?) when was.rateText == now.rateText =>
          'Free until ${shortDay(now.freeUntil)}, was ${shortDay(was.freeUntil)}',
        (_, final now?) => 'Interest is now ${_startsLower(now.agreed)}',
        _ => '',
      },
    if (a.interest != b.interest)
      b.interest > 0 ? 'With ${formatMoney(b.interest, b.currency)} interest' : 'No interest in it any more',
    if (a.letGo != b.letGo)
      b.letGo > 0 ? '${formatMoney(b.letGo, b.currency)} interest waived' : 'Interest no longer waived',
    if (a.method != b.method && b.method != null) 'Now paid ${methodWords(b.method) ?? 'another way'}',
    if ((a.note ?? '') != (b.note ?? '')) 'Note updated',
    if (a.photoId != b.photoId) b.photoId == null ? 'Photo removed' : 'Photo added',
    if (a.rate != b.rate && !amountChanged) 'Exchange rate changed',
  ];
}

/// Interest from your own notes, once someone else can see it. They get a week
/// to hear about it, and shared bills have a lower limit.
Terms? publicTerms(Terms? t) {
  final shared = Terms.from(t?.toMap());
  final week = addDays(today(), 7);
  return shared == null || shared.freeUntil.isAfter(week) ? shared : shared.until(week);
}

/// One entry from your private record, as it looks once it is shared.
Entry publicEntry(
  Group g,
  Loan l, {
  required String mine,
  required String theirs,
  required bool givenByMe,
  double rate = 1,
  String? photoId,
  bool terms = true,

  /// Of a payment, the part that is for interest.
  int interest = 0,
}) {
  final (from, to) = givenByMe ? (mine, theirs) : (theirs, mine);
  final amount = l.amount - interest;
  final words = l.note?.trim() ?? '';
  final top = words.split('\n').first.trim();
  final title = top.length > 60 ? '${top.substring(0, 58).trimRight()}…' : top;
  final look = l.kind.isLoan ? lookAt(words) : null;
  final due = l.due;
  final note = [
    if (l.kind.isLoan ? words != title : words.isNotEmpty) words,
    if (due != null) 'Due ${due.day} ${monthNames[due.month - 1]} ${due.year}',
  ].join('\n');
  return Entry(
    id: '',
    groupId: g.id,
    kind: l.kind.isLoan ? EntryKind.expense : EntryKind.payment,
    title: !l.kind.isLoan
        ? 'Payment'
        : title.isEmpty
        ? 'Money lent'
        : title,
    amount: amount,
    currency: l.currency,
    rate: rate,
    date: l.date,
    paid: {from: amount},
    owed: {to: amount},
    interest: interest,
    category: look?.category ?? 'other',
    pic: look == null ? null : oneOf(look.pictures, l.id),
    split: l.kind.isLoan ? SplitSpec(mode: SplitMode.exact, values: {to: amount}) : const SplitSpec(),
    terms: terms && l.kind.isLoan ? publicTerms(l.terms) : null,
    note: note.isEmpty ? null : note,
    photoId: photoId,
    method: l.kind == LoanKind.forgiven ? 'writeOff' : null,
  );
}

/// A payment between two people in a group, or in and out of its pool.
Entry paymentEntry(
  Group g, {
  required String from,
  required String to,
  required int amount,
  required DateTime date,
  String method = 'cash',
  String? note,
  int interest = 0,
  int letGo = 0,
}) => Entry(
  id: '',
  groupId: g.id,
  kind: from == poolId
      ? EntryKind.poolOut
      : to == poolId
      ? EntryKind.poolIn
      : EntryKind.payment,
  title: 'Payment',
  amount: amount,
  currency: g.currency,
  date: date,
  paid: {from: amount},
  owed: {to: amount},
  method: method,
  interest: interest,
  letGo: letGo,
  note: note,
  category: 'other',
);
