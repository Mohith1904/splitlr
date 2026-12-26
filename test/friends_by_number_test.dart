import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart' show EditableText, Scrollable, Size;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/numbers.dart';
import 'package:splitlr/core/remind.dart';
import 'package:splitlr/data/doc_store.dart' show Doc, Json;
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/local_store.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/main.dart';
import 'package:splitlr/ui/kit.dart' show toast;

import 'app.dart';
import 'signin_test.dart' show FakeCloud;

const asha = Me(uid: 'asha', name: 'Asha'), vivek = Me(uid: 'vivek', name: 'Vivek K');
const number = '98765 43210';
final key = numberKey('+919876543210');

/// One database for everybody, as on the internet. Its rules are tested in tool/rules.test.js.
Future<LocalStore> together(WidgetTester tester) async =>
    LocalStore((await tester.runAsync(() => newDatabaseFactoryMemory().openDatabase('all.db')))!);

void main() {
  setUpAll(loadFonts);

  Json? at(Map<String, Json> all, String path) => all[path];

  /// Asha has added ₹200 for herself and Vivek, and noted something only she knows.
  Future<(Person, Group)> scene(LocalStore store, {String? phone = number, bool shared = true}) async {
    final l = Ledger(store, asha);
    await l.ensureProfile();
    await l.editProfile(phone: '98000 00001');
    final p = await l.addPerson('Vivek', phone: phone);
    final g = await l.loadGroup(
      shared
          ? await l.directWith(p, const [])
          : await l.createGroup(name: 'Office', kind: GroupKind.other, currency: 'INR'),
    );
    if (shared) {
      final me = g.memberOf('asha')!.id, them = g.members.keys.firstWhere((id) => id != me);
      await l.saveEntry(
        g,
        Entry(
          id: '',
          groupId: g.id,
          kind: EntryKind.expense,
          title: 'Dinner',
          amount: 20000,
          currency: 'INR',
          date: today(),
          paid: {me: 20000},
          owed: {me: 10000, them: 10000},
        ),
      );
    }
    await l.saveLoan(
      Loan(id: '', personId: p.id, kind: LoanKind.lent, amount: 350000, currency: 'INR', date: today(), note: 'Bike'),
    );
    return (p, g);
  }

  /// Vivek signs in on his own phone and gives his number.
  Future<Ledger> joins(LocalStore store, {Me who = vivek, String phone = number}) async {
    final first = Ledger(store, who);
    await first.ensureProfile();
    await first.editProfile(phone: phone);
    final k = numberKey(fullNumber(phone)!);
    await first.beFoundBy(k);
    return Ledger(store, who, profile: Profile.from((await store.read('users/${who.uid}'))!.data));
  }

  testWidgets('a friend who joins with their number sees the bill once you say it is them', (tester) async {
    final store = await together(tester);
    final (p, g) = (await tester.runAsync(() => scene(store)))!;
    await openApp(
      tester,
      cloud: FakeCloud(() async => asha, current: asha, store: store),
    );
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);

    // Asha waits at the number, and the database can't tell anybody what it is or why.
    var all = (await tester.runAsync(store.everything))!;
    expect(at(all, 'numbers/$key/waiting/asha')!.keys, ['updatedAt']);
    expect(at(all, 'users/asha/people/${p.id}')!['waits'], key);
    expect(find.textContaining('Is this your'), findsNothing);

    final his = (await tester.runAsync(() => joins(store)))!;
    // He only learns that somebody waits.
    final waiting = await tester.runAsync(() => store.readAll('numbers/$key/waiting'));
    expect(waiting!.map((d) => d.id), ['asha']);
    await tester.runAsync(() => his.greet('asha'));
    await settle(tester);
    expect(find.text('Is this your Vivek?'), findsOne);
    expect(find.text('Vivek K joined with that number'), findsOne);
    await photograph(tester, 'knock');
    // Nothing is his yet.
    expect((await tester.runAsync(() => his.loadGroup(g.id)))!.uids, ['asha']);

    await tester.tap(find.text('Yes'));
    await settle(tester);
    expect(find.text('Is this your Vivek?'), findsNothing);
    expect(find.text('Vivek sees your shared bills now'), findsOne);
    final now = (await tester.runAsync(() => his.loadGroup(g.id)))!;
    expect(now.uids, ['asha', 'vivek']);
    expect(now.memberOf('vivek')!.name, 'Vivek');

    // Nobody is waited for any more, and the personal debt went nowhere.
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    all = (await tester.runAsync(store.everything))!;
    expect(all.keys.where((k) => k.startsWith('numbers/') && k.contains('/waiting/')), isEmpty);
    expect(all.keys.where((k) => k.contains('/hellos/')), isEmpty);
    final person = Person.from(Doc(p.id, all['users/asha/people/${p.id}']!));
    expect((person.uid, person.waits), ('vivek', null));
    for (final e in all.entries.where((e) => !e.key.startsWith('users/asha'))) {
      expect('${e.value}', isNot(contains('Bike')), reason: e.key);
      // His number is in his own profile and nowhere else.
      if (e.key != 'users/vivek') expect('${e.value}', isNot(contains('98765')), reason: e.key);
    }
    await closeApp(tester);
  });

  testWidgets('and on their side they owe it, with a line that says who added them', (tester) async {
    final store = await together(tester);
    final (p, g) = (await tester.runAsync(() => scene(store)))!;
    final hers = Ledger(store, asha);
    await tester.runAsync(() => hers.waitFor(p, key));
    // Vivek signs in for the first time.
    await openApp(
      tester,
      cloud: FakeCloud(() async => vivek, store: store),
      settings: {'guestName': ''}..remove('guestName'),
    );
    final app = ProviderScope.containerOf(tester.element(find.byType(SplitlrApp)));
    await tester.runAsync(() => app.read(sessionProvider.notifier).signIn());
    await settle(tester);
    await tester.runAsync(() => app.read(ledgerProvider).editProfile(phone: number));
    await settle(tester, frames: 10);
    expect(find.text('A friend has added you'), findsOne);
    await photograph(tester, 'waited for');

    final asked = (await tester.runAsync(() => store.readAll('users/asha/hellos')))!.map(Hello.from).single;
    expect((asked.uid, asked.name, asked.phoneKey), ('vivek', 'Vivek K', key));
    final person = Person.from((await tester.runAsync(() async => (await store.read('users/asha/people/${p.id}'))!))!);
    await tester.runAsync(() async => hers.connect(person, asked, groups: [await hers.loadGroup(g.id)]));
    await settle(tester, frames: 10);
    expect(find.text('A friend has added you'), findsNothing);
    expect(find.textContaining('You owe'), findsWidgets);
    expect(find.text('Asha'), findsWidgets);
    expect(find.textContaining('₹100'), findsWidgets);
    await photograph(tester, 'sees it');
    app.read(sessionProvider);
    await tester.tap(find.text('Activity'));
    await settle(tester);
    expect(find.textContaining('added you', findRichText: true), findsOne);
    await closeApp(tester);
  });

  testWidgets('someone you only noted something about never finds out', (tester) async {
    final store = await together(tester);
    await tester.runAsync(() => scene(store, shared: false));
    await openApp(
      tester,
      cloud: FakeCloud(() async => asha, current: asha, store: store),
    );
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    await tester.runAsync(() => joins(store));
    await settle(tester);
    final all = (await tester.runAsync(store.everything))!;
    expect(all.keys.where((k) => k.contains('/waiting/') || k.contains('/hellos/')), isEmpty);
    expect(find.textContaining('Is this your'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a friend who was there first is found when you add their number', (tester) async {
    final store = await together(tester);
    await tester.runAsync(() => joins(store));
    final (p, _) = (await tester.runAsync(() => scene(store, phone: null)))!;
    await openApp(
      tester,
      cloud: FakeCloud(() async => asha, current: asha, store: store),
    );
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(find.textContaining('Is this your'), findsNothing);
    final app = ProviderScope.containerOf(tester.element(find.byType(SplitlrApp)));
    await tester.runAsync(() => app.read(ledgerProvider).editPerson(p, phone: '+91 98765-43210'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester, frames: 10);
    expect(find.text('Is this your Vivek?'), findsOne);

    // Saying no is remembered, and he is still waited for.
    await tester.tap(find.text('No'));
    await settle(tester);
    expect(find.text('Is this your Vivek?'), findsNothing);
    await tester.runAsync(() => app.read(ledgerProvider).waitFor(app.read(personProvider(p.id))!, key));
    await settle(tester);
    expect(find.text('Is this your Vivek?'), findsNothing);
    final all = (await tester.runAsync(store.everything))!;
    expect(all.keys, contains('numbers/$key/waiting/asha'));
    // Until the one who really has it signs in.
    final real = (await tester.runAsync(
      () => joins(
        store,
        who: const Me(uid: 'v2', name: 'Vivek Rao'),
      ),
    ))!;
    await tester.runAsync(() => real.greet('asha'));
    await settle(tester);
    expect(find.text('Vivek Rao joined with that number'), findsOne);
    await closeApp(tester);
  });

  testWidgets('every group they were added to opens, and disconnecting closes all of it', (tester) async {
    final store = await together(tester);
    final (p, g) = (await tester.runAsync(() => scene(store)))!;
    final hers = Ledger(store, asha);
    final trip = await tester.runAsync(
      () => hers.createGroup(
        name: 'Goa trip',
        kind: GroupKind.trip,
        currency: 'INR',
        members: [
          NewMember('Vivek', person: p),
          const NewMember('Meena'),
        ],
      ),
    );
    await openApp(
      tester,
      cloud: FakeCloud(() async => asha, current: asha, store: store),
    );
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    final his = (await tester.runAsync(() => joins(store)))!;
    await tester.runAsync(() => his.greet('asha'));
    await settle(tester);
    await tester.tap(find.text('Yes'));
    await settle(tester);
    for (final id in [g.id, trip!]) {
      expect((await tester.runAsync(() => his.loadGroup(id)))!.uids, contains('vivek'), reason: id);
    }

    final app = ProviderScope.containerOf(tester.element(find.byType(SplitlrApp)));
    await tester.runAsync(
      () => app.read(ledgerProvider).disconnect(app.read(personProvider(p.id))!, app.read(groupsProvider)),
    );
    await settle(tester);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester, frames: 10);
    for (final id in [g.id, trip]) {
      final now = (await tester.runAsync(() => his.loadGroup(id)))!;
      expect(now.uids, isNot(contains('vivek')), reason: id);
      expect(now.members.values.map((m) => m.name), contains('Vivek'));
    }
    // And they don't come straight back.
    expect(find.textContaining('Is this your'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('asks for the number once after signing in, then goes where you were going', (tester) async {
    final store = await together(tester);
    await openApp(
      tester,
      cloud: FakeCloud(() async => vivek, store: store),
      settings: const {'nobody': true},
    );
    final app = ProviderScope.containerOf(tester.element(find.byType(SplitlrApp)));
    // A guest of the test app until now.
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.tap(find.text('Sign in with Google'));
    await settle(tester, frames: 10);
    expect(find.text("What's your number?"), findsOne);
    await photograph(tester, 'number');

    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(find.text('Enter your number'), findsOne);
    await tester.enterText(find.byType(EditableText).first, '98765');
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(find.text('Enter 10 digits. From abroad, start with +'), findsOne);
    await tester.enterText(find.byType(EditableText).first, number);
    await tester.enterText(find.byType(EditableText).last, 'vivek@okbank');
    await tester.tap(find.text('Continue'));
    await settle(tester, frames: 10);
    expect(find.text("What's your number?"), findsNothing);
    final profile = app.read(profileProvider).value!;
    expect((profile.phone, profile.upiId, profile.phoneKey), ('+919876543210', 'vivek@okbank', key));
    expect(find.text('98765 43210'), findsOne);

    // On another phone it's known already.
    await closeApp(tester);
    await openApp(
      tester,
      cloud: FakeCloud(() async => vivek, store: store),
      settings: const {'nobody': true},
    );
    final again = ProviderScope.containerOf(tester.element(find.byType(SplitlrApp)));
    await tester.runAsync(() => again.read(sessionProvider.notifier).signIn());
    expect(again.read(sessionProvider.notifier).asksNumber, isFalse);
    await closeApp(tester);
  });

  testWidgets('without a number there is a note on Home, until you would rather not', (tester) async {
    final semantics = tester.ensureSemantics();
    final store = await together(tester);
    await tester.runAsync(() => Ledger(store, vivek).ensureProfile());
    await openApp(
      tester,
      cloud: FakeCloud(() async => vivek, current: vivek, store: store),
    );
    expect(find.text('Add your number'), findsOne);
    await photograph(tester, 'nudge');
    await tester.tap(find.text('Add your number'));
    await settle(tester);
    await tester.ensureVisible(find.text('Not now'));
    await tester.tap(find.text('Not now'));
    await settle(tester);
    expect(find.text('Add your number'), findsNothing);
    expect(find.semantics.byPredicate((n) => n.getSemanticsData().hasAction(SemanticsAction.tap)), findsWidgets);
    await closeApp(tester);
    semantics.dispose();
  });

  test('the message to a friend says what it is about, and never anything personal', () {
    const link = 'https://splitlr.example/join/g/t';
    expect(
      inviteText(name: 'Vivek Rao', link: link, amount: 10000, reason: 'Dinner'),
      'Hi Vivek, I added ₹100 for dinner on Splitlr, which is your part. You can see it here: $link',
    );
    expect(
      inviteText(name: 'Vivek', link: link, amount: -25050),
      'Hi Vivek, I owe you ₹250.50. I keep it on Splitlr, and you can see it here: $link',
    );
    expect(
      inviteText(name: 'Vivek', link: link),
      'Hi Vivek, I keep what we share on Splitlr. You can see it here: $link',
    );
    expect(
      inviteText(name: 'Vivek', link: link, group: 'Goa trip'),
      'Hi Vivek, I added you to Goa trip on Splitlr. Here you can see the bills and your part: $link',
    );
    expect(
      reminderText(name: 'Vivek', amount: 10000, currency: 'INR', reason: 'Dinner', link: link),
      'Hi Vivek, a small reminder about the ₹100 for dinner. Thank you!\n\nYou can see it here: $link',
    );
  });

  for (final phone in const [Phone(Size(320, 640), text: 1.8), Phone(Size(320, 640), keyboard: 280)]) {
    testWidgets('fits a small phone, text ${phone.text}, keyboard ${phone.keyboard}', (tester) async {
      final store = await together(tester);
      final (p, _) = (await tester.runAsync(() => scene(store)))!;
      await tester.runAsync(() => Ledger(store, asha).waitFor(p, key));
      final his = (await tester.runAsync(() => joins(store)))!;
      await tester.runAsync(() => his.greet('asha'));
      await openApp(
        tester,
        phone: phone,
        cloud: FakeCloud(() async => asha, current: asha, store: store),
      );
      await tester.scrollUntilVisible(find.text('Yes'), 120, scrollable: find.byType(Scrollable).first);
      await photograph(tester, 'small ${phone.keyboard} knock');
      final router = GoRouter.of(tester.element(find.text('Yes')));
      router.go('/number');
      await settle(tester);
      expect(phone.covered(tester), isEmpty);
      await photograph(tester, 'small ${phone.keyboard} number');
      router.go('/friends');
      await settle(tester);
      await tester.tap(find.byTooltip('Add a friend'));
      await settle(tester);
      // The button of the sheet stays above the keyboard.
      expect(tester.getRect(find.text('Add').last).bottom, lessThan(640 - phone.keyboard));
      await photograph(tester, 'small ${phone.keyboard} friend');
      await closeApp(tester);
    });
  }

  testWidgets('a message stays when the first bill brings a button to the page', (tester) async {
    final store = await together(tester);
    final l = Ledger(store, asha);
    await tester.runAsync(l.ensureProfile);
    final p = (await tester.runAsync(() => l.addPerson('Vivek')))!;
    await openApp(
      tester,
      cloud: FakeCloud(() async => asha, current: asha, store: store),
    );
    await tester.tap(find.text('Friends'));
    await settle(tester);
    await tester.tap(find.text('Vivek'));
    await settle(tester);
    expect(find.text('They paid'), findsNothing);
    toast('Dinner added', action: 'Tell Vivek', onAction: () {});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      final g = await l.loadGroup(await l.directWith(p, const []));
      final me = g.memberOf('asha')!.id, them = g.members.keys.firstWhere((id) => id != me);
      await l.saveEntry(
        g,
        Entry(
          id: '',
          groupId: g.id,
          kind: EntryKind.expense,
          title: 'Dinner',
          amount: 20000,
          currency: 'INR',
          date: today(),
          paid: {me: 20000},
          owed: {me: 10000, them: 10000},
        ),
      );
    });
    await settle(tester, frames: 8);
    expect(find.text('They paid'), findsOne);
    expect(find.text('Tell Vivek'), findsOne);
    await closeApp(tester);
  });

  testWidgets('after the first bill you can tell them, with a link that needs no question', (tester) async {
    final store = await together(tester);
    final l = Ledger(store, asha);
    await tester.runAsync(l.ensureProfile);
    await tester.runAsync(() => l.addPerson('Vivek', phone: number));
    await openApp(
      tester,
      cloud: FakeCloud(() async => asha, current: asha, store: store),
    );
    Future<void> bill(String title) async {
      await tester.tap(find.text('Friends'));
      await settle(tester);
      await tester.tap(find.text('Vivek'));
      await settle(tester);
      await tester.tap(find.text('Add a bill'));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).first, '200');
      await tester.enterText(find.byType(EditableText).at(1), title);
      await settle(tester);
      await tester.tap(find.text('Save'));
      await settle(tester, frames: 10);
    }

    await bill('Dinner');
    expect(find.text('Dinner added'), findsOne);
    await photograph(tester, 'tell');
    await tester.tap(find.text('Tell Vivek'));
    await settle(tester, frames: 10);
    expect(find.text('Invite Vivek'), findsOne);
    final text = tester.widget<EditableText>(find.byType(EditableText).last).controller.text;
    expect(text, startsWith('Hi Vivek, I added ₹100 for dinner on Splitlr'));
    expect(text, contains('/join/'));
    await photograph(tester, 'message');

    // Whoever opens it is let in without a question, and into everything.
    final [_, gid, token] = RegExp(r'/join/([A-Za-z0-9-]+)/([A-Za-z0-9]+)').firstMatch(text)!.groups([0, 1, 2]);
    final his = Ledger(store, vivek);
    await tester.runAsync(his.ensureProfile);
    final g = (await tester.runAsync(() => his.openInvite(gid!, token!)))!;
    await tester.runAsync(() => his.takeSeat(g, token!, as: g.members.values.singleWhere((m) => !m.joined).id));
    await settle(tester, frames: 10);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    final all = (await tester.runAsync(store.everything))!;
    expect(all.keys.where((k) => k.contains('/waiting/')), isEmpty);
    await closeApp(tester);
  });
}
