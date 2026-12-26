import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:splitlr/core/balances.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/doc_store.dart' hide settle;
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/data/photos.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// Showing a friend what you wrote down about the two of you.
const kabir = Me(uid: 'kabir', name: 'Kabir');

void main() {
  late LocalStore store;
  late Ledger ledger;
  late Person priya;
  Group? two;
  final told = <String>[];

  setUp(() async {
    told.clear();
    two = null;
    store = LocalStore(await newDatabaseFactoryMemory().openDatabase('t.db'));
    ledger = Ledger(store, kabir, onActivity: (_, id) => told.add(id));
    priya = await ledger.addPerson('Priya', uid: 'priya');
  });

  Future<void> note(
    LoanKind kind,
    int rupees,
    String date, {
    String? words,
    String currency = 'INR',
    double rate = 0,
    String? due,
    String? photoId,
  }) => ledger.saveLoan(
    Loan(
      id: '',
      personId: priya.id,
      kind: kind,
      amount: rupees * 100,
      currency: currency,
      date: parseDay(date),
      note: words,
      terms: rate == 0 ? null : Terms(freeUntil: parseDay(date), rate: rate, monthly: false),
      due: due == null ? null : parseDay(due),
      photoId: photoId,
    ),
  );

  Future<List<Loan>> loans() async => [
    for (final d in await store.readAll('users/kabir/loans'))
      if (Loan.from(d) case final l when !l.deleted) l,
  ];
  Future<PrivateBook> book() async => buildPrivateBooks(await loans(), [priya]).single;
  Future<Group> space() async => two ??= await ledger.loadGroup(await ledger.directWith(priya, const []));
  Future<List<Entry>> bills(Group g) async =>
      [for (final d in await store.readAll('groups/${g.id}/entries')) Entry.from(g.id, d)]
        ..sort((a, b) => a.date.compareTo(b.date));
  Future<List<Activity>> news(Group g) async => [
    for (final d in await store.readAll('groups/${g.id}/activity')) Activity.from(g.id, d),
  ];
  int owedToMe(Group g, List<Entry> es) => netBalances(es.map((e) => e.line), 'INR')[g.memberOf('kabir')!.id] ?? 0;

  Future<Group> show(Iterable<Loan> Function(Showable) pick, {bool interest = false, bool terms = true}) async {
    final can = showable(await book());
    final chosen = pick(can).toList();
    final g = await space();
    await ledger.showLoans(
      person: priya,
      group: g,
      loans: chosen,
      givenByMe: can.givenByMe,
      terms: terms,
      interest: interest ? can.interestOn(chosen) : const {},
    );
    return g;
  }

  group('making it public', () {
    test('moves every entry with its own date and words, and counts nothing twice', () async {
      await note(LoanKind.lent, 180, '2026-12-03', words: 'Auto to the station');
      await note(LoanKind.lent, 240, '2026-12-09', words: 'Lunch near the office');
      await note(LoanKind.gotBack, 100, '2026-12-11', words: 'In cash');
      await note(LoanKind.lent, 1200, '2026-12-15', words: 'Concert ticket', due: '2027-01-05');
      final before = (await book()).balances['INR'];

      final g = await show((c) => c.open);
      final shown = await bills(g);
      expect(shown.map((e) => dayKey(e.date)), ['2026-12-03', '2026-12-09', '2026-12-11', '2026-12-15']);
      expect(shown.map((e) => e.title), ['Auto to the station', 'Lunch near the office', 'Payment', 'Concert ticket']);
      expect(shown.map((e) => e.category), ['transport', 'food', 'other', 'fun']);
      expect(shown[2].kind, EntryKind.payment);
      expect(shown[2].note, 'In cash');
      expect(shown[3].note, 'Due 5 January 2027');
      expect(before, 152000);
      expect(owedToMe(g, shown), before);
      expect(await loans(), isEmpty);
    });

    test('they hear about it once, however much it is', () async {
      for (var i = 1; i <= 37; i++) {
        await note(LoanKind.lent, i, '2026-11-${'${i % 28 + 1}'.padLeft(2, '0')}');
      }
      final g = await show((c) => c.open);
      expect(await bills(g), hasLength(37));
      expect(owedToMe(g, await bills(g)), 37 * 38 ~/ 2 * 100);
      final shown = (await news(g)).where((a) => a.type == 'shown').single;
      expect((shown.title, shown.amount, shown.entryId), ('37 entries', 70300, null));
      // Making the space for two isn't news of its own.
      expect(told, [shown.id]);
    });

    test('one entry alone is named, and opens itself', () async {
      await note(LoanKind.borrowed, 800, '2026-12-19', words: 'Cash for the cab');
      final g = await show((c) => c.open);
      final bill = (await bills(g)).single;
      expect(owedToMe(g, [bill]), -80000);
      final shown = (await news(g)).where((a) => a.type == 'shown').single;
      expect((shown.title, shown.entryId), ('Cash for the cab', bill.id));
    });

    test('only what you pick, and the rest stays yours', () async {
      await note(LoanKind.lent, 500, '2026-12-01', words: 'Books');
      await note(LoanKind.lent, 700, '2026-12-02', words: 'A gift I paid for');
      final g = await show((c) => c.open.where((l) => l.note == 'Books'));
      expect((await bills(g)).map((e) => e.title), ['Books']);
      expect((await loans()).map((l) => l.note), ['A gift I paid for']);
      expect((await book()).balances, {'INR': 70000});
      // Nothing that is still yours is anywhere they could read it.
      final theirs = (await store.everything()).entries.where((e) => !e.key.startsWith('users/kabir/'));
      expect('$theirs', isNot(contains('gift')));
    });

    test('settled ones come apart from what is open now', () async {
      await note(LoanKind.lent, 700, '2026-09-24', words: 'Shoes');
      await note(LoanKind.gotBack, 700, '2026-10-14');
      await note(LoanKind.lent, 300, '2026-11-13', words: 'Cake');
      final can = showable(await book());
      expect(can.open.map((l) => l.note), ['Cake']);
      expect(can.settled.map((l) => l.kind), [LoanKind.gotBack, LoanKind.lent]);
      expect(can.sums(can.open), {'INR': 30000});
      expect(can.sums([...can.open, ...can.settled]), {'INR': 30000});
    });

    test('what was moved as one sum before is not offered again', () async {
      await note(LoanKind.lent, 900, '2026-10-01', words: 'Old');
      final g = await space();
      await ledger.shareLoan(person: priya, group: g, balance: 90000, currency: 'INR', note: 'Old');
      expect(showable(await book()).isEmpty, isTrue);
      await ledger.saveLoan(
        Loan(
          id: '',
          personId: priya.id,
          kind: LoanKind.lent,
          amount: 5000,
          currency: 'INR',
          date: addDays(today(), 1),
          note: 'New',
        ),
      );
      expect(showable(await book()).open.map((l) => l.note), ['New']);
      expect(showable(await book()).settled, isEmpty);
    });

    test('what was moved covers what was there by then, also when nothing has a time yet', () {
      Loan loan(String id, LoanKind kind, int day, [DateTime? at]) => Loan(
        id: id,
        personId: priya.id,
        kind: kind,
        amount: 1000,
        currency: 'INR',
        date: DateTime(2026, 12, day),
        createdAt: at,
      );
      // A book has the newest first.
      List<String> offered(List<Loan> all) => [
        for (final l in showable(PrivateBook(priya, all..sort((a, b) => b.date.compareTo(a.date)))).open) l.id,
      ];
      final noon = DateTime(2026, 12, 20, 12);
      for (final at in [noon, null]) {
        // All at once: the days say what came first.
        expect(offered([loan('old', LoanKind.lent, 1, at), loan('moved', LoanKind.moved, 20, at)]), isEmpty);
        expect(
          offered([
            loan('old', LoanKind.lent, 1, at),
            loan('moved', LoanKind.moved, 20, at),
            loan('new', LoanKind.lent, 21, at),
          ]),
          ['new'],
        );
      }
      // Written down later, for an earlier day.
      expect(
        offered([
          loan('old', LoanKind.lent, 1, noon),
          loan('moved', LoanKind.moved, 20, noon),
          loan('taxi', LoanKind.lent, 5, noon.add(const Duration(minutes: 1))),
        ]),
        ['taxi'],
      );
    });

    test('an amount you let them off goes the right way', () async {
      await note(LoanKind.lent, 1000, '2026-12-01');
      await note(LoanKind.forgiven, 400, '2026-12-05');
      var g = await show((c) => c.open);
      var shown = await bills(g);
      expect(owedToMe(g, shown), 60000);
      expect(shown.last.method, 'writeOff');
      expect(shown.first.title, 'Money lent');

      await note(LoanKind.borrowed, 1000, '2026-12-07');
      await note(LoanKind.forgiven, 250, '2026-12-08');
      g = await show((c) => c.open);
      shown = await bills(g);
      expect(owedToMe(g, shown), 60000 - 75000);
    });

    test('interest goes along, but they get a week to hear about it first', () async {
      await note(LoanKind.lent, 10000, dayKey(addMonths(today(), -12)), words: 'Laptop', rate: 12);
      final can = showable(await book());
      expect(can.sums(can.open), {'INR': 1000000});
      expect(can.interestOn(can.open), {'INR': 120000});
      final g = await show((c) => c.open);
      final bill = (await bills(g)).single;
      expect((bill.title, bill.amount), ('Laptop', 1000000));
      expect(bill.terms, Terms(freeUntil: addDays(today(), 7), rate: 12, monthly: false));
      expect(GroupBook(g, [bill], 'kabir').mine, 1000000);
      final heard = (await news(g)).where((a) => a.type == 'shown').single;
      expect((heard.title, heard.amount), ('Laptop', 1000000));
    });

    test('interest for the time before is only added when you ask for it', () async {
      await note(LoanKind.lent, 10000, dayKey(addMonths(today(), -12)), words: 'Laptop', rate: 12);
      final g = await show((c) => c.open, interest: true, terms: false);
      final shown = await bills(g);
      expect(shown.map((e) => e.amount), [1000000, 120000]);
      expect(shown.last.title, startsWith('Interest until '));
      expect(shown.every((e) => e.terms == null), isTrue);
      expect(GroupBook(g, shown, 'kabir').mine, 1120000);
    });

    test('what they paid towards interest counts as part of it', () async {
      await note(LoanKind.lent, 5000, dayKey(addMonths(today(), -10)), words: 'Bike', rate: 24);
      await note(LoanKind.gotBack, 1300, dayKey(addMonths(today(), -4)));
      final all = (await book()).balances['INR']!;
      final can = showable(await book());
      expect(can.sums(can.open)['INR']! + can.interestOn(can.open)['INR']!, all);
      final g = await show((c) => c.open, interest: true);
      expect(GroupBook(g, await bills(g), 'kabir').mine, all);
    });

    test('a rate that is too high for shared bills is brought down', () async {
      await note(LoanKind.lent, 100, '2026-12-01', rate: 90);
      expect((await bills(await show((c) => c.open))).single.terms?.rateText, '60% a year');
    });

    test('another currency keeps its amount and takes a rate', () async {
      await note(LoanKind.lent, 20, '2026-12-04', words: 'Museum', currency: 'USD');
      final can = showable(await book());
      final g = await space();
      final l = can.open.single;
      await ledger.showLoans(person: priya, group: g, loans: [l], givenByMe: can.givenByMe, rates: {l.id: 85});
      final e = (await bills(g)).single;
      expect((e.amount, e.currency, e.rate), (2000, 'USD', 85));
      expect(owedToMe(g, [e]), 170000);
    });

    test('a photo is copied to where they can see it, and yours stays', () async {
      final photos = DocPhotoStore(store);
      final bytes = Uint8List.fromList([1, 2, 3]);
      await store.commit([
        SetDoc('users/kabir/photos/mine', {'bytes': bytes}),
      ]);
      await note(LoanKind.lent, 50, '2026-12-04', photoId: 'mine');
      final can = showable(await book());
      final g = await space();
      final l = can.open.single;
      final copy = await photos.copy('users/kabir', 'mine', 'groups/${g.id}');
      await ledger.showLoans(person: priya, group: g, loans: [l], givenByMe: can.givenByMe, photos: {l.id: copy});
      final e = (await bills(g)).single;
      expect(e.photoId, copy);
      expect(await DocPhotoStore(store).load('groups/${g.id}', copy), bytes);
      expect(await DocPhotoStore(store).load('users/kabir', 'mine'), bytes);
      await expectLater(photos.copy('users/kabir', 'gone', 'groups/${g.id}'), throwsA(isA<StoreProblem>()));
    });

    test('long words are cut for the name and kept in the note', () async {
      final long = 'Half of the hotel in Jaipur, because the card machine there did not work that evening';
      await note(LoanKind.lent, 50, '2026-12-04', words: '$long\nRoom 12');
      final e = (await bills(await show((c) => c.open))).single;
      expect(e.title.length, lessThanOrEqualTo(60));
      expect(e.title, endsWith('…'));
      expect(e.note, '$long\nRoom 12');
    });

    test('new entries can go straight there', () async {
      await ledger.editPerson(priya, open: true);
      expect(Person.from((await store.read('users/kabir/people/${priya.id}'))!).open, isTrue);
      final g = await space();
      await ledger.showNew(
        person: priya,
        group: g,
        loan: Loan(
          id: '',
          personId: priya.id,
          kind: LoanKind.gotBack,
          amount: 15000,
          currency: 'INR',
          date: parseDay('2026-12-10'),
        ),
      );
      expect(owedToMe(g, await bills(g)), -15000);
      expect(await loans(), isEmpty);
    });
  });

  group('on the phone', () {
    setUpAll(loadFonts);

    Future<GoRouter> go(WidgetTester tester, String path) async {
      final router = GoRouter.of(tester.element(find.byType(Shell)));
      router.push(path);
      await settle(tester);
      return router;
    }

    String who(Map<String, Map<String, Object?>> all, String name) => all.entries
        .firstWhere((e) => e.key.startsWith('users/local/people/') && '${e.value['name']}'.startsWith(name))
        .key
        .split('/')
        .last;

    testWidgets('you tick what they may see, and it says what they will see', (tester) async {
      final all = await openApp(tester, demo: true);
      final ravi = who(all, 'Ravi');
      await go(tester, '/private/$ravi');
      await photograph(tester, 'public 1 person');
      await tester.tap(find.text('Make public'));
      await settle(tester);

      expect(find.text('Ravi will see'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Ravi will see that they owe you')), findsOneWidget);
      expect(find.text('\u2212₹1,500'), findsOneWidget);
      expect(find.text('₹3,500'), findsOneWidget);
      expect(find.textContaining('stays personal'), findsNothing);
      expect(find.text('2 of 2'), findsOneWidget);
      await photograph(tester, 'public 2 page');

      await tester.tap(find.text('Got back'));
      await settle(tester);
      expect(find.text('₹5,000'), findsNWidgets(2));
      expect(find.text('₹1,500 stays personal'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);

      await tester.tap(find.text('Bike repair'));
      await settle(tester);
      await tester.tap(find.text('Show Ravi'));
      await settle(tester);
      expect(find.text('Tick at least one'), findsOneWidget);
      await tester.tap(find.text('All'));
      await settle(tester);
      expect(find.text('Tick at least one'), findsNothing);

      await tester.tap(find.text('Show Ravi'));
      await settle(tester);
      expect(find.text('Show Ravi 2 entries?'), findsOneWidget);
      expect(find.textContaining('Each with its date and note.'), findsOneWidget);
      expect(find.textContaining("You can't make them personal again."), findsOneWidget);
      await photograph(tester, 'public 3 sure');
      await tester.tap(find.text('Show them'));
      await settle(tester, frames: 10);

      // The friend's page, with both entries on their own days.
      expect(find.text('Bike repair', skipOffstage: false), findsOneWidget);
      expect(find.text('Ravi paid you', skipOffstage: false), findsNothing);
      await photograph(tester, 'public 4 friend');
      await closeApp(tester);
    });

    testWidgets('new ones can be shown at once, and that can be stopped again', (tester) async {
      final all = await openApp(tester, demo: true);
      final ravi = who(all, 'Ravi');
      await go(tester, '/private/$ravi');
      expect(find.text('Show Ravi new ones too', skipOffstage: false), findsNothing);
      await go(tester, '/private/$ravi/show');
      await tester.scrollUntilVisible(
        find.text('Show Ravi new ones too'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Show Ravi new ones too'));
      await settle(tester);
      await tester.tap(find.text('Show Ravi'));
      await settle(tester);
      await tester.tap(find.text('Show them'));
      await settle(tester, frames: 10);

      // Nothing personal is left, and the next one starts out shown.
      await go(tester, '/private/$ravi');
      expect(find.text("It's all in your shared bills"), findsOneWidget);
      await tester.tap(find.text('Add'));
      await settle(tester);
      expect(find.text('Save and show Ravi'), findsOneWidget);
      GoRouter.of(tester.element(find.byType(Shell))).pop();
      await settle(tester);
      await tester.tap(find.text('Show Ravi new ones too'));
      await settle(tester);
      expect(find.text('Show Ravi new ones too'), findsNothing);
      await tester.tap(find.text('Add'));
      await settle(tester);
      expect(find.text('Only you'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('cancelling shows them nothing', (tester) async {
      final all = await openApp(tester, demo: true);
      await go(tester, '/private/${who(all, 'Ravi')}/show');
      await tester.tap(find.text('Show Ravi'));
      await settle(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(find.text('2 of 2'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('a new debt can be shown as you write it', (tester) async {
      final all = await openApp(tester, demo: true);
      final ravi = who(all, 'Ravi');
      await go(tester, '/private/$ravi');
      await tester.tap(find.text('Lent more'));
      await settle(tester);
      expect(find.text('Only you'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, '250');
      await settle(tester);
      await tester.ensureVisible(find.text('More options'));
      await settle(tester);
      await tester.tap(find.text('More options'));
      await settle(tester);
      await tester.ensureVisible(find.text('Show Ravi too'));
      await settle(tester);
      await tester.tap(find.text('Show Ravi too'));
      await settle(tester);
      expect(find.text('Save and show Ravi'), findsOneWidget);
      expect(find.text('Ravi too'), findsOneWidget);
      expect(find.text('Due date'), findsNothing);
      await photograph(tester, 'public 5 editor');
      await tester.tap(find.text('Save and show Ravi'));
      await settle(tester, frames: 10);
      expect(find.textContaining('Saved. Ravi'), findsOneWidget);
      await closeApp(tester);
    });
  });
}
