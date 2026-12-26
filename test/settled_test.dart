import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/ui/balances_tile.dart';
import 'package:splitlr/ui/expense_editor.dart';
import 'package:splitlr/ui/home.dart';
import 'package:splitlr/ui/kit.dart';
import 'package:splitlr/ui/shell.dart';
import 'package:splitlr/ui/wall_hero.dart';

import 'app.dart';

/// Where nothing is open the app says so once, in small words. Large letters are for amounts.
void main() {
  setUpAll(loadFonts);

  const phone = Phone(Size(392, 852)), laptop = Phone(Size(1440, 900), bars: false);
  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(Shell, skipOffstage: false)));
  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Shell, skipOffstage: false))).go(path);
    await settle(tester);
  }

  /// A trip with Ravi, with one dinner you paid for.
  Future<Group> trip(WidgetTester tester) async {
    final ledger = container(tester).read(ledgerProvider);
    final gid = await tester.runAsync(
      () => ledger.createGroup(
        name: 'Goa trip',
        kind: GroupKind.trip,
        currency: 'INR',
        members: const [NewMember('Ravi')],
      ),
    );
    await settle(tester);
    final book = container(tester).read(booksProvider).firstWhere((b) => b.group.id == gid), me = book.meId!;
    await tester.runAsync(
      () => ledger.saveEntry(
        book.group,
        Entry(
          id: '',
          groupId: gid!,
          kind: EntryKind.expense,
          title: 'Dinner',
          amount: 124000,
          currency: 'INR',
          date: DateTime(2026, 12, 22),
          paid: {me: 124000},
          owed: {for (final id in book.group.members.keys) id: 62000},
        ),
      ),
    );
    await settle(tester);
    return book.group;
  }

  Future<void> payBack(WidgetTester tester, Group g) async {
    final app = container(tester);
    final debt = app.read(booksProvider).firstWhere((b) => b.group.id == g.id).debts.single;
    await tester.runAsync(
      () => app
          .read(ledgerProvider)
          .recordPayment(g, from: debt.from, to: debt.to, amount: debt.amount, date: DateTime(2026, 12, 24)),
    );
    await settle(tester);
  }

  String ravi(WidgetTester tester) => container(tester).read(friendsProvider).firstWhere((f) => f.name == 'Ravi').key;

  for (final (where, device) in const [('phone', phone), ('website', laptop)]) {
    testWidgets('a friend you are even with takes one line on the $where', (tester) async {
      await openApp(tester, phone: device);
      final g = await trip(tester);
      await go(tester, '/people/${ravi(tester)}');
      expect(find.byType(QuietHero), findsNothing);
      expect(find.byType(device == phone ? PassWall : WallHero), findsOne);

      await payBack(tester, g);
      expect(find.byType(PassWall), findsNothing);
      expect(find.byType(WallHero), findsNothing);
      expect(tester.getSize(find.byType(QuietHero)).height, lessThan(90));
      final words = find.descendant(of: find.byType(QuietHero), matching: find.text('All settled'));
      expect(tester.getSize(words).height, lessThan(24));
      expect(find.bySemanticsLabel(device == phone ? 'All settled with Ravi' : 'Ravi\nAll settled'), findsOne);
      expect(find.bySemanticsLabel('Change the picture of Ravi'), findsOne);
      await closeApp(tester);
    });

    testWidgets('Home on the $where lists nothing when nothing is open', (tester) async {
      await openApp(tester, phone: device);
      final g = await trip(tester);
      await go(tester, '/');
      expect(find.byType(BalancesTile), findsOne);
      // The part that has the bill is on when it gets paid back.
      await tester.tap(find.descendant(of: find.byType(KindSwitch), matching: find.text('Groups')));
      await settle(tester);

      await payBack(tester, g);
      expect(find.byType(KindSwitch), findsNothing);
      expect(find.byType(BalancesTile), findsNothing);
      expect(find.text('₹0'), findsNothing);
      // It's about everything again, not only about groups.
      final words = find.descendant(of: find.byType(Headline), matching: find.text('All settled'));
      expect(words, findsOne);
      expect(tester.widget<Text>(words).style!.fontSize, lessThan(Type.headline.fontSize!));
      expect(find.text('Dinner'), findsWidgets);

      // Something new brings it back.
      await tester.runAsync(() => container(tester).read(ledgerProvider).addPerson('Kabir'));
      await settle(tester);
      expect(find.byType(BalancesTile), findsNothing, reason: 'only a name so far');
      final kabir = container(tester).read(peopleProvider).firstWhere((p) => p.name == 'Kabir');
      await tester.runAsync(
        () => container(tester)
            .read(ledgerProvider)
            .saveLoan(
              Loan(
                id: '',
                personId: kabir.id,
                kind: LoanKind.lent,
                amount: 50000,
                currency: 'INR',
                date: DateTime(2026, 12, 24),
              ),
            ),
      );
      await settle(tester);
      expect(find.byType(KindSwitch), findsOne);
      expect(find.text('Kabir'), findsOne);

      // What is hidden may not be settled, and the switch is the way to see it again.
      await tester.runAsync(
        () => container(tester).read(settingsProvider.notifier).change((s) => s.copyWith(hidePrivate: true)),
      );
      await settle(tester);
      expect(find.byType(KindSwitch), findsOne);
      expect(find.text('Kabir'), findsNothing);
      await closeApp(tester);
    });

    testWidgets('a bill added from the page of someone new is with them on the $where', (tester) async {
      await openApp(tester, phone: device, demo: true);
      final dev = (await tester.runAsync(() => container(tester).read(ledgerProvider).addPerson('Dev Shah')))!;
      await settle(tester);

      Future<void> start([String? typed]) async {
        await go(tester, '/people/p-${dev.id}');
        // What was typed before is thrown away.
        if (find.text('Leave').evaluate().isNotEmpty) {
          await tester.tap(find.text('Leave'));
          await settle(tester);
        }
        await tester.tap(find.text('Add a bill'));
        await settle(tester);
        if (device == phone) return;
        // The website has one button for it, at the top, and that knows whose page it is.
        expect(find.text('Add a bill with Dev'), findsOne);
        if (typed == null) {
          await tester.tap(find.text('Shared bill'));
        } else {
          await tester.enterText(find.byType(TextField).last, typed);
          await settle(tester);
          await tester.tap(find.text('Next'));
        }
        await settle(tester);
      }

      await start();
      expect(find.byType(ExpenseEditor), findsOne);
      expect(find.text('With Dev Shah'), findsOne);
      if (device == laptop) {
        await start('dinner 1200');
        expect(find.text('With Dev Shah'), findsOne);
        // Names in the sentence count more.
        await start('dinner 1200 with Priya');
        expect(find.textContaining('Dev Shah'), findsNothing);
        expect(find.textContaining('Priya'), findsWidgets);
      }
      await closeApp(tester);
    });
  }

  testWidgets('the tile on the website is as tall as its longest list and keeps its place', (tester) async {
    await openApp(tester, phone: laptop, demo: true);
    final page = find.ancestor(of: find.byType(BalancesTile), matching: find.byType(Scrollable)).last;
    final start = tester.getTopLeft(find.byType(KindSwitch));
    for (final kind in Kind.values) {
      container(tester).read(homeKindProvider.notifier).show(kind);
      await settle(tester);
      expect(tester.state<ScrollableState>(page).position.maxScrollExtent, 0, reason: '$kind needs no scrolling');
      expect(tester.getTopLeft(find.byType(KindSwitch)), start, reason: '$kind leaves the switch where it is');
    }
    // Little of it is empty.
    container(tester).read(homeKindProvider.notifier).show(Kind.all);
    await settle(tester);
    final tile = tester.getRect(find.ancestor(of: find.byType(KindSwitch), matching: find.byType(Panel)).first);
    expect(tile.bottom - tester.getRect(find.byType(BalancesTile)).bottom, lessThan(30));
    await closeApp(tester);
  });

  testWidgets('one side with nobody on it is left out on a phone', (tester) async {
    await openApp(tester, phone: phone);
    await trip(tester);
    await go(tester, '/');
    final tile = find.byType(BalancesTile);
    expect(find.descendant(of: tile, matching: find.text('You get')), findsOne);
    expect(find.descendant(of: tile, matching: find.text('You owe')), findsNothing);
    // And a part with nobody at all says it in two words.
    await tester.tap(find.text('No group'));
    await settle(tester);
    expect(find.descendant(of: tile, matching: find.text('All settled')), findsOne);
    expect(find.descendant(of: tile, matching: find.text('You get')), findsNothing);
    await closeApp(tester);
  });
}
