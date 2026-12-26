import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/balances.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/split.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/doc_store.dart';
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

const asha = Me(uid: 'asha', name: 'Asha');
const ravi = Me(uid: 'ravi', name: 'Ravi K', photoUrl: 'https://x/r.png');
const priya = Me(uid: 'priya', name: 'Priya');

void main() {
  // Everyone shares one store here. What each person is allowed to do is
  // checked against the real rules in tool/rules.test.js.
  late LocalStore store;
  late Ledger ashas, ravis, priyas;
  late List<String> told, asked;

  setUp(() async {
    store = LocalStore(await newDatabaseFactoryMemory().openDatabase('t.db'));
    told = [];
    asked = [];
    ashas = Ledger(store, asha, onActivity: (g, _) => told.add(g));
    ravis = Ledger(store, ravi);
    priyas = Ledger(store, priya, onAsk: (g) => asked.add(g));
  });

  Future<Group> load(String id) => ashas.loadGroup(id);
  Future<Group> goa() async => load(
    await ashas.createGroup(
      name: 'Goa trip',
      kind: GroupKind.trip,
      currency: 'INR',
      members: const [NewMember('Ravi'), NewMember('Priya')],
    ),
  );
  String idOf(Group g, String name) => g.members.values.singleWhere((m) => m.name == name).id;
  Future<Entry> lunch(Group g) async {
    final a = idOf(g, 'Asha'), r = idOf(g, 'Ravi');
    final e = Entry(
      id: 'lunch',
      groupId: g.id,
      kind: EntryKind.expense,
      title: 'Lunch',
      amount: 60000,
      currency: 'INR',
      date: parseDay('2026-12-20'),
      paid: {a: 60000},
      owed: {a: 30000, r: 30000},
      split: SplitSpec.equally([a, r]),
    );
    await ashas.saveEntry(g, e);
    return e;
  }

  group('invite links', () {
    test('let someone take over the name you gave them, balance and all', () async {
      var g = await goa();
      final seat = idOf(g, 'Ravi');
      await lunch(g);
      final token = await ashas.inviteToken(g);
      expect(token.length, 24);
      expect(await ashas.inviteToken(g), token); // Same link next time.

      final seen = await ravis.openInvite(g.id, token);
      await ravis.takeSeat(seen, token, as: seat);
      g = await load(g.id);
      expect(g.members[seat]!.uid, 'ravi');
      expect(g.members[seat]!.name, 'Ravi K');
      expect(g.uids, ['asha', 'ravi']);
      expect(g.members.length, 3);
      final entries = [for (final d in await store.readAll('groups/${g.id}/entries')) Entry.from(g.id, d)];
      expect(netBalances(entries.map((e) => e.line), 'INR')[seat], -30000);
    });

    test('add someone new when no name is theirs', () async {
      final g = await goa();
      final token = await ashas.inviteToken(g);
      await ravis.takeSeat(await ravis.openInvite(g.id, token), token);
      expect((await load(g.id)).members.length, 4);
    });

    test('change when someone is removed, so the old one is no use', () async {
      var g = await goa();
      final token = await ashas.inviteToken(g);
      await ravis.takeSeat(await ravis.openInvite(g.id, token), token, as: idOf(g, 'Ravi'));
      g = await load(g.id);
      await ashas.removeMember(g, g.memberOf('ravi')!);
      g = await load(g.id);
      expect(g.uids, ['asha']);
      expect(g.members.values.singleWhere((m) => m.name == 'Ravi K').left, isTrue);
      expect(await ashas.inviteToken(g), isNot(token));
    });

    test('stop working once the group is deleted', () async {
      final g = await goa();
      final token = await ashas.inviteToken(g);
      await ashas.setGroupDeleted(g, true);
      expect(ravis.openInvite(g.id, token), throwsA(isA<StoreProblem>()));
    });
  });

  group('the space for two', () {
    test('opens to a friend once they take over their name in another group', () async {
      SharedPreferences.setMockInitialValues({});
      final app = ProviderContainer(
        overrides: [
          prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
          meProvider.overrideWithValue(asha),
          storeProvider.overrideWithValue(store),
          ledgerProvider.overrideWithValue(ashas),
        ],
      );
      addTearDown(app.dispose);
      app.listen(linkPeopleProvider, (_, _) {});

      // Both are only names to begin with, and share a space and a trip with Asha.
      final r = await ashas.addPerson('Ravi'), p = await ashas.addPerson('Priya');
      final withRavi = await ashas.directWith(r, const []), withPriya = await ashas.directWith(p, const []);
      final trip = await ashas.createGroup(
        name: 'Goa trip',
        kind: GroupKind.trip,
        currency: 'INR',
        members: [
          NewMember('Ravi', person: r),
          NewMember('Priya', person: p),
        ],
      );
      Future<void> settled() async {
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      }

      await settled();
      expect((await load(withRavi)).uids, ['asha']);
      told.clear();

      final g = await load(trip), token = await ashas.inviteToken(g);
      await ravis.takeSeat(await ravis.openInvite(trip, token), token, as: idOf(g, 'Ravi'));
      await settled();
      var two = await load(withRavi);
      expect(two.uids, ['asha', 'ravi']);
      expect(two.memberOf('ravi')!.name, 'Ravi');
      expect(two.memberOf('ravi')!.photoUrl, 'https://x/r.png');
      expect((await load(withPriya)).uids, ['asha'], reason: 'she has not joined anything');
      expect(told, isEmpty, reason: 'there is no news in it');

      // Taking him out again stays that way.
      await ashas.removeMember(two, two.memberOf('ravi')!);
      await ashas.renameGroup(await load(trip), 'Goa');
      await settled();
      two = await load(withRavi);
      expect(two.uids, ['asha']);
    });

    test('has the friend in it before anything is shown there', () async {
      final r = await ashas.addPerson('Ravi');
      final two = await load(await ashas.directWith(r, const []));
      expect(await ashas.withFriendIn(r, two), same(two), reason: 'no account to let in yet');
      await ashas.editPerson(r, uid: 'ravi');
      final known = Person.from((await store.read('users/asha/people/${r.id}'))!);
      expect((await ashas.withFriendIn(known, two)).uids, ['asha', 'ravi']);
    });
  });

  group('group IDs', () {
    test('lead to a request that someone in the group approves', () async {
      var g = await goa();
      final code = await ashas.groupCode(g);
      expect(code, matches(RegExp(r'^[A-Z0-9]{6}$')));
      expect(await ashas.groupCode(await load(g.id)), code);

      final found = await priyas.findGroup(code);
      expect(found, (gid: g.id, name: 'Goa trip'));
      await priyas.askToJoin(found!.gid);
      expect(asked, [g.id]);
      expect((await load(g.id)).uids, ['asha']); // Nothing until it's approved.

      final r = JoinRequest.from((await store.readAll('groups/${g.id}/requests')).single);
      expect((r.uid, r.name), ('priya', 'Priya'));
      await ashas.acceptRequest(await load(g.id), r, as: idOf(g, 'Priya'));
      g = await load(g.id);
      expect(g.uids, ['asha', 'priya']);
      expect(g.members.length, 3);
      expect(await store.readAll('groups/${g.id}/requests'), isEmpty);
    });

    test('can be turned down, or taken back', () async {
      final g = await goa();
      await priyas.askToJoin(g.id);
      await ashas.declineRequest(g, JoinRequest.from((await store.readAll('groups/${g.id}/requests')).single));
      expect((await load(g.id)).uids, ['asha']);
      await priyas.askToJoin(g.id);
      await priyas.stopAsking(g.id);
      expect(await store.readAll('groups/${g.id}/requests'), isEmpty);
    });

    test('follow a rename and close with the group', () async {
      var g = await goa();
      final code = await ashas.groupCode(g);
      g = await load(g.id);
      await ashas.renameGroup(g, 'Goa 2026');
      expect((await priyas.findGroup(code))!.name, 'Goa 2026');
      await ashas.setGroupDeleted(g, true);
      expect(await priyas.findGroup(code), isNull);
      await ashas.setGroupDeleted(g, false);
      expect(await priyas.findGroup(code), isNotNull);
      expect(await priyas.findGroup('ZZZZZZ'), isNull);
    });
  });

  test('changes in a group are passed on, private debts are not', () async {
    final g = await goa();
    told.clear();
    await lunch(g);
    expect(told, [g.id]);
    told.clear();
    final p = await ashas.addPerson('Ravi');
    await ashas.saveLoan(
      Loan(id: '', personId: p.id, kind: LoanKind.lent, amount: 5000, currency: 'INR', date: today()),
      isNew: true,
    );
    expect(told, isEmpty);
  });

  test('a Splitwise group comes in with the same balances', () async {
    final gid = await ashas.importGroup(
      name: 'Flat 302',
      kind: GroupKind.home,
      currency: 'INR',
      members: const [NewMember('Ravi')],
      memberIds: ['a', 'r'],
      source: 'Splitwise',
      entries: (gid) => [
        for (var i = 0; i < 130; i++)
          Entry(
            id: 'e$i',
            groupId: gid,
            kind: EntryKind.expense,
            title: 'Milk $i',
            amount: 100,
            currency: 'INR',
            date: parseDay('2026-10-01'),
            paid: const {'a': 100},
            owed: const {'a': 50, 'r': 50},
          ),
      ],
    );
    final g = await load(gid);
    expect(g.members.keys, ['a', 'r']);
    final entries = [for (final d in await store.readAll('groups/$gid/entries')) Entry.from(gid, d)];
    expect(entries.length, 130);
    expect(netBalances(entries.map((e) => e.line), 'INR'), {'a': 6500, 'r': -6500});
    final feed = [for (final d in await store.readAll('groups/$gid/activity')) Activity.from(gid, d)];
    expect(feed.where((a) => a.type == 'added'), isEmpty); // One line, not 130.
    expect(feed.where((a) => a.type == 'imported').single.title, '130 bills from Splitwise');
  });

  test('spending counts your share only, in your own currency', () async {
    final g = await goa();
    await lunch(g);
    final entries = [for (final d in await store.readAll('groups/${g.id}/entries')) Entry.from(g.id, d)];
    final book = GroupBook(g, entries, 'asha');
    final lines = buildSpending(
      [book],
      [
        Spend(id: 's', title: 'Taxi', amount: 1000, currency: 'AED', date: parseDay('2026-12-21')),
        Spend(id: 'x', title: 'Unknown', amount: 1000, currency: 'KES', date: parseDay('2026-12-21')),
      ],
      'INR',
      (from) => switch (from) {
        'INR' => 1,
        'AED' => 24.5,
        _ => null,
      },
    );
    expect(lines.map((l) => (l.title, l.amount)), [('Taxi', 24500), ('Lunch', 30000)]);
  });
}
