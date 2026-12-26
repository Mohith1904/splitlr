import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart' hide Finder;
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/remind.dart';
import 'package:splitlr/core/split.dart';
import 'package:splitlr/data/books.dart' show Friend;
import 'package:splitlr/data/doc_store.dart' show ArrayAdd, EditDoc;
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/services/contacts.dart';
import 'package:splitlr/ui/contact_list.dart';
import 'package:splitlr/ui/face_row.dart';
import 'package:splitlr/ui/groups.dart';
import 'package:splitlr/ui/people_picker.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// Picking people from the phone's own contact list.
const ravi = Person(id: 'r', name: 'Ravi Kumar', phone: '98765 43210');
const priya = Person(id: 'p', name: 'Priya');

PhoneContact contact(String name, [String? phone]) => PhoneContact(name, phone: phone);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('splitlr/contacts');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('someone from the phone', () {
    test('is known by their number, however it is written', () {
      for (final n in ['9876543210', '+91 98765-43210', '098765 43210', '0091 98765 43210', '(98765) 43210']) {
        final p = fromContact(contact('Ravi Office', n), const [priya, ravi]);
        expect(p.person, same(ravi), reason: n);
        expect(p.name, 'Ravi Kumar');
      }
      expect(samePhone('9876543210', '9876543211'), isFalse);
      expect(samePhone('43210', '98765 43210'), isFalse);
      // Singapore and Dubai have shorter ones.
      expect(samePhone('+65 9123 4567', '9123 4567'), isTrue);
      expect(samePhone('050 123 4567', '+971 50 123 4567'), isTrue);
      expect(samePhone('9123 4567', '9123 4568'), isFalse);
      expect(samePhone(null, null), isFalse);
      expect(samePhone('', '+'), isFalse);
    });

    test('is known by their name when a number is missing, and brings theirs', () {
      final p = fromContact(contact('priya', '91234 56789'), const [ravi, priya]);
      expect(p.person, same(priya));
      expect(p.name, 'Priya');
      expect(p.phone, '91234 56789');
      // The other way round, there is nothing to bring.
      final r = fromContact(contact('Ravi Kumar'), const [priya, ravi]);
      expect(r.person, same(ravi));
      expect(r.phone, isNull);
    });

    test('is somebody new when only the name is the same, or part of it', () {
      final other = fromContact(contact('Ravi Kumar', '90000 00000'), const [ravi]);
      expect((other.person, other.name, other.phone), (null, 'Ravi Kumar', '90000 00000'));
      final part = fromContact(contact('Ravi', '90000 00000'), const [Person(id: 'r', name: 'Ravi Kumar')]);
      expect(part.person, isNull);
    });

    test('is the friend with that name from a group', () {
      final zoya = Friend(key: 'u-zoya', name: 'Zoya Khan', uid: 'zoya');
      final p = fromContact(contact('zoya khan', '90000 00000'), const [ravi], const [], [zoya]);
      expect((p.name, p.person, p.uid, p.phone), ('Zoya Khan', null, 'zoya', '90000 00000'));
      // Somebody else with that name, and one of your own people.
      expect(fromContact(contact('Zoya Khan', '91111 11111'), const [], [p], [zoya]).uid, isNull);
      const own = Person(id: 'z', name: 'Zoya Khan');
      expect(fromContact(contact('Zoya Khan', '90000 00000'), const [own], const [], [zoya]).person, same(own));
    });

    test('is the one with that name when a family shares a number', () {
      const mom = Person(id: 'm', name: 'Mom', phone: '022 2345 6789');
      const dad = Person(id: 'd', name: 'Dad', phone: '022 2345 6789');
      expect(fromContact(contact('Dad', '+91 22 2345 6789'), const [mom, dad]).person, same(dad));
      expect(fromContact(contact('Home', '+91 22 2345 6789'), const [mom, dad]).person, same(mom));
    });

    test('is never called by a number, which a group would see', () {
      for (final n in [
        '+91 98765 43210',
        '\u202A+91 98765 43210\u202C',
        '९८७६५ ४३२१०',
        '9123 4567',
        '022-2345-6789',
        '',
      ]) {
        final p = fromContact(contact(n, '9876543210'), const []);
        expect((p.name, p.phone), ('Someone', '9876543210'), reason: n);
      }
      for (final n in [
        'Ravi (98765 43210)',
        'Ravi, 98765/43210',
        'Ravi ९८७६५–४३२१०',
        '\u202A+91 98765 43210\u202C Ravi',
        'Ravi 2345 6789',
        'Ravi 234-5678',
      ]) {
        expect(fromContact(contact(n, '98765 43210'), const []).name, 'Ravi');
      }
      for (final n in ['Ravi 2', 'Ravi Flat 402', 'Ravi 2019', '24x7 Plumber', 'रवि', '❤️']) {
        expect(fromContact(contact(n, '9876543210'), const []).name, n);
      }
    });

    test('is counted once, but two people can have one name', () {
      final one = fromContact(contact('Ravi', '98765 43210'), const []);
      expect(one.same(fromContact(contact('Ravi K', '+91 98765 43210'), const [])), isTrue);
      expect(one.same(fromContact(contact('Ravi', '90000 00000'), const [])), isFalse);
      expect(one.same(const Picked('ravi')), isTrue);
    });
  });

  group('saving them', () {
    const me = Me(uid: 'asha', name: 'Asha');
    late LocalStore store;
    late Ledger ledger;
    setUp(() async {
      store = LocalStore(await newDatabaseFactoryMemory().openDatabase('t.db'));
      ledger = Ledger(store, me);
    });

    Future<List<Person>> people() async => [for (final d in await store.readAll('users/asha/people')) Person.from(d)];
    Future<Map<String, String?>> numbers() async => {for (final p in await people()) p.name: p.phone};

    test('keeps a new number, fills in an empty one, and leaves the others alone', () async {
      await ledger.addPerson('Ravi', phone: '98765 43210');
      await ledger.addPerson('Priya');
      final known = await people();
      await membersFrom(ledger, [
        fromContact(contact('Ravi', '+91-98765-43210'), known),
        fromContact(contact('Priya', '91234 56789'), known),
        fromContact(contact('Kabir', '90000 00001'), known),
        fromContact(contact('Meena'), known),
      ]);
      expect(await numbers(), {'Ravi': '98765 43210', 'Priya': '91234 56789', 'Kabir': '90000 00001', 'Meena': null});
    });

    test('makes two people of two numbers, even if one was saved without', () async {
      final known = [await ledger.addPerson('Ravi')];
      final all = <Picked>[];
      for (final c in [contact('Ravi', '98765 43210'), contact('Ravi', '90000 00000'), contact('Ravi', '9876543210')]) {
        final p = fromContact(c, known, all);
        if (!all.any(p.same)) all.add(p);
      }
      final members = await membersFrom(ledger, all);
      expect(members.map((m) => m.person!.id).toSet(), hasLength(2));
      expect(members.first.person!.id, known.single.id);
      expect((await people()).map((p) => p.phone), unorderedEquals(['98765 43210', '90000 00000']));
    });

    test('puts no number in a group, a bill, its history or a note about them', () async {
      const secret = ['9876543210', '9123456789', '9988776655', '9000000001'];
      final known = [await ledger.addPerson('Priya')];
      final gid = await ledger.createGroup(
        name: 'Goa',
        kind: GroupKind.trip,
        currency: 'INR',
        members: await membersFrom(ledger, [
          fromContact(contact('Ravi', '+91 98765 43210'), known),
          fromContact(contact('Priya', '91234 56789'), known),
          fromContact(contact('+91 99887 76655', '+91 99887 76655'), known),
        ]),
      );
      final kabir = fromContact(contact('Kabir 90000-00001', '90000-00001'), known);
      await ledger.addMembers(await ledger.loadGroup(gid), await membersFrom(ledger, [kabir]));

      // Everything a group writes down about people.
      final g = await ledger.loadGroup(gid);
      final ids = [for (final m in g.members.values) m.id], mine = g.memberOf('asha')!.id;
      final other = ids.firstWhere((id) => id != mine);
      Entry bill(int amount, String id) => Entry(
        id: id,
        groupId: gid,
        kind: EntryKind.expense,
        title: 'Dinner',
        amount: amount,
        currency: 'INR',
        date: today(),
        paid: {mine: amount},
        owed: computeSplit(amount, 'INR', SplitSpec.equally(ids)).owed,
        split: SplitSpec.equally(ids),
      );
      final id = await ledger.saveEntry(g, bill(50000, ''), repeat: Repeat.monthly);
      await ledger.saveEntry(g, bill(60000, id), before: bill(50000, id));
      await ledger.addComment(g, bill(60000, id), 'Thanks');
      await ledger.recordPayment(g, from: other, to: mine, amount: 100, date: today());
      await ledger.removeMember(g, g.members[other]!);

      // And what a personal debt becomes when it's shown to them.
      final person = (await people()).firstWhere((p) => p.name == 'Kabir');
      final loan = Loan(
        id: 'loan',
        personId: person.id,
        kind: LoanKind.lent,
        amount: 100,
        currency: 'INR',
        date: today(),
      );
      await ledger.saveLoan(loan);
      final two = await ledger.loadGroup(await ledger.directWith(person, const []));
      await ledger.showLoans(person: person, group: two, loans: [loan], givenByMe: (_) => true);

      final kept = <String>{};
      for (final MapEntry(key: path, value: data) in (await store.everything()).entries) {
        final said = '$data'.replaceAll(RegExp(r'[\s()+-]'), '');
        final found = secret.where(said.contains);
        kept.addAll(found);
        expect(found.isEmpty || path.startsWith('users/asha/people/'), isTrue, reason: '$path has a number');
      }
      expect(kept, unorderedEquals(secret), reason: 'they are in your own list');
      expect(g.members.values.map((m) => m.name), unorderedEquals(['Asha', 'Ravi', 'Priya', 'Someone', 'Kabir']));
    });

    testWidgets('works in the pages for a group and for a personal debt', (tester) async {
      await openApp(tester);
      final router = GoRouter.of(tester.element(find.byType(Shell)));

      router.go('/private/add');
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, '500');
      tester.widget<FaceRow>(find.byType(FaceRow)).onPicked(fromContact(contact('Kiran', '90000 00002'), const []));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);

      router.go('/groups/new');
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, 'Goa');
      tester.widget<PeopleField>(find.byType(PeopleField)).onChanged([
        fromContact(contact('Meena', '90000 00003'), const []),
      ]);
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Create group'));
      await settle(tester);

      final app = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
      final saved = (await tester.runAsync(app.read(localStoreProvider).everything))!;
      expect([
        for (final e in saved.entries)
          if (e.key.startsWith('users/local/people/')) (e.value['name'], e.value['phone']),
      ], unorderedEquals([('Kiran', '90000 00002'), ('Meena', '90000 00003')]));
      await closeApp(tester);
    });
  });

  testWidgets('a friend from a group is not added a second time', (tester) async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => [
        {'key': 'z', 'name': 'Zoya Khan', 'phone': '90000 00004', 'mobile': true},
      ],
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await openApp(tester);
    final app = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    await tester.runAsync(() async {
      final gid = await app.read(ledgerProvider).createGroup(name: 'Office', kind: GroupKind.other, currency: 'INR');
      // As if somebody else had invited her.
      await app.read(storeProvider).commit([
        EditDoc('groups/$gid', {
          'members.z': const Member(id: 'z', name: 'Zoya Khan', uid: 'zoya').toMap(),
          'uids': const ArrayAdd(['zoya']),
        }),
      ]);
    });
    await settle(tester);
    GoRouter.of(tester.element(find.byType(Shell))).go('/private/add');
    await settle(tester);
    final found = await pickFromPhone(tester.element(find.byType(FaceRow)) as WidgetRef);
    await tester.runAsync(() => found.single.save(app.read(ledgerProvider)));
    await settle(tester);
    expect(
      [for (final f in app.read(friendsProvider)) (f.name, f.uid, f.person?.phone)],
      [('Zoya Khan', 'zoya', '90000 00004')],
    );
    await closeApp(tester);
  });

  testWidgets('a page that is gone by the time somebody was tapped is no trouble', (tester) async {
    final list = Completer<List<Object?>>();
    messenger.setMockMethodCallHandler(channel, (_) => list.future);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await openApp(tester);
    final router = GoRouter.of(tester.element(find.byType(Shell)))..go('/private/add');
    await settle(tester);
    final found = pickFromPhone(tester.element(find.byType(FaceRow)) as WidgetRef);
    router.go('/friends');
    await settle(tester);
    list.complete([
      {'key': 'k', 'name': 'Kiran', 'phone': '90000 00005', 'mobile': true},
    ]);
    expect(await found, isEmpty);
    await closeApp(tester);
  });

  group("the app's own list", () {
    late List<String> asked;
    late String access;

    /// What Android answers. [allows] is what somebody presses when it asks.
    void phone({required String start, bool allows = true}) {
      asked = [];
      access = start;
      messenger.setMockMethodCallHandler(channel, (call) async {
        asked.add(call.method);
        switch (call.method) {
          case 'access':
            return access;
          case 'ask':
            access = allows ? 'granted' : 'none';
            return allows;
          case 'pick':
            return [
              {'key': 'p', 'name': 'Picked There', 'phone': '90000 00099', 'mobile': true},
            ];
          default:
            return [
              {'key': 'a', 'name': 'Amma', 'phone': '022 2345 6789', 'mobile': false},
              {'key': 'a', 'name': 'Amma', 'phone': '90000 00001', 'mobile': true},
              {'key': 'd', 'name': 'Deepak', 'phone': '90000 00002', 'mobile': true},
              {'key': 'e', 'name': 'Deepak', 'phone': '90000 00003', 'mobile': true},
              {'key': 'k', 'name': 'Kiran Rao', 'phone': '90000 00004', 'mobile': true},
              {'key': 'r', 'name': 'Ravi', 'phone': '98000 00001', 'mobile': true},
            ];
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    Future<void> go(WidgetTester t, String path) async {
      GoRouter.of(t.element(find.byType(Shell))).go(path);
      await settle(t);
    }

    Future<void> tap(WidgetTester t, Finder what) async {
      await t.tap(what);
      await settle(t);
    }

    Finder search() => find.descendant(of: find.byType(ContactList), matching: find.byType(EditableText));
    ProviderContainer app(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(Shell)));

    testWidgets('opens once Android was asked, and finds people', (t) async {
      phone(start: 'ask');
      await openApp(t);
      await go(t, '/private/add');
      expect(asked, isEmpty, reason: 'only when somebody wants it');
      await tap(t, find.text('Contacts'));
      expect(asked, ['access', 'ask', 'access', 'all']);
      expect(find.byType(ContactList), findsOneWidget);
      expect(find.text('Amma'), findsOneWidget, reason: 'one row, though she has two numbers');
      // Two of a name can be told apart. Nobody else needs a number.
      expect(find.text('Deepak'), findsNWidgets(2));
      expect(find.text('90000 00002'), findsOneWidget);
      expect(find.text('90000 00004'), findsNothing);

      await t.enterText(search(), 'rao');
      await settle(t);
      expect(find.text('Kiran Rao'), findsOneWidget);
      expect(find.text('Amma'), findsNothing);
      await t.enterText(search(), '00003');
      await settle(t);
      expect(find.text('Deepak'), findsOneWidget);
      await t.enterText(search(), 'Kiran');
      await settle(t);
      await tap(t, find.text('Kiran Rao'));
      expect(find.byType(ContactList), findsNothing);
      await t.enterText(find.byType(EditableText).first, '250');
      await tap(t, find.text('Save'));
      expect([for (final p in app(t).read(peopleProvider)) (p.name, p.phone)], [('Kiran Rao', '90000 00004')]);

      // Nobody is asked a second time.
      asked.clear();
      await go(t, '/private/add');
      await tap(t, find.text('Contacts'));
      expect(asked, ['access', 'access', 'all']);
      await closeApp(t);
    });

    testWidgets("is the phone's list for whoever says no", (t) async {
      phone(start: 'ask', allows: false);
      await openApp(t);
      await go(t, '/private/add');
      await tap(t, find.text('Contacts'));
      expect(asked, ['access', 'ask', 'pick']);
      expect(find.byType(ContactList), findsNothing);
      expect(find.text('Picked'), findsNWidgets(2), reason: 'in the card and in the row');
      asked.clear();
      await tap(t, find.text('Contacts'));
      expect(asked, ['access', 'pick']);
      await closeApp(t);
    });

    testWidgets('takes several for a group, and somebody new', (t) async {
      phone(start: 'granted');
      await openApp(t);
      await go(t, '/groups/new');
      await t.enterText(find.byType(EditableText).first, 'Goa');
      await tap(t, find.byTooltip('From your contacts'));
      await tap(t, find.text('Amma'));
      await tap(t, find.text('Ravi'));
      await tap(t, find.text('Kiran Rao'));
      await tap(t, find.text('Ravi'));
      expect(find.text('Add 2'), findsOneWidget);
      // Not in the contacts, but can come along.
      await t.enterText(search(), 'Farah');
      await settle(t);
      await tap(t, find.text('Farah').last);
      // She stays in sight, and everybody else is back.
      expect(t.getCenter(find.text('Farah')).dy, lessThan(t.getCenter(find.text('Amma')).dy));
      await tap(t, find.text('Add 3'));
      for (final name in ['Amma', 'Kiran Rao', 'Farah']) {
        expect(find.widgetWithText(InputChip, name), findsOneWidget);
      }
      await tap(t, find.widgetWithText(FilledButton, 'Create group'));
      final saved = (await t.runAsync(app(t).read(localStoreProvider).everything))!;
      for (final MapEntry(:key, :value) in saved.entries) {
        if (!key.contains('/people/')) expect('$value'.contains('90000'), isFalse, reason: key);
      }
      expect([
        for (final p in app(t).read(peopleProvider)) (p.name, p.phone),
      ], unorderedEquals([('Amma', '90000 00001'), ('Kiran Rao', '90000 00004'), ('Farah', null)]));
      await closeApp(t);
    });

    testWidgets('helps with a typed name, once it may', (t) async {
      phone(start: 'ask');
      await openApp(t);
      await go(t, '/groups/new');
      Finder name() => find.descendant(of: find.byType(PeopleField), matching: find.byType(EditableText));
      await t.enterText(name(), 'Kir');
      await settle(t);
      expect(find.widgetWithText(ActionChip, 'Kiran Rao'), findsNothing);
      expect(asked, isNot(contains('ask')), reason: 'typing a name is no reason to ask');

      access = 'granted';
      app(t).invalidate(contactsProvider);
      await settle(t);
      await tap(t, find.widgetWithText(ActionChip, 'Kiran Rao'));
      expect(find.widgetWithText(InputChip, 'Kiran Rao'), findsOneWidget);
      // The whole name with Enter does the same.
      await t.enterText(name(), 'amma');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await settle(t);
      expect(find.widgetWithText(InputChip, 'Amma'), findsOneWidget);
      expect(
        [for (final p in t.widget<PeopleField>(find.byType(PeopleField)).picked) p.phone],
        ['90000 00004', '90000 00001'],
      );
      await closeApp(t);
    });
  });

  group("the phone's list", () {
    final asked = <Object?>[];
    void answer(Object? Function() give) => messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add((call.method, call.arguments));
      return give();
    });
    setUp(asked.clear);
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    Map<String, Object?> row(String key, String? name, String? phone, {bool mobile = false}) => {
      'key': key,
      'name': name,
      'phone': phone,
      'mobile': mobile,
    };
    Future<List<(String, String?)>> pick({bool several = false}) async => [
      for (final c in await pickContacts(several: several)) (c.name, c.phone),
    ];

    test('gives back who was tapped', () async {
      answer(() => [row('a', ' Ravi ', '98765 43210')]);
      expect(await pick(), [('Ravi', '98765 43210')]);
      answer(() => [row('a', 'Ravi', '98765 43210'), row('b', 'Priya', ' '), row('c', null, '90000 00000')]);
      expect(await pick(several: true), [('Ravi', '98765 43210'), ('Priya', null), ('', '90000 00000')]);
      expect(asked, [('pick', false), ('pick', true)]);
      // In a browser people can keep back the name, the number, or both.
      answer(() => [row('a', '', ''), row('b', null, null), row('c', 'Dev', null)]);
      expect(await pick(several: true), [('Dev', null)]);
    });

    test('gives everyone one number: the mobile, or else the first', () async {
      answer(
        () => [
          row('a', 'Ravi', '022 1111 1111'),
          row('b', 'Priya', '022 2222 2222'),
          row('a', 'Ravi', '98765 43210', mobile: true),
          row('b', 'Priya', '022 3333 3333'),
          row('a', 'Ravi', '90000 00000', mobile: true),
        ],
      );
      expect(await pick(several: true), [('Ravi', '98765 43210'), ('Priya', '022 2222 2222')]);
    });

    test('gives nobody when it was closed, is missing or breaks', () async {
      answer(() => const <Object?>[]);
      expect(await pick(), isEmpty);
      answer(() => null);
      expect(await pick(), isEmpty);
      answer(() => throw PlatformException(code: 'unavailable'));
      expect(await pick(), isEmpty);
      answer(() => 'nonsense');
      expect(await pick(), isEmpty);
      messenger.setMockMethodCallHandler(channel, null);
      expect(await pick(), isEmpty);
    });

    test('is only there on Android', () async {
      answer(() => [row('a', 'Ravi', '98765 43210')]);
      expect(canPickContacts, isTrue);
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(canPickContacts, isFalse);
      expect(await pick(), isEmpty);
      expect(asked, isEmpty);
    });
  });
}
