import 'dart:typed_data';

import 'package:splitlr/core/balances.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/split.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/doc_store.dart';
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/data/photos.dart';
import 'package:splitlr/data/rates.dart';
import 'package:splitlr/data/transfer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

const guest = Me(uid: Me.guestUid, name: 'Me', guest: true);

Future<LocalStore> open() async => LocalStore(await newDatabaseFactoryMemory().openDatabase('t.db'));

Future<Group> groupOf(DocStore s, String id) async => Group.from((await s.read('groups/$id'))!);

Future<List<Entry>> entriesOf(DocStore s, String gid) async => [
  for (final d in await s.readAll('groups/$gid/entries')) Entry.from(gid, d),
];

Entry dinner(Group g, int amount, {String? id, String title = 'Dinner', String? payer}) {
  final ids = g.active.map((m) => m.id).toList();
  final spec = SplitSpec.equally(ids);
  return Entry(
    id: id ?? '',
    groupId: g.id,
    kind: EntryKind.expense,
    title: title,
    amount: amount,
    currency: g.currency,
    date: parseDay('2026-12-20'),
    paid: {payer ?? g.memberOf(guest.uid)!.id: amount},
    owed: computeSplit(amount, g.currency, spec).owed,
    split: spec,
    category: 'food',
  );
}

void main() {
  late LocalStore store;
  late Ledger ledger;
  setUp(() async {
    store = await open();
    ledger = Ledger(store, guest);
  });

  test('adding to a group counts as using it, unless a repeating bill added itself', () {
    final made = DateTime(2026, 12);
    Group flat({DateTime? changed}) => Group(
      id: 'g',
      name: 'Flat',
      kind: GroupKind.home,
      currency: 'INR',
      uids: const ['local'],
      members: const {},
      createdAt: made,
      updatedAt: changed,
    );
    Entry entry(String id, {int? day, String? repeat}) => Entry(
      id: id,
      groupId: 'g',
      kind: EntryKind.expense,
      title: 'Rent',
      amount: 100,
      currency: 'INR',
      date: made,
      paid: const {},
      owed: const {},
      recurringId: repeat,
      updatedAt: day == null ? null : DateTime(2026, 12, day),
    );
    // Saving a UPI ID or a new cover changes the group, but nobody used it.
    final g = flat(changed: DateTime(2026, 12, 20));
    expect(lastUse(g, const []), made);
    expect(lastUse(g, [entry('a', day: 5), entry('b', day: 3)]), DateTime(2026, 12, 5));
    // The first of a repeating bill was typed in. The later ones weren't.
    expect(
      lastUse(g, [entry('c', day: 4, repeat: 'r'), entry('r_20261209', day: 9, repeat: 'r')]),
      DateTime(2026, 12, 4),
    );
    // Not saved on the server yet, so it's the latest thing there is.
    expect(lastUse(g, [entry('d')]).isAfter(DateTime(2099)), isTrue);
  });

  test('field edits reach into nested maps and lists', () {
    final now = DateTime(2026);
    final before = <String, Object?>{
      'members': {
        'a': {'name': 'A', 'left': false},
      },
      'uids': ['x'],
      'gone': 1,
    };
    final after = applyEdit(before, {
      'members.a.left': true,
      'members.b': {'name': 'B'},
      'uids': const ArrayAdd(['x', 'y']),
      'gone': const RemoveField(),
      'at': const ServerNow(),
    }, now);
    expect(after, {
      'members': {
        'a': {'name': 'A', 'left': true},
        'b': {'name': 'B'},
      },
      'uids': ['x', 'y'],
      'at': now,
    });
    expect((before['members'] as Map)['a'], {'name': 'A', 'left': false}); // original untouched
    expect(
      applyEdit(after, {
        'uids': const ArrayRemove(['x']),
      }, now)['uids'],
      ['y'],
    );
  });

  test('a write that fails half way changes nothing', () async {
    await expectLater(
      store.commit([
        const SetDoc('a/1', {'v': 1}),
        const EditDoc('a/missing', {'v': 2}),
      ]),
      throwsA(isA<StoreProblem>()),
    );
    expect(await store.read('a/1'), isNull);
  });

  test('watchers see changes, and dates and photos survive storage', () async {
    final seen = <int>[];
    final sub = store.watch('a').listen((d) => seen.add(d.length));
    await store.commit([
      SetDoc('a/1', {
        'at': const ServerNow(),
        'bytes': Uint8List.fromList([1, 2, 3]),
        'list': const [1, 'b'],
      }),
    ]);
    await store.commit([const SetDoc('a/2', {}), const SetDoc('b/1', {})]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(seen.first, 0);
    expect(seen.last, 2);
    final d = (await store.read('a/1'))!.data;
    expect(d['at'], isA<DateTime>());
    expect(d['bytes'], [1, 2, 3]);
    await sub.cancel();
  });

  group('groups and expenses', () {
    late Group g;
    setUp(() async {
      final ravi = await ledger.addPerson('Ravi');
      final gid = await ledger.createGroup(
        name: 'Goa',
        kind: GroupKind.trip,
        currency: 'INR',
        members: [
          NewMember('Ravi', person: ravi),
          const NewMember('Priya'),
        ],
      );
      g = await groupOf(store, gid);
    });

    test('add, edit, delete and restore, each with a history line', () async {
      final id = await ledger.saveEntry(g, dinner(g, 90000));
      var e = (await entriesOf(store, g.id)).single;
      expect(e.amount, 90000);
      expect(e.owed.values, [30000, 30000, 30000]);

      await ledger.saveEntry(g, dinner(g, 120000, title: 'Dinner at Thalassa'), before: e);
      e = (await entriesOf(store, g.id)).single;
      expect((e.id, e.amount, e.title), (id, 120000, 'Dinner at Thalassa'));
      expect(e.createdBy, 'Me');

      await ledger.setEntryDeleted(g, e, true);
      expect((await entriesOf(store, g.id)).single.deleted, isTrue);
      await ledger.setEntryDeleted(g, e, false);
      expect((await entriesOf(store, g.id)).single.deleted, isFalse);

      final acts = [for (final d in await store.readAll('groups/${g.id}/activity')) Activity.from(g.id, d)];
      expect(acts.map((a) => a.type).toSet(), {'created', 'added', 'edited', 'deleted', 'restored'});
      expect(acts.firstWhere((a) => a.type == 'edited').changes, ['Dinner → Dinner at Thalassa', '₹900 → ₹1,200']);
    });

    test('saving without changes adds no history', () async {
      await ledger.saveEntry(g, dinner(g, 90000));
      final e = (await entriesOf(store, g.id)).single;
      await ledger.saveEntry(g, dinner(g, 90000), before: e);
      expect((await store.readAll('groups/${g.id}/activity')).length, 2);
    });

    test('paying someone back clears the balance', () async {
      await ledger.saveEntry(g, dinner(g, 90000));
      final me = g.memberOf(guest.uid)!.id;
      final ravi = g.members.values.firstWhere((m) => m.name == 'Ravi').id;
      await ledger.recordPayment(g, from: ravi, to: me, amount: 30000, date: today(), method: 'upi');
      final net = netBalances((await entriesOf(store, g.id)).map((e) => e.line), 'INR');
      expect(net[ravi], 0);
      expect(net[me], 30000);
    });

    test('a rent bill adds itself for each month missed, once', () async {
      await ledger.saveEntry(
        g,
        dinner(g, 90000, title: 'Rent').copyWith(date: parseDay('2026-08-31')),
        repeat: Repeat.monthly,
      );
      Future<List<Recurring>> bills() async => [
        for (final d in await store.readAll('groups/${g.id}/recurring')) Recurring.from(d)!,
      ];
      final stale = await bills();
      expect(await ledger.addDueBills(g.id, stale, on: parseDay('2026-12-05')), 3);
      // A second phone still holding the old list must not add them again.
      expect(await ledger.addDueBills(g.id, stale, on: parseDay('2026-12-05')), 0);
      expect(await ledger.addDueBills(g.id, await bills(), on: parseDay('2026-12-05')), 0);
      final days = (await entriesOf(store, g.id)).map((e) => dayKey(e.date)).toList()..sort();
      expect(days, ['2026-08-31', '2026-09-30', '2026-10-31', '2026-11-30']);
      await ledger.stopRepeating(g.id, stale.single.id);
      expect(await ledger.addDueBills(g.id, await bills(), on: parseDay('2027-12-05')), 0);
    });

    test('each repeat is free for as long as the first one was', () async {
      final free = UsualTerms(freeDays: 10, rate: 2);
      await ledger.saveEntry(g, dinner(g, 90000).withTerms(free.startingOn(today())), repeat: Repeat.weekly);
      final rules = [for (final d in await store.readAll('groups/${g.id}/recurring')) ?Recurring.from(d)];
      final day = addDays(today(), 7);
      expect(await ledger.addDueBills(g.id, rules, on: day), 1);
      final all = await entriesOf(store, g.id);
      expect(all.map((e) => dayKey(e.terms!.freeUntil)).toSet(), {
        dayKey(addDays(today(), 10)),
        dayKey(addDays(day, 10)),
      });
      // One that is added late can't have been paid before.
      final late = [for (final d in await store.readAll('groups/${g.id}/recurring')) ?Recurring.from(d)];
      await ledger.addDueBills(g.id, late, on: addDays(day, 12));
      final last = (await entriesOf(store, g.id)).reduce((a, b) => a.date.isAfter(b.date) ? a : b);
      expect(dayKey(last.terms!.freeUntil), dayKey(addDays(day, 22)));
    });

    test('an edit leaves alone what someone else changed in the meantime', () async {
      final id = await ledger.saveEntry(g, dinner(g, 90000).withTerms(UsualTerms(rate: 2).startingOn(today())));
      final seen = (await entriesOf(store, g.id)).single;
      // Someone lets the interest go, writes a note and deletes it.
      await ledger.saveEntry(g, seen.withTerms(null), before: seen);
      await ledger.setEntryDeleted(g, seen, true);
      // Then a new name arrives from a phone that was offline all along.
      final renamed = Entry.from(g.id, Doc(id, {...seen.toMap(), 'title': 'Dinner by the sea'}));
      await ledger.saveEntry(g, renamed, before: seen);
      final now = (await entriesOf(store, g.id)).single;
      expect((now.title, now.terms, now.deleted), ('Dinner by the sea', null, true));
      expect(now.amount, 90000);
    });

    test('interest for a whole group reaches the bills nobody has paid yet', () async {
      await ledger.saveEntry(g, dinner(g, 90000));
      Future<GroupBook> book() async =>
          GroupBook(Group.from((await store.read('groups/${g.id}'))!), await entriesOf(store, g.id), guest.uid);
      final plain = (await book()).unpaid;
      expect(plain, hasLength(1));
      await ledger.setUsualTerms(g, const UsualTerms(freeDays: 14, rate: 2), also: plain);
      final after = await book();
      expect(after.group.usualTerms, const UsualTerms(freeDays: 14, rate: 2));
      expect(after.entries.single.terms, Terms(freeUntil: addDays(today(), 14), rate: 2));
      final said = [for (final d in await store.readAll('groups/${g.id}/activity')) Activity.from(g.id, d)];
      expect(
        said.singleWhere((a) => a.type == 'interest').changes.first,
        'Free for 2 weeks, then 2% a month, for new bills',
      );
      await ledger.setUsualTerms(after.group, null, also: after.entries);
      expect((await book()).entries.single.terms, isNull);
      expect((await book()).group.usualTerms, isNull);
    });

    test('what changed about interest is in the history, in words', () {
      final e = dinner(g, 90000), t = Terms(freeUntil: addDays(today(), 20), rate: 2);
      final day = shortDay(t.freeUntil), later = addDays(today(), 40);
      List<String> said(Terms? a, Terms? b) => describeChanges(g, e.withTerms(a), e.withTerms(b));
      expect(said(null, t), ['Interest: free until $day, then 2% a month']);
      expect(said(t, null), ['No interest any more, was 2% a month']);
      expect(said(t, Terms(freeUntil: t.freeUntil, rate: 1)), ['Interest from 2% a month to 1% a month']);
      expect(said(t, t.until(later)), ['Free until ${shortDay(later)}, was $day']);
      expect(said(t, Terms(freeUntil: later, rate: 1)), [
        'Interest is now free until ${shortDay(later)}, then 1% a month',
      ]);
      expect(said(t, t), isEmpty);
    });

    test('removing someone keeps their name on old expenses', () async {
      await ledger.saveEntry(g, dinner(g, 90000));
      final priya = g.members.values.firstWhere((m) => m.name == 'Priya');
      await ledger.removeMember(g, priya);
      final after = await groupOf(store, g.id);
      expect(after.active.map((m) => m.name), isNot(contains('Priya')));
      expect(after.nameOf(priya.id), 'Priya');
    });

    test('the space shared with one friend is reused', () async {
      final kiran = await ledger.addPerson('Kiran');
      final a = await ledger.directWith(kiran, [g]);
      final b = await ledger.directWith(kiran, [g, await groupOf(store, a)]);
      expect(b, a);
    });
  });

  group('private debts', () {
    Future<List<Loan>> loans() async => [for (final d in await store.readAll('users/local/loans')) Loan.from(d)];

    test('are only ever written under your own account', () async {
      final ravi = await ledger.addPerson('Ravi');
      await ledger.saveLoan(
        Loan(
          id: '',
          personId: ravi.id,
          kind: LoanKind.lent,
          amount: 50000,
          currency: 'INR',
          date: today(),
          due: addDays(today(), 10),
          note: 'Cash',
        ),
      );
      final all = await store.everything();
      expect(all.keys.where((k) => !k.startsWith('users/local/')), isEmpty);
      final l = (await loans()).single;
      expect((l.amount, l.note, l.due), (50000, 'Cash', addDays(today(), 10)));
    });

    test('become a normal expense only when you choose to share', () async {
      final ravi = await ledger.addPerson('Ravi');
      await ledger.saveLoan(
        Loan(id: '', personId: ravi.id, kind: LoanKind.lent, amount: 50000, currency: 'INR', date: today()),
      );
      final g = await groupOf(store, await ledger.directWith(ravi, const []));
      await ledger.shareLoan(person: ravi, group: g, balance: 50000, currency: 'INR', note: 'Bike repair');
      expect(summariseLoans((await loans()).map((l) => l.event), 'INR').balance, 0);
      final net = netBalances((await entriesOf(store, g.id)).map((e) => e.line), 'INR');
      expect(net[g.memberOf(guest.uid)!.id], 50000);
    });
  });

  group('moving data', () {
    Future<void> fill() async {
      await ledger.ensureProfile();
      final ravi = await ledger.addPerson('Ravi');
      final gid = await ledger.createGroup(
        name: 'Goa',
        kind: GroupKind.trip,
        currency: 'INR',
        members: [NewMember('Ravi', person: ravi)],
      );
      final g = await groupOf(store, gid);
      await ledger.saveEntry(g, dinner(g, 90000).copyWith(photoId: 'p1'));
      await store.commit([
        SetDoc('groups/$gid/photos/p1', {
          'bytes': Uint8List.fromList([9]),
        }),
      ]);
      await ledger.saveLoan(
        Loan(id: 'L', personId: ravi.id, kind: LoanKind.lent, amount: 5, currency: 'INR', date: today(), note: 'local'),
      );
    }

    test('signing in carries everything over, and twice is harmless', () async {
      await fill();
      final account = await open();
      for (var i = 0; i < 2; i++) {
        await moveToAccount(await store.everything(), account, 'uid-1');
      }
      final all = await account.everything();
      expect(all.length, (await store.everything()).length);
      expect(all.keys.any((k) => k.contains('local')), isFalse);
      final gid = all.keys.firstWhere((k) => k.startsWith('groups/')).split('/')[1];
      final g = await groupOf(account, gid);
      expect(g.uids, ['uid-1']);
      expect(g.memberOf('uid-1')?.name, 'Me');
      final ravi = g.members.values.firstWhere((m) => m.name == 'Ravi');
      expect(ravi.contactFor('uid-1'), isNotNull);
      expect(all['users/uid-1/loans/L']!['note'], 'local'); // text is left alone
    });

    test('a backup file restores into an empty app', () async {
      await fill();
      final gid = (await store.readAll('groups')).single.id;
      final file = (await makeBackup(store, guest, [await groupOf(store, gid)])).encode();

      final fresh = await open();
      final b = Backup.decode(file);
      final r = await restoreBackup(b, fresh, guest, const []);
      expect(r.groups, 1);
      final back = await fresh.everything();
      expect(back['users/local/loans/L']!['amount'], 5);
      final copy = (await fresh.readAll('groups')).single.id;
      expect(back['groups/$copy/photos/p1']!['bytes'], [9]);
      expect((await entriesOf(fresh, copy)).single.amount, 90000);

      // Restoring again, or over newer data, changes nothing.
      await fresh.commit([
        EditDoc('users/local/loans/L', {'amount': 7, 'updatedAt': const ServerNow()}),
      ]);
      final again = await restoreBackup(b, fresh, guest, [await groupOf(fresh, copy)]);
      expect((again.groups, again.records), (0, 0));
      expect((await fresh.read('users/local/loans/L'))!.data['amount'], 7);
    });

    test('a backup also brings back your UPI ID and budgets, unless you have new ones', () async {
      await fill();
      await ledger.editProfile(upiId: 'me@bank');
      await ledger.setBudget('food', 500000);
      final b = await makeBackup(store, guest, const []);
      Future<Profile> restored([Future<void> Function(Ledger)? first]) async {
        final fresh = await open();
        final mine = Ledger(fresh, guest);
        await mine.ensureProfile();
        await first?.call(mine);
        await restoreBackup(b, fresh, guest, const []);
        return Profile.from((await fresh.read('users/local'))!.data);
      }

      final empty = await restored();
      expect(empty.upiId, 'me@bank');
      expect(empty.budgets, {'food': 500000});
      final used = await restored((l) => l.editProfile(upiId: 'me@newbank'));
      expect(used.upiId, 'me@newbank');
      expect(used.budgets, {'food': 500000});
    });

    test('other files are refused', () {
      // The app was called Barabar at first, and those files must still open.
      final early = Backup(uid: 'u', made: DateTime(2026, 12, 1), docs: const {}).encode();
      expect(early, contains('"app":"splitlr"'));
      expect(Backup.decode(early.replaceFirst('"app":"splitlr"', '"app":"barabar"')).uid, 'u');
      expect(() => Backup.decode('{"a":1}'), throwsA(isA<StoreProblem>()));
      expect(() => Backup.decode('not json'), throwsA(isA<StoreProblem>()));
    });
  });

  group('where to pay someone', () {
    late Ledger me;
    setUp(
      () => me = Ledger(
        store,
        guest,
        profile: const Profile(name: 'Me', upiId: 'me@bank'),
      ),
    );

    test('a friend who has joined is the only one who can say', () async {
      final kiran = await me.addPerson('Kiran', upiId: 'kiran@bank');
      final gid = await me.createGroup(
        name: 'Flat',
        kind: GroupKind.home,
        currency: 'INR',
        members: [
          NewMember('Kiran', person: kiran),
          const NewMember('Ravi'),
        ],
      );
      Future<Member> who(String name) async =>
          (await groupOf(store, gid)).members.values.firstWhere((m) => m.name == name);
      expect((await who('Me')).upiId, 'me@bank');
      expect((await who('Kiran')).upiId, 'kiran@bank');

      // Ravi is only a name so far, so anyone can fill it in for the group.
      await me.setUpiFor(await groupOf(store, gid), await who('Ravi'), 'ravi@bank');
      final ravi = await who('Ravi');
      expect(ravi.upiId, 'ravi@bank');

      // Once Ravi joins, what others typed no longer counts.
      await store.commit([
        EditDoc('groups/$gid', {
          'members.${ravi.id}.uid': 'ravi-1',
          'uids': const ArrayAdd(['ravi-1']),
        }),
      ]);
      expect((await who('Ravi')).upiId, isNull);
      final g = await groupOf(store, gid);
      await me.setUpiFor(g, await who('Ravi'), 'ravi@other');
      expect((await who('Ravi')).upiId, isNull);
      final mine = [for (final d in await store.readAll('users/local/people')) Person.from(d)];
      expect(contactOf(await who('Ravi'), mine, 'local')?.upiId, 'ravi@other');

      await store.commit([
        EditDoc('groups/$gid', {'upi.ravi-1': 'ravi@real'}),
      ]);
      expect((await who('Ravi')).upiId, 'ravi@real');
    });

    test('yours moves to your account, and goes when you leave', () async {
      final gid = await me.createGroup(name: 'Flat', kind: GroupKind.home, currency: 'INR');
      final account = await open();
      await moveToAccount(await store.everything(), account, 'uid-1');
      expect((await account.read('groups/$gid'))!.data['upi'], {'uid-1': 'me@bank'});

      final there = Ledger(account, const Me(uid: 'uid-1', name: 'Me'));
      final g = await groupOf(account, gid);
      await there.removeMember(g, g.memberOf('uid-1')!);
      expect((await account.read('groups/$gid'))!.data['upi'], isEmpty);
    });
  });

  test('photos are shrunk to fit and can be read back', () async {
    final noisy = img.Image(width: 3000, height: 2200);
    for (final p in noisy) {
      p.setRgb((p.x * 7 + p.y * 13) % 255, (p.x * p.y) % 255, (p.x ^ p.y) % 255);
    }
    final photos = DocPhotoStore(store);
    final id = await photos.save('users/local', img.encodeJpg(noisy, quality: 95));
    final back = await DocPhotoStore(store).load('users/local', id);
    expect(back!.length, lessThanOrEqualTo(700 * 1024));
    expect(img.decodeJpg(back)!.width, lessThanOrEqualTo(1600));
    expect(() => photos.save('users/local', Uint8List.fromList([1, 2, 3])), throwsA(isA<StoreProblem>()));
  });

  test('exchange rates are remembered for when there is no signal', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var calls = 0;
    var online = true;
    final rates = Rates(
      prefs,
      client: MockClient((req) async {
        calls++;
        if (!online) throw http.ClientException('offline');
        expect(req.url.queryParameters['base'], 'USD');
        return http.Response('[{"date":"2026-12-22","base":"USD","quote":"INR","rate":92.5}]', 200);
      }),
    );
    expect(await rates.rate('USD', 'INR'), 92.5);
    expect(await rates.rate('USD', 'INR'), 92.5);
    expect(calls, 1);
    online = false;
    expect(await rates.rate('USD', 'INR', day: parseDay('2026-01-05')), 92.5);
    expect(await rates.rate('INR', 'USD'), closeTo(1 / 92.5, 1e-9));
    expect(await rates.rate('EUR', 'INR'), isNull);
    expect(await rates.rate('INR', 'INR'), 1);
  });
}
