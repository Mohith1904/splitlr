import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/figures.dart';
import 'package:splitlr/core/ids.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/split.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/doc_store.dart' hide settle;
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/ui/balance_line.dart';
import 'package:splitlr/ui/balances_tile.dart';
import 'package:splitlr/ui/face_row.dart';
import 'package:splitlr/ui/kit.dart' show Avatar, SheetBody;
import 'package:splitlr/ui/loan_editor.dart';
import 'package:splitlr/ui/prefill.dart';
import 'package:splitlr/ui/quick_add_sheet.dart';
import 'package:splitlr/ui/shell.dart';
import 'package:splitlr/ui/theme.dart';

import 'app.dart';

/// Mistakes somebody found by trying everything out, so they never come back.
void main() {
  setUpAll(loadFonts);

  GoRouter router(WidgetTester t) => GoRouter.of(t.element(find.byType(Shell)));
  ProviderContainer appOf(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(Shell)));
  Future<void> go(WidgetTester t, String path, {Object? extra}) async {
    unawaited(router(t).push(path, extra: extra));
    await settle(t);
  }

  Future<void> tap(WidgetTester t, Finder what, {int frames = 6}) async {
    await t.ensureVisible(what);
    await settle(t, frames: 2);
    await t.tap(what);
    await settle(t, frames: frames);
  }

  Finder box(int n) => find.byType(EditableText).at(n);
  String amount(WidgetTester t) => t.widget<EditableText>(box(0)).controller.text;
  Person who(WidgetTester t, String name) => appOf(t).read(peopleProvider).firstWhere((p) => p.name.startsWith(name));
  Future<Person> person(WidgetTester t, String name) async {
    final p = await t.runAsync(() => appOf(t).read(ledgerProvider).addPerson(name));
    await settle(t);
    return p!;
  }

  Loan loan(
    String pid,
    LoanKind k,
    num sum, {
    int ago = 0,
    String cur = 'INR',
    String? note,
    DateTime? due,
    Terms? terms,
  }) => Loan(
    id: '',
    personId: pid,
    kind: k,
    amount: (sum * 100).round(),
    currency: cur,
    date: addDays(today(), -ago),
    note: note,
    due: due,
    terms: terms,
  );
  Future<void> write(WidgetTester t, List<Loan> all) async {
    await t.runAsync(() async {
      for (final l in all) {
        await appOf(t).read(ledgerProvider).saveLoan(l);
      }
    });
    await settle(t);
  }

  Map<String, int>? personal(WidgetTester t, Person p) => appOf(t).read(privateBookProvider(p.id))?.balances;
  Map<String, int>? shared(WidgetTester t, Person p) => appOf(t).read(friendProvider('p-${p.id}'))?.byCurrency;
  Group group(WidgetTester t, String name) => appOf(t).read(groupsProvider).firstWhere((g) => g.name == name);
  GroupBook book(WidgetTester t, Group g) => appOf(t).read(bookProvider(g.id))!;

  group_('1 write off', () {
    testWidgets('1a writing off what I owe leaves nothing', (t) async {
      await openApp(t);
      final p = await person(t, 'Dev');
      await write(t, [
        loan(p.id, LoanKind.lent, 400, ago: 10, note: 'Shoes'),
        loan(p.id, LoanKind.borrowed, 1000, ago: 5, note: 'Taxi'),
      ]);
      await go(t, '/private/${p.id}');
      expect(find.text('₹600'), findsWidgets);
      await tap(t, find.text('Write off'));
      await tap(t, find.widgetWithText(FilledButton, 'Write off'), frames: 14);
      expect(personal(t, p), isEmpty, reason: 'I owed 600 and wrote off 600');
      await closeApp(t);
    });
    testWidgets('1b the same after they paid too much', (t) async {
      await openApp(t);
      final p = await person(t, 'Dev');
      await write(t, [loan(p.id, LoanKind.lent, 500, ago: 10), loan(p.id, LoanKind.gotBack, 800, ago: 5)]);
      await go(t, '/private/${p.id}');
      await tap(t, find.text('Write off'));
      await tap(t, find.widgetWithText(FilledButton, 'Write off'), frames: 14);
      expect(personal(t, p), isEmpty, reason: 'I owed 300 and wrote off 300');
      await closeApp(t);
    });
    testWidgets('1c showing only the sum moves it', (t) async {
      await openApp(t);
      final p = await person(t, 'Dev');
      await write(t, [loan(p.id, LoanKind.lent, 400, ago: 10), loan(p.id, LoanKind.borrowed, 1000, ago: 5)]);
      await go(t, '/private/${p.id}/show');
      await tap(t, find.textContaining('Only show the sum'));
      await tap(t, find.text('Show it'), frames: 14);
      expect(
        [personal(t, p), shared(t, p)],
        [
          const <String, int>{},
          {'INR': -60000},
        ],
      );
      await closeApp(t);
    });
  });

  testWidgets('2 getting back a personal debt from someone who sees new entries', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [
      loan(p.id, LoanKind.lent, 500, ago: 10, note: 'Books'),
      loan(p.id, LoanKind.lent, 700, ago: 5, note: 'A gift I paid for'),
    ]);
    // Only the books are shown, and new ones from now on.
    await go(t, '/private/${p.id}/show');
    await tap(t, find.text('A gift I paid for'));
    await tap(t, find.text('Show Dev new ones too'));
    await tap(t, find.text('Show Dev'));
    await tap(t, find.text('Show it'), frames: 14);
    router(t).go('/private/${p.id}');
    await settle(t);
    await tap(t, find.text('Got back'));
    expect(amount(t), '700');
    await t.tap(find.byType(FilledButton).last);
    for (var i = 0; i < 14; i++) {
      await settle(t, frames: 1);
      expect(find.text('Paid already'), findsNothing, reason: 'it is this very payment');
    }
    expect(
      [personal(t, p), shared(t, p)],
      [
        const <String, int>{},
        {'INR': 50000},
      ],
    );
    await closeApp(t);
  });

  testWidgets('3 what was switched on for one friend is not on for the next', (t) async {
    await openApp(t, demo: true);
    await go(t, '/private/add');
    await t.enterText(box(0), '250');
    await tap(t, find.text('Ravi'));
    await tap(t, find.text('More options'));
    await tap(t, find.text('Show Ravi too'));
    await tap(t, find.text('Kabir'));
    expect(find.text('Save and show Kabir'), findsNothing);
    await closeApp(t);
  });

  testWidgets('3b the interest on the page is what is saved', (t) async {
    final words = t.ensureSemantics();
    await openApp(t);
    final p = await person(t, 'Dev');
    await go(t, '/private/add', extra: Prefill(personId: p.id));
    await t.enterText(box(0), '1000');
    await settle(t);
    await tap(t, find.text('More options'));
    await tap(t, find.text('Interest'));
    await t.tap(find.text('8%'));
    await settle(t);
    await t.drag(find.bySemanticsLabel('Free time'), const Offset(-300, 0), warnIfMissed: false);
    await settle(t);
    await t.tap(find.text('Done'));
    await settle(t);
    await tap(t, find.text('Show Dev too'));
    // Shared bills have a lower limit, and she gets a week to hear about it.
    final said = 'Free until ${shortDay(addDays(today(), 7))}, then 5% a month';
    expect(find.text(said), findsOneWidget);
    await tap(t, find.text('Save and show Dev'), frames: 12);
    final saved = appOf(t).read(booksProvider).single.entries.single;
    expect(saved.terms!.text(start: saved.date), said);
    await closeApp(t);
    words.dispose();
  });

  testWidgets('4a nothing is open once all is settled', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [
      loan(p.id, LoanKind.lent, 1000, ago: 10, note: 'Shoes', due: addDays(today(), -3)),
      loan(p.id, LoanKind.borrowed, 400, ago: 5, note: 'Taxi'),
    ]);
    await go(t, '/private/${p.id}');
    await tap(t, find.text('Got back'));
    expect(amount(t), '600');
    await tap(t, find.text('Save'), frames: 14);
    expect(find.text('All settled'), findsOneWidget);
    final b = appOf(t).read(privateBookProvider(p.id))!;
    expect([for (final o in b.byCurrency['INR']!.open) '${o.event.kind.word} ${o.left}'], isEmpty);
    await closeApp(t);
  });
  test('4b no reminder for what is settled', () {
    final books = buildPrivateBooks(
      [
        Loan(
          id: 'a',
          personId: 'r',
          kind: LoanKind.lent,
          amount: 100000,
          currency: 'INR',
          date: addDays(today(), -10),
          due: addDays(today(), 3),
        ),
        Loan(
          id: 'b',
          personId: 'r',
          kind: LoanKind.borrowed,
          amount: 40000,
          currency: 'INR',
          date: addDays(today(), -5),
        ),
        Loan(id: 'c', personId: 'r', kind: LoanKind.gotBack, amount: 60000, currency: 'INR', date: today()),
      ],
      const [Person(id: 'r', name: 'Ravi')],
    );
    expect(books.single.settled, isTrue);
    expect([for (final r in planReminders(books, now: DateTime.now())) '${r.title}: ${r.body}'], isEmpty);
  });
  testWidgets('4c two open debts are not settled', (t) async {
    await openApp(t);
    final a = await person(t, 'Dev'), b = await person(t, 'Sana');
    await write(t, [loan(a.id, LoanKind.lent, 500, ago: 3), loan(b.id, LoanKind.borrowed, 500, ago: 2)]);
    router(t).go('/friends');
    await settle(t);
    expect(find.text('Settled'), findsNothing);
    await closeApp(t);
  });

  testWidgets('5a another way of paying is kept', (t) async {
    await openApp(t, demo: true);
    final goa = group(t, 'Goa trip'), me = goa.memberOf('local')!.id;
    final id = (await t.runAsync(
      () => appOf(t)
          .read(ledgerProvider)
          .recordPayment(
            goa,
            from: me,
            to: goa.active.firstWhere((m) => m.id != me).id,
            amount: 50000,
            date: today(),
            method: 'upi',
          ),
    ))!;
    await settle(t);
    await go(t, '/groups/${goa.id}/e/$id');
    await t.tap(find.byTooltip('Edit'));
    await settle(t);
    await tap(t, find.text('Cash'));
    await tap(t, find.text('Save'));
    expect(find.text('Saved'), findsOneWidget);
    // On the page, and in what was changed.
    expect(find.textContaining('in cash'), findsNWidgets(2));
    await closeApp(t);
  });
  testWidgets('5b the photo of a payment stays when something else is changed', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    final app = appOf(t);
    final (g, id) = (await t.runAsync(() async {
      final l = app.read(ledgerProvider);
      final g = await l.loadGroup(await l.directWith(p, const []));
      await app.read(storeProvider).commit([
        SetDoc('groups/${g.id}/photos/ph1', {
          'bytes': Uint8List.fromList([1, 2, 3]),
        }),
      ]);
      // What "Make public" and "Show Dev too" write for money that came back.
      return (g, await l.showNew(person: p, group: g, loan: loan(p.id, LoanKind.gotBack, 150), photoId: 'ph1'));
    }))!;
    await settle(t);
    await go(t, '/groups/${g.id}/settle?edit=$id');
    await tap(t, find.text('Another amount'));
    await t.enterText(box(0), '160');
    await settle(t);
    await tap(t, find.text('Save'));
    final now = book(t, g).entries.singleWhere((e) => e.id == id);
    expect((now.amount, now.photoId), (16000, 'ph1'));
    await closeApp(t);
  });
  testWidgets('5c interest that was let go can be paid after all', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    final g = (await t.runAsync(() async {
      final l = appOf(t).read(ledgerProvider);
      final g = await l.loadGroup(await l.directWith(p, const []));
      final me = g.memberOf('local')!.id, him = g.members.keys.firstWhere((k) => k != me);
      await l.saveEntry(
        g,
        Entry(
          id: '',
          groupId: g.id,
          kind: EntryKind.expense,
          title: 'Laptop',
          amount: 5000000,
          currency: 'INR',
          date: addMonths(today(), -3),
          paid: {me: 5000000},
          owed: {him: 5000000},
          terms: Terms(freeUntil: addMonths(today(), -2), rate: 1),
        ),
      );
      return g;
    }))!;
    await settle(t);
    await go(t, '/groups/${g.id}/settle');
    await tap(t, find.text('without'));
    await tap(t, find.text('Mark as paid'), frames: 12);
    final paid = book(t, g).entries.firstWhere((e) => !e.isExpense);
    await go(t, '/groups/${g.id}/settle?edit=${paid.id}');
    expect(find.textContaining('interest waived'), findsOneWidget);
    await tap(t, find.text('with interest'));
    await tap(t, find.text('Save'), frames: 12);
    expect(book(t, g).mine, 0, reason: 'he owed 50,000 and 1,000 interest, and paid 51,000');
    await closeApp(t);
  });

  testWidgets('6a lent and got back on one day', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 500, note: 'Taxi'), loan(p.id, LoanKind.gotBack, 500)]);
    await go(t, '/private/${p.id}');
    expect(t.takeException(), isNull);
    await closeApp(t);
  });
  testWidgets('6b the line says what was paid', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [
      loan(
        p.id,
        LoanKind.lent,
        10000,
        ago: 100,
        note: 'Laptop',
        terms: Terms(freeUntil: addDays(today(), -100), rate: 5),
      ),
      loan(p.id, LoanKind.gotBack, 1000, ago: 40),
    ]);
    await go(t, '/private/${p.id}');
    expect(t.widget<BalanceLine>(find.byType(BalanceLine)).steps.last.change, -100000);
    await closeApp(t);
  });

  testWidgets('7a the amount follows the currency', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 20, cur: 'USD', ago: 3), loan(p.id, LoanKind.lent, 700, ago: 5)]);
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    expect(amount(t), '700');
    await tap(t, find.text('₹').first);
    await t.tap(find.text('US dollar'));
    await settle(t);
    expect(amount(t), '20');
    await closeApp(t);
  });
  testWidgets('7b the currency of one debt is not the next one', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 20, cur: 'USD', ago: 3)]);
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    await tap(t, find.text('Got back'));
    await t.tap(find.text('Lent').last);
    await settle(t);
    await t.enterText(box(0), '500');
    await settle(t);
    await tap(t, find.text('Save'), frames: 12);
    expect(appOf(t).read(loansProvider).singleWhere((l) => l.amount == 50000).currency, 'INR');
    await closeApp(t);
  });
  testWidgets('7c all of it means all of it on that day', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [
      loan(p.id, LoanKind.lent, 10000, ago: 100, terms: Terms(freeUntil: addDays(today(), -100), rate: 5)),
    ]);
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    await tap(t, find.text('Today'));
    final day = addDays(today(), -20);
    if (day.month != today().month) await tap(t, find.byTooltip('Previous month'));
    await t.tap(find.text('${day.day}').last);
    await settle(t);
    await t.tap(find.text('OK'));
    await settle(t);
    await tap(t, find.text('Save'), frames: 12);
    expect(personal(t, p), isEmpty);
    await closeApp(t);
  });

  Future<void> addZoya(WidgetTester t) async {
    await t.runAsync(() async {
      final app = appOf(t), l = app.read(ledgerProvider);
      final gid = await l.createGroup(name: 'Office', kind: GroupKind.other, currency: 'INR');
      // As if somebody else had invited her.
      await app.read(storeProvider).commit([
        EditDoc('groups/$gid', {
          'members.zz': const Member(id: 'zz', name: 'Zoya Khan', uid: 'zoya').toMap(),
          'uids': const ArrayAdd(['zoya']),
        }),
      ]);
    });
    await settle(t);
  }

  testWidgets('8a a friend typed by name is that friend', (t) async {
    await openApp(t);
    await addZoya(t);
    await go(t, '/private/add');
    await t.enterText(box(0), '250');
    await tap(t, find.text('Who?'));
    await t.enterText(find.byType(EditableText).last, 'Zoya Khan');
    await settle(t);
    await t.tap(find.text('Done'));
    await settle(t);
    await tap(t, find.text('Save'), frames: 12);
    router(t).go('/friends');
    await settle(t);
    expect(find.text('Zoya Khan'), findsOneWidget);
    await closeApp(t);
  });
  testWidgets('8b and in a typed sentence', (t) async {
    await openApp(t);
    await addZoya(t);
    await go(t, '/private/add', extra: Prefill(quick: readQuickAdd(appOf(t).read, 'lent 500 to zoya')));
    await tap(t, find.text('Save'), frames: 12);
    expect(who(t, 'Zoya').uid, 'zoya');
    await closeApp(t);
  });
  testWidgets('what came from a typed sentence is asked about too', (t) async {
    await openApp(t, demo: true);
    for (final (words, path) in [('lent 500 to ravi', '/private/add'), ('dinner 1200 with ravi', '/add')]) {
      await go(t, path, extra: Prefill(quick: readQuickAdd(appOf(t).read, words)));
      await t.binding.handlePopRoute();
      await settle(t);
      await tap(t, find.text('Leave'));
      expect(find.byType(LoanEditor), findsNothing);
    }
    await closeApp(t);
  });
  testWidgets('8c trying again makes nobody twice', (t) async {
    await openApp(t);
    await go(t, '/private/add');
    await t.enterText(box(0), '250');
    await tap(t, find.text('₹').first);
    await t.tap(find.text('US dollar'));
    await settle(t);
    await tap(t, find.text('New'));
    await t.enterText(find.byType(EditableText).last, 'Dev');
    await settle(t);
    await t.tap(find.text('Done'));
    await settle(t);
    await tap(t, find.text('More options'));
    await tap(t, find.text('Show Dev too'));
    for (var i = 0; i < 3; i++) {
      await tap(t, find.text('Save and show Dev'), frames: 14);
    }
    expect(find.text('Go online to get the exchange rate'), findsOneWidget);
    final app = appOf(t);
    expect([...app.read(peopleProvider), ...app.read(groupsProvider)], isEmpty);
    await closeApp(t);
  });

  testWidgets('9a two quick presses pay once', (t) async {
    await openApp(t, demo: true);
    final goa = group(t, 'Goa trip'), d = book(t, goa).myDebts.first;
    await go(t, '/groups/${goa.id}/settle?from=${d.from}&to=${d.to}&amount=${d.amount}');
    await t.tap(find.text('Mark as paid'));
    await t.tap(find.text('Mark as paid'), warnIfMissed: false);
    await settle(t, frames: 14);
    expect(
      [
        for (final e in book(t, goa).entries)
          if (!e.isExpense) e.amount,
      ],
      [d.amount],
    );
    await closeApp(t);
  });
  testWidgets('9b what the friend has marked already is not paid again', (t) async {
    await openApp(t, demo: true);
    final goa = group(t, 'Goa trip'), d = book(t, goa).myDebts.first;
    await go(t, '/groups/${goa.id}/settle?from=${d.from}&to=${d.to}&amount=${d.amount}');
    await t.runAsync(
      () => appOf(t).read(ledgerProvider).recordPayment(goa, from: d.from, to: d.to, amount: d.amount, date: today()),
    );
    await settle(t);
    await tap(t, find.text('Mark as paid'), frames: 14);
    expect(book(t, goa).settledNet[d.from], 0);
    await closeApp(t);
  });

  testWidgets("10a the phone's back button asks before a note is lost", (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 400, ago: 10)]);
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    await t.enterText(box(1), 'He paid at the market');
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.text('Leave without saving?'), findsOneWidget);
    await closeApp(t);
  });
  testWidgets('10b so does the bar of the website', (t) async {
    await openApp(t, phone: const Phone(Size(1280, 860), bars: false), demo: true);
    await go(t, '/private/add');
    await t.enterText(box(0), '1000');
    await settle(t);
    await t.tap(find.text('Groups').first);
    await settle(t);
    expect(find.text('Leave without saving?'), findsOneWidget);
    expect(find.byType(LoanEditor), findsOneWidget);
    await closeApp(t);
  });
  testWidgets('10d what was left through the bar is not in the browser history', (t) async {
    final told = <(String, bool)>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
      if (call.arguments case {'uri': final String uri, 'replace': final bool replace}) told.add((uri, replace));
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, null));
    await openApp(t, phone: const Phone(Size(1280, 860), bars: false), demo: true);
    await go(t, '/groups/new');
    await tap(t, find.text('Friends').first);
    expect(told.last, ('/friends', false), reason: 'nothing was written, so it is a page like any other');
    await go(t, '/groups/new');
    await t.enterText(box(0), 'Goa');
    await settle(t);
    await tap(t, find.text('Friends').first);
    await tap(t, find.text('Leave'));
    expect(told.last, ('/friends', true));
    await closeApp(t);
  });

  testWidgets('10c what was typed is still there after the lock', (t) async {
    await openApp(t, demo: true, settings: {'lock': 'privateOnly'});
    appOf(t).read(unlockedProvider.notifier).set(true);
    await settle(t);
    await go(t, '/private/add');
    await t.enterText(box(0), '250');
    await tap(t, find.text('Ravi'));
    await tap(t, find.text('Lent'));
    expect(find.text('Paid back'), findsOneWidget);
    // What happens after half a minute in another app.
    appOf(t).read(unlockedProvider.notifier).set(false);
    await settle(t);
    expect(find.text('Paid back'), findsNothing, reason: 'the menu is part of the page');
    expect(find.text('Ravi').hitTestable(), findsNothing);
    appOf(t).read(unlockedProvider.notifier).set(true);
    await settle(t);
    expect(amount(t), '250');
    await closeApp(t);
  });

  testWidgets('11a a payment says nothing about personal debts', (t) async {
    await openApp(t, demo: true);
    final meena = who(t, 'Meena'), flat = group(t, 'Flat 402');
    await go(t, '/people/p-${meena.id}');
    await tap(t, find.text("I've paid"), frames: 12);
    expect(book(t, flat).entries.firstWhere((e) => !e.isExpense).note, isNull);
    await closeApp(t);
  });
  testWidgets('11b interest between two others is only for them', (t) async {
    await openApp(t, demo: true);
    final flat = group(t, 'Flat 402');
    String id(String name) => flat.active.firstWhere((m) => m.name.startsWith(name)).id;
    await t.runAsync(
      () => appOf(t)
          .read(ledgerProvider)
          .saveEntry(
            flat,
            Entry(
              id: '',
              groupId: flat.id,
              kind: EntryKind.expense,
              title: 'New fridge',
              amount: 3000000,
              currency: 'INR',
              date: addMonths(today(), -3),
              paid: {id('Meena'): 3000000},
              owed: {id('Kabir'): 3000000},
              terms: Terms(freeUntil: addMonths(today(), -2), rate: 2),
            ),
          ),
    );
    await settle(t);
    await go(t, '/groups/${flat.id}');
    await t.tap(find.text('Balances'));
    await settle(t);
    expect(find.textContaining('interest'), findsNothing);
    await tap(t, find.textContaining('Kabir → Meena'));
    expect(find.text('with interest'), findsNothing);
    await closeApp(t);
  });

  testWidgets('a friend with two currencies sees the exact sum of each', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 700, ago: 3), loan(p.id, LoanKind.lent, 20, cur: 'USD', ago: 2)]);
    for (final path in ['/people/p-${p.id}', '/private/${p.id}']) {
      await go(t, path);
      expect(find.textContaining(RegExp(r'^(\$20 \+ ₹700|₹700 \+ \$20)$')), findsOneWidget, reason: path);
    }
    // One each way.
    await write(t, [loan(p.id, LoanKind.borrowed, 1500, ago: 1)]);
    for (final path in ['/people/p-${p.id}', '/private/${p.id}']) {
      router(t).go(path);
      await settle(t);
      expect([find.text(r'$20').evaluate().length, find.text('₹800').evaluate().length], everyElement(greaterThan(0)));
    }
    await closeApp(t);
  });

  testWidgets('13 a reminder names all of it', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 700, ago: 3), loan(p.id, LoanKind.lent, 20, cur: 'USD', ago: 2)]);
    await go(t, '/private/${p.id}');
    await tap(t, find.text('Remind'));
    final said = t.widget<EditableText>(find.byType(EditableText).last).controller.text;
    expect(said, allOf(contains('₹700'), contains(r'$20')));
    await closeApp(t);
  });

  test('12 a huge amount is added up', () async {
    Future<String> settles(int amount, {bool simplify = true, String currency = 'INR', double rate = 1}) async {
      final port = ReceivePort();
      final iso = await Isolate.spawn((SendPort p) {
        final g = Group(
          id: 'g',
          name: 'G',
          kind: GroupKind.trip,
          currency: 'INR',
          simplify: simplify,
          uids: const ['u'],
          members: const {
            'a': Member(id: 'a', name: 'A', uid: 'u'),
            'b': Member(id: 'b', name: 'B'),
          },
        );
        p.send(
          '${GroupBook(g, [
            Entry(id: '1', groupId: 'g', kind: EntryKind.payment, title: 'Payment', amount: amount, currency: currency, rate: rate, date: today(), paid: {'a': amount}, owed: {'b': amount}),
          ], 'u').debts}',
        );
      }, port.sendPort);
      final r = await port.first.timeout(const Duration(seconds: 5), onTimeout: () => 'still counting after 5 seconds');
      iso.kill(priority: Isolate.immediate);
      return '$r';
    }

    expect(await settles(400000000, simplify: false), '[b→a 400000000]');
    expect([
      await settles(4000000000, simplify: false),
      await settles(500000000, currency: 'USD', rate: 92.4),
    ], everyElement(startsWith('[b→a')));
  });

  testWidgets('the page before showing a debt says what the friend will get', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [
      loan(
        p.id,
        LoanKind.lent,
        5000,
        ago: 2,
        note: 'Books',
        terms: Terms(freeUntil: addDays(today(), 30), rate: 8),
      ),
    ]);
    await go(t, '/private/${p.id}/show');
    expect(find.text('Keep the 5% a month'), findsOneWidget);
    expect(find.textContaining('then 5% a month'), findsOneWidget);
    expect(find.textContaining('8%'), findsNothing);
    // Without it nothing is said about any interest.
    await tap(t, find.text('Keep the 5% a month'));
    expect(find.textContaining('then 5% a month'), findsNothing);
    await closeApp(t);
  });

  testWidgets('a part of a personal debt can be paid from the page about a friend', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 3500, ago: 5)]);
    await go(t, '/people/p-${p.id}');
    await tap(t, find.text('Part paid'));
    expect(find.byType(LoanEditor), findsOneWidget);
    expect(find.text('Got back'), findsOneWidget);
    expect(amount(t), '3,500');
    router(t).pop();
    await settle(t);

    // With shared bills as well, it asks which of them it was for.
    await t.runAsync(() async {
      final l = appOf(t).read(ledgerProvider);
      final g = await l.loadGroup(await l.directWith(p, const []));
      await l.showNew(
        person: p,
        group: g,
        loan: loan(p.id, LoanKind.lent, 300, note: 'Taxi'),
      );
    });
    await settle(t);
    await tap(t, find.text('Part paid'));
    expect(find.text('What was it for?'), findsOneWidget);
    expect(find.text('No group'), findsWidgets);
    await tap(t, find.text('Personal').last);
    expect(amount(t), '3,500');
    await closeApp(t);
  });

  testWidgets('a deleted personal entry can come back later, one that was made public cannot', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [
      loan(p.id, LoanKind.lent, 500, ago: 9, note: 'Shoes'),
      loan(p.id, LoanKind.lent, 80, ago: 7, note: 'Tea'),
    ]);
    Loan saved(String note) => appOf(t).read(allLoansProvider).value!.firstWhere((l) => l.note == note);
    await go(t, '/private/${p.id}');
    expect(find.textContaining('deleted'), findsNothing);

    // The tea is made public. That is no way to lose it, nor to count it twice.
    await go(t, '/private/${p.id}/show');
    await tap(t, find.text('Shoes'));
    await tap(t, find.text('Show Dev'));
    await tap(t, find.text('Show it'), frames: 14);
    expect(saved('Tea').shownIn, isNotNull);
    await go(t, '/private/loan/${saved('Tea').id}');
    expect(find.text('Public now'), findsOneWidget);
    expect(find.text('Save'), findsNothing);

    await t.runAsync(() => appOf(t).read(ledgerProvider).setLoanDeleted(saved('Shoes'), true));
    await settle(t);
    router(t).go('/private/${p.id}');
    await settle(t);
    expect(personal(t, p) ?? const {}, isEmpty);
    await tap(t, find.text('1 deleted'));
    expect(find.text('Shoes'), findsOneWidget);
    expect(find.text('Tea'), findsNothing);
    await tap(t, find.text('Restore'));
    expect(personal(t, p), {'INR': 50000});
    expect(find.text('Nothing deleted'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('too much is only what goes beyond the debt', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 3500, ago: 5)]);
    await go(t, '/private/add', extra: Prefill(personId: p.id));
    await t.enterText(box(0), '700');
    await settle(t);
    expect(find.text('₹4,200 in all'), findsOneWidget);
    Future<void> turn(String from, String to) async {
      await tap(t, find.text(from).first);
      await t.tap(find.text(to).last);
      await settle(t);
    }

    // Nothing to pay back that way round, so it goes on top as well.
    await turn('Lent', 'Paid back');
    expect(find.text('₹4,200 in all'), findsOneWidget);
    await turn('Paid back', 'Got back');
    expect(find.text('₹2,800 left'), findsOneWidget);
    await t.enterText(box(0), '3600');
    await settle(t);
    expect(find.text('₹100 too much'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets("the browser's back button asks as well", (t) async {
    await openApp(t, phone: const Phone(Size(1280, 860), bars: false), demo: true);
    await go(t, '/private/add');
    await t.enterText(box(0), '1000');
    await settle(t);
    Future<void> back() async {
      unawaited(router(t).routeInformationProvider.didPushRouteInformation(RouteInformation(uri: Uri.parse('/'))));
      await settle(t);
    }

    await back();
    await tap(t, find.text('Keep editing'));
    expect(amount(t), '1,000');
    // Going back twice is a way to stay, not two questions.
    await back();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await back();
    expect(find.text('Leave without saving?'), findsNothing);
    expect(amount(t), '1,000');
    // A sheet that is open goes with its page.
    await tap(t, find.text('Due date'));
    expect(find.text('When is it due?'), findsOneWidget);
    await back();
    await tap(t, find.text('Leave'));
    expect(find.byType(LoanEditor), findsNothing);
    expect(find.text('When is it due?'), findsNothing);
    await closeApp(t);
  });

  testWidgets('every page with something typed asks, also two on top of each other', (t) async {
    await openApp(t, demo: true);
    final flat = group(t, 'Flat 402'), d = book(t, flat).myDebts.first;
    Future<void> asks() async {
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text('Leave without saving?'), findsOneWidget);
      await tap(t, find.text('Leave'));
      expect(find.text('Leave without saving?'), findsNothing);
    }

    await go(t, '/groups/${flat.id}/settle?from=${d.from}&to=${d.to}');
    await tap(t, find.text('Another amount'));
    await t.enterText(box(0), '12');
    await settle(t);
    await asks();

    // Nothing was typed, so nothing is asked.
    await go(t, '/groups/${flat.id}/settle?from=${d.from}&to=${d.to}');
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.text('Leave without saving?'), findsNothing);
    expect(find.text('Mark as paid'), findsNothing);

    // Back from a page on top of it, to the form itself or to one in between, leaves nothing.
    router(t).go('/friends');
    await settle(t);
    await go(t, '/private/add');
    await t.enterText(box(0), '12');
    await settle(t);
    final info = router(t).routeInformationProvider, form = info.value;
    await go(t, '/settings');
    final settings = info.value;
    await go(t, '/search');
    for (final (to, path) in [(settings, '/settings'), (form, '/private/add')]) {
      unawaited(info.didPushRouteInformation(to));
      await settle(t);
      expect(find.text('Leave without saving?'), findsNothing);
      expect(router(t).state.uri.path, path);
    }
    expect(amount(t), '12');
    await asks();

    // The browser can go back several pages at once, over the one that asks.
    router(t).go('/friends');
    await settle(t);
    await go(t, '/private/add');
    await t.enterText(box(0), '12');
    await settle(t);
    await go(t, '/settings');
    unawaited(router(t).routeInformationProvider.didPushRouteInformation(RouteInformation(uri: Uri.parse('/friends'))));
    await settle(t);
    await tap(t, find.text('Leave'));
    expect(router(t).state.uri.path, '/friends');
    expect(find.byType(LoanEditor), findsNothing);

    // Names for a group that aren't added yet. Once they are, it's quiet again.
    await go(t, '/groups/${flat.id}/invite');
    await t.enterText(box(0), 'Zoya');
    await settle(t);
    await asks();
    await go(t, '/groups/${flat.id}/invite');
    await t.enterText(box(0), 'Zoya');
    await settle(t);
    await tap(t, find.widgetWithText(FilledButton, 'Add'), frames: 12);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.text('Leave without saving?'), findsNothing);

    await go(t, '/groups/new');
    await t.enterText(box(0), 'Football');
    await settle(t);
    await go(t, '/private/add');
    await t.enterText(box(0), '12');
    await settle(t);
    expect(find.byType(LoanEditor), findsOneWidget);
    await asks();
    expect(find.byType(LoanEditor), findsNothing);
    expect(find.text('Create group'), findsOneWidget);
    await asks();
    expect(find.text('Create group'), findsNothing);
    await closeApp(t);
  });

  testWidgets('a note half written in its sheet is asked about too', (t) async {
    await openApp(t, demo: true);
    final goa = group(t, 'Goa trip'), d = book(t, goa).myDebts.first;
    await go(t, '/groups/${goa.id}/settle?from=${d.from}&to=${d.to}');
    await tap(t, find.text('Note'));
    await t.enterText(find.byType(EditableText).last, 'the rest on Friday');
    await settle(t);
    unawaited(router(t).routeInformationProvider.didPushRouteInformation(RouteInformation(uri: Uri.parse('/'))));
    await settle(t);
    await tap(t, find.text('Keep editing'));
    expect(find.text('the rest on Friday'), findsWidgets);
    expect(find.text('Done'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('what they wrote down meanwhile is not written down again', (t) async {
    await openApp(t, phone: const Phone(Size(392, 1300)));
    final p = await person(t, 'Bela');
    late Group g;
    late String me, her;
    await t.runAsync(() async {
      final l = appOf(t).read(ledgerProvider);
      await l.editPerson(p, open: true);
      g = await l.loadGroup(await l.directWith(p, const []));
      me = g.memberOf('local')!.id;
      her = g.members.keys.firstWhere((k) => k != me);
      await l.showNew(person: p, group: g, loan: loan(p.id, LoanKind.lent, 1000, ago: 9));
    });
    await settle(t);
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    expect(amount(t), '1,000');
    // Keeping it to yourself is no payment of hers. Nothing personal is open, so what was
    // filled in goes with the switch, and comes back with it.
    for (final sum in ['', '1,000']) {
      await tap(t, find.text('Show Bela too'));
      expect(amount(t), sum);
      expect(find.text('Paid already'), findsNothing);
    }
    await t.runAsync(
      () => appOf(t).read(ledgerProvider).recordPayment(g, from: her, to: me, amount: 100000, date: today()),
    );
    await settle(t);
    expect(amount(t), '');
    expect(find.text('Paid already'), findsOneWidget);
    await tap(t, find.text('Save and show Bela'), frames: 14);
    expect(find.text('Enter an amount'), findsOneWidget);
    expect(book(t, g).mine, 0, reason: 'she paid once');
    await closeApp(t);
  });

  testWidgets('the options stay open while a friend is let in and out', (t) async {
    await openApp(t, phone: const Phone(Size(392, 1300)));
    final p = await person(t, 'Bela');
    await go(t, '/private/add', extra: Prefill(personId: p.id));
    await t.enterText(box(0), '300');
    await settle(t);
    await tap(t, find.text('More options'));
    final row = t.getSize(find.text('Due date')).height;
    var at = t.getCenter(find.text('Show Bela too')).dy;
    for (final open in [true, false]) {
      await tap(t, find.text('Show Bela too'), frames: 10);
      expect(find.text('Due date'), open ? findsNothing : findsOneWidget);
      expect(find.text('Photo or screenshot'), findsOneWidget);
      final now = t.getCenter(find.text('Show Bela too')).dy;
      expect((now - at).abs(), inInclusiveRange(row, 80), reason: 'only the row above it comes and goes');
      at = now;
    }
    expect(amount(t), '300', reason: 'typed, so it stays');
    await closeApp(t);
  });

  testWidgets('the keyboard goes once an amount is filled in, and comes back for another', (t) async {
    await openApp(t);
    final p = await person(t, 'Bela');
    await write(t, [loan(p.id, LoanKind.lent, 700, ago: 3)]);
    bool typing() => t.widget<EditableText>(box(0)).focusNode.hasFocus && t.testTextInput.isVisible;
    await go(t, '/private/add', extra: Prefill(personId: p.id));
    expect(typing(), isTrue);
    await tap(t, find.text('Lent'));
    await t.tap(find.text('Got back').last);
    await settle(t);
    expect((amount(t), typing()), ('700', false));
    await tap(t, find.text('Another'));
    expect((amount(t), typing()), ('', true));
    await closeApp(t);
  });

  testWidgets('only what is owed has a colour', (t) async {
    // The website has both sides, also the one without anybody.
    await openApp(t, phone: const Phone(Size(1440, 900), bars: false));
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 450)]);
    final sums = [
      for (final m in t.widgetList<RollingMoney>(
        find.descendant(of: find.byType(BalancesTile), matching: find.byType(RollingMoney)),
      ))
        (m.minor, m.style?.color),
    ];
    final c = t.element(find.byType(Shell)).c;
    expect(sums.take(2), [(0, c.muted), (45000, c.jade)]);
    await closeApp(t);
  });

  testWidgets('getting back what was never written down is too much', (t) async {
    await openApp(t);
    final p = await person(t, 'Bela');
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    await t.enterText(box(0), '650');
    await settle(t);
    expect(find.text('₹650 too much'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('the sheet for adding goes back down', (t) async {
    await openApp(t, demo: true);
    unawaited(showQuickAdd(t.element(find.byType(Shell))));
    await settle(t);
    final sheet = find.byType(SheetBody), was = t.getRect(sheet).top;
    await t.tap(find.text('Shared bill'));
    var lowest = was;
    for (var i = 0; i < 20 && sheet.evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 16));
      if (sheet.evaluate().isNotEmpty) lowest = t.getRect(sheet).top;
    }
    expect(lowest, greaterThan(was + 100));
    expect(sheet, findsNothing);
    await closeApp(t);
  });

  testWidgets('what pays back something personal stays personal, whatever day it was', (t) async {
    await openApp(t);
    final p = await person(t, 'Bela');
    await t.runAsync(() => appOf(t).read(ledgerProvider).editPerson(p, open: true));
    await write(t, [loan(p.id, LoanKind.lent, 500, ago: 20), loan(p.id, LoanKind.borrowed, 800, ago: 5)]);
    await go(
      t,
      '/private/add',
      extra: Prefill(personId: p.id, kindName: 'gotBack'),
    );
    await tap(t, find.text('Today'));
    final day = addDays(today(), -10);
    if (day.month != today().month) await tap(t, find.byTooltip('Previous month'));
    await t.tap(find.text('${day.day}').last);
    await settle(t);
    await t.tap(find.text('OK'));
    await settle(t);
    expect(amount(t), '500');
    expect(find.textContaining('Save and show'), findsNothing);
    await tap(t, find.text('Save'), frames: 12);
    expect(
      [personal(t, p), shared(t, p)],
      [
        {'INR': -80000},
        anyOf(isNull, isEmpty),
      ],
    );
    await closeApp(t);
  });

  testWidgets('something older can still be shown after only the sum was', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 1000, ago: 20)]);
    await go(t, '/private/${p.id}/show');
    await tap(t, find.textContaining('Only show the sum'));
    await tap(t, find.text('Show it'), frames: 14);
    await write(t, [loan(p.id, LoanKind.lent, 300, ago: 5, note: 'Taxi')]);
    router(t).go('/private/${p.id}');
    await settle(t);
    await tap(t, find.text('Make public'));
    expect(find.text('Taxi'), findsOneWidget);
    expect(find.text('₹1,000'), findsNothing, reason: 'that is there already');
    await closeApp(t);
  });

  testWidgets('interest of your own is taken off the sum', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [
      loan(p.id, LoanKind.lent, 5000, ago: 100),
      loan(p.id, LoanKind.borrowed, 1000, ago: 99, terms: Terms(freeUntil: addDays(today(), -99), rate: 3)),
    ]);
    await go(t, '/private/${p.id}');
    expect(find.textContaining(RegExp(r'^Less ₹\d+ interest$')), findsOneWidget);
    expect(find.textContaining('With ₹'), findsNothing);
    await closeApp(t);
  });

  testWidgets('new names in one form have the faces they keep', (t) async {
    await openApp(t, demo: true);
    await go(t, '/groups/new');
    await t.enterText(box(0), 'Football');
    const names = ['Zoya', 'Leela', 'Hari', 'Uma'];
    String face(String name) =>
        '${t.widget<Image>(find.descendant(of: find.byWidgetPredicate((w) => w is Avatar && w.name == name).first, matching: find.byType(Image))).image}';
    final typed = <String>[];
    for (final n in names) {
      await t.enterText(box(1), n);
      await settle(t, frames: 2);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await settle(t, frames: 2);
      typed.add(face(n));
      // Nobody changes because of the next one.
      expect([for (final n in names.take(typed.length)) face(n)], typed);
    }
    expect(typed.toSet(), hasLength(4), reason: 'four people, four faces');
    await tap(t, find.text('Create group'), frames: 14);
    final kept = appOf(t).read(figuresProvider);
    expect(typed, [for (final n in names) contains('people/${kept[figureKey(n)]}.webp')]);
    await closeApp(t);
  });

  testWidgets('a sum of several bills has the name of none of them', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    late Group g;
    Future<void> add(LoanKind kind, num sum, String note, int ago) async {
      await t.runAsync(() async {
        final l = appOf(t).read(ledgerProvider);
        g = await l.loadGroup(await l.directWith(p, appOf(t).read(groupsProvider)));
        await l.showNew(
          person: p,
          group: g,
          loan: loan(p.id, kind, sum, note: note, ago: ago),
        );
      });
      await settle(t);
    }

    String? note() => standingNote(appOf(t).read(standingsProvider(Kind.all)).owed.single)?.$1;
    await add(LoanKind.lent, 5000, 'Phone repair', 9);
    expect(note(), 'Phone repair');
    await add(LoanKind.lent, 1200, 'Concert ticket', 8);
    expect(note(), '2 bills');
    // What was settled before has nothing to do with it.
    await add(LoanKind.gotBack, 6200, '', 7);
    await add(LoanKind.lent, 90, 'Tea', 6);
    expect(note(), 'Tea');
    // The same for what only you see.
    final q = await person(t, 'Sana');
    await write(t, [loan(q.id, LoanKind.lent, 200, note: 'Pens'), loan(q.id, LoanKind.lent, 100, note: 'Ink')]);
    final sana = appOf(t).read(standingsProvider(Kind.personal)).owed.single;
    expect(standingNote(sana)?.$1, 'Personal');
    await closeApp(t);
  });

  testWidgets('what opens under a name comes out from behind the bar', (t) async {
    await openApp(t, demo: true, phone: const Phone(Size(390, 844)));
    final bar = t.getRect(find.text('Activity').last).top - 14;
    // The last one that can be seen above the bar.
    final names = find.textContaining(RegExp(r'^(Ravi|Arjun|Kabir|Sana|Dev|Tara|Meena|Imran)'));
    final rows = [
      for (final e in names.evaluate())
        if (t.getRect(find.byElementPredicate((x) => x == e)) case final r when r.bottom < bar && r.top > 300) (r, e),
    ]..sort((a, b) => a.$1.top.compareTo(b.$1.top));
    // Up high there's room below, so nothing moves.
    double at() => Scrollable.of(rows.first.$2).position.pixels;
    expect(at(), 0);
    await t.tapAt(rows.first.$1.center);
    await settle(t, frames: 12);
    expect(find.text('They paid').evaluate().length + find.text("I've paid").evaluate().length, 1);
    expect(at(), lessThan(20));
    await t.tapAt(rows.first.$1.center);
    await settle(t, frames: 12);
    await t.tapAt(rows.last.$1.center);
    await settle(t, frames: 12);
    expect(t.getRect(find.text('They paid')).bottom, lessThan(bar));
    await closeApp(t);
  });

  testWidgets('on a laptop every face in sight can be pressed', (t) async {
    await openApp(t, demo: true, phone: const Phone(Size(1280, 860), bars: false));
    for (final n in 'Om Lata Farah Nikhil Zoya Uma Yash Ira Neel Asha Bina Chetan Esha Gita Hari Jay'.split(' ')) {
      await person(t, n);
    }
    await go(t, '/private/add');
    final faces = find.descendant(of: find.byType(FaceRow), matching: find.byType(Avatar));
    int seen() => faces.evaluate().length;
    final before = seen();
    expect(before, greaterThan(10));
    for (final face in [faces.first, faces.last]) {
      await t.tap(face);
      await settle(t);
      expect(find.text('Who?'), findsNothing);
    }
    // The rest is one press away.
    await tap(t, find.text('More'));
    expect(seen(), greaterThan(before));
    await t.tap(faces.last);
    await settle(t);
    expect(t.takeException(), isNull);
    await closeApp(t);
  });

  testWidgets('the bar of the website fits with large text', (t) async {
    for (final scale in [1.0, 1.3, 1.6]) {
      await openApp(t, demo: true, phone: Phone(const Size(1100, 800), bars: false, text: scale));
      await settle(t, frames: 30);
      for (final path in ['/', '/friends', '/groups', '/activity']) {
        router(t).go(path);
        await settle(t);
        final settings = t.getRect(find.byTooltip('Settings'));
        await t.tapAt(settings.center);
        await settle(t);
        expect(find.text('Look'), findsOneWidget, reason: '$path at $scale');
      }
      await closeApp(t);
    }
  });

  testWidgets('a new friend keeps the face they have on the debt page', (t) async {
    await openApp(t, demo: true);
    final before = appOf(t).read(figuresProvider);
    await go(t, '/private/add');
    await tap(t, find.text('Who?'));
    await t.enterText(find.byType(EditableText).last, 'Zoya');
    await settle(t);
    await t.tap(find.text('Done'));
    await settle(t);
    await t.enterText(box(0), '40');
    await settle(t);
    final face = find.byWidgetPredicate((w) => w is Avatar && w.name == 'Zoya');
    final typed = '${t.widget<Image>(find.descendant(of: face.first, matching: find.byType(Image))).image}';
    await tap(t, find.text('Save'), frames: 14);
    final kept = appOf(t).read(figuresProvider);
    expect(typed, contains('people/${kept['zoya']}.webp'));
    // Somebody only others know by that name isn't changed by any of this.
    expect(figureFor('R. Kumar', kept), figureFor('R. Kumar', before));
    await closeApp(t);
  });

  testWidgets('a write-off stays on its side when something older is added later', (t) async {
    await openApp(t);
    final p = await person(t, 'Dev');
    await write(t, [loan(p.id, LoanKind.lent, 500, ago: 20)]);
    await go(t, '/private/${p.id}');
    await tap(t, find.text('Write off'));
    await tap(t, find.widgetWithText(FilledButton, 'Write off'), frames: 14);
    expect(personal(t, p), isEmpty);
    // From before that, only remembered now: it's what is left between them.
    await write(t, [loan(p.id, LoanKind.borrowed, 800, ago: 10)]);
    expect(personal(t, p), {'INR': -80000});
    // The other way round, with "Only show the sum".
    final q = await person(t, 'Sana');
    await write(t, [loan(q.id, LoanKind.borrowed, 300, ago: 20)]);
    await go(t, '/private/${q.id}/show');
    await tap(t, find.textContaining('Only show the sum'));
    await tap(t, find.text('Show it'), frames: 14);
    await write(t, [loan(q.id, LoanKind.lent, 1000, ago: 10)]);
    expect(
      [personal(t, q), shared(t, q)],
      [
        {'INR': 100000},
        {'INR': -30000},
      ],
    );
    await closeApp(t);
  });

  test('all of it on an earlier day', () {
    LoanEvent ev(String id, LoanKind kind, num sum, int ago, {double? rate}) => LoanEvent(
      id: id,
      kind: kind,
      amount: (sum * 100).round(),
      date: addDays(today(), -ago),
      terms: rate == null ? null : Terms(freeUntil: addDays(today(), -ago), rate: rate),
      order: int.parse(id),
    );
    final day = addDays(today(), -20);
    int left(List<LoanEvent> all, LoanKind kind, int sum) =>
        summariseLoans([...all, ev('99', kind, sum / 100, 20)], 'INR').balance;

    // What was paid since is counted.
    final plain = [ev('1', LoanKind.lent, 1000, 90), ev('2', LoanKind.gotBack, 300, 10)];
    expect(openOn(plain, 'INR', day), 70000);
    final rent = ev('1', LoanKind.lent, 10000, 100, rate: 5);
    for (final all in [
      [rent],
      [rent, ev('2', LoanKind.gotBack, 4000, 10)],
      [rent, ev('2', LoanKind.lent, 2000, 50), ev('3', LoanKind.gotBack, 500, 30)],
      // Both lent each other something.
      [rent, ev('2', LoanKind.borrowed, 4000, 50)],
    ]) {
      final now = summariseLoans(all, 'INR').balance, then = openOn(all, 'INR', day);
      expect(then, lessThan(now));
      expect(left(all, LoanKind.gotBack, then), 0);
    }
    // What came back since may have been for something lent since.
    for (final (lent, back) in [(500, 500), (1500, 1500), (500, 200)]) {
      final all = [
        ev('1', LoanKind.lent, 1000, 90),
        ev('2', LoanKind.lent, lent, 10),
        ev('3', LoanKind.gotBack, back, 5),
      ];
      expect(openOn(all, 'INR', day), 100000);
    }
    expect(
      openOn(
        [ev('1', LoanKind.lent, 1000, 90), ev('2', LoanKind.lent, 500, 10), ev('3', LoanKind.gotBack, 800, 5)],
        'INR',
        day,
      ),
      70000,
    );
    final both = [rent, ev('2', LoanKind.borrowed, 4000, 50), ev('3', LoanKind.gotBack, 1000, 10)];
    expect(left(both, LoanKind.gotBack, openOn(both, 'INR', day)), 0);
    // A loan that came later stays open, however much was lent both ways.
    for (final all in [
      [rent],
      [rent, ev('2', LoanKind.borrowed, 4000, 50)],
    ]) {
      final later = [...all, ev('5', LoanKind.lent, 60, 5)];
      expect(openOn(later, 'INR', day), openOn(all, 'INR', day));
      expect(left(later, LoanKind.gotBack, openOn(later, 'INR', day)), 6000);
    }
    // Before there was anything there is nothing to pay.
    expect(openOn([rent], 'INR', addDays(today(), -120)), 0);
    final mine = [ev('1', LoanKind.borrowed, 10000, 100, rate: 5)];
    expect(openOn(mine, 'INR', day), lessThan(0));
    expect(left(mine, LoanKind.paidBack, -openOn(mine, 'INR', day)), 0);
  });

  /// A group of three with a bill in it, and the page to change that bill.
  Future<(Group, Entry)> editing(WidgetTester t, SplitSpec Function(List<String> ids) split, {String id = ''}) async {
    await openApp(t);
    final ledger = appOf(t).read(ledgerProvider);
    final (g, e) = (await t.runAsync(() async {
      final gid = await ledger.createGroup(
        name: 'Flat',
        kind: GroupKind.home,
        currency: 'INR',
        members: const [NewMember('Ravi'), NewMember('Priya')],
      );
      final g = await ledger.loadGroup(gid);
      final ids = [
        g.memberOf(Me.guestUid)!.id,
        for (final m in g.active)
          if (m.uid == null) m.id,
      ];
      final spec = split(ids);
      final bill = Entry(
        id: id,
        groupId: gid,
        kind: EntryKind.expense,
        title: 'Dinner',
        amount: 10000,
        currency: 'INR',
        date: today(),
        paid: {ids.first: 10000},
        // As the form for a new bill does it.
        owed: computeSplit(10000, 'INR', spec, seedKey: 'Dinner').owed,
        split: spec,
      );
      final saved = await ledger.saveEntry(g, bill);
      return (g, Entry.from(gid, (await appOf(t).read(storeProvider).read('groups/$gid/entries/$saved'))!));
    }))!;
    await settle(t);
    await go(t, '/groups/${g.id}/e/${e.id}/edit');
    return (g, e);
  }

  Future<(Entry, List<Activity>)> after(WidgetTester t, Entry e) async => (await t.runAsync(() async {
    final store = appOf(t).read(storeProvider);
    return (
      Entry.from(e.groupId, (await store.read('groups/${e.groupId}/entries/${e.id}'))!),
      [for (final d in await store.readAll('groups/${e.groupId}/activity')) Activity.from(e.groupId, d)],
    );
  }))!;

  testWidgets('a bill that is saved without a change keeps its odd paisa where it is', (t) async {
    // Going by this ID it would be somebody else's.
    final id = ['a', 'b', 'c'].firstWhere((i) => stableHash(i) % 3 != stableHash('Dinner') % 3);
    final (_, bill) = await editing(t, SplitSpec.equally, id: id);
    expect(bill.owed.values.toList()..sort(), [3333, 3333, 3334]);
    expect(computeSplit(10000, 'INR', bill.split, seedKey: id).owed, isNot(bill.owed));
    await tap(t, find.text('Save'));
    var (now, history) = await after(t, bill);
    expect(now.owed, bill.owed);
    expect(history.where((a) => a.type == 'edited'), isEmpty);

    // Another name is all that changes then.
    await go(t, '/groups/${bill.groupId}/e/$id/edit');
    await t.enterText(find.widgetWithText(TextField, 'Dinner'), 'Supper');
    await tap(t, find.text('Save'));
    (now, history) = await after(t, bill);
    expect(now.title, 'Supper');
    expect(now.owed, bill.owed);
    expect(history.singleWhere((a) => a.type == 'edited').changes, ['Dinner \u2192 Supper']);
    await closeApp(t);
  });

  testWidgets('what somebody had less still has its minus when the bill is opened again', (t) async {
    final (_, bill) = await editing(
      t,
      (ids) => SplitSpec(mode: SplitMode.adjust, values: {ids[0]: 0, ids[1]: -2000, ids[2]: 500}),
    );
    expect(find.widgetWithText(TextField, '-20'), findsOne);
    expect(find.widgetWithText(TextField, '5'), findsOne);
    await tap(t, find.text('Save'));
    final (now, history) = await after(t, bill);
    expect(now.owed, bill.owed);
    expect(now.split.isSame(bill.split), isTrue);
    expect(history.where((a) => a.type == 'edited'), isEmpty);
    await closeApp(t);
  });
}

void group_(String name, void Function() body) => group(name, body);
