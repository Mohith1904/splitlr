import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/ui/prefill.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// Pages say little for the eye: a colour, a coin or a picture does it. This is what
/// they say to someone who can't see them, page by page.
void main() {
  setUpAll(loadFonts);

  /// Everything on the page in the order it's read out, and whether it's a button.
  List<(String, bool)> heard(WidgetTester tester) {
    final out = <(String, bool)>[];
    void visit(SemanticsNode n) {
      final d = n.getSemanticsData();
      final words = [d.label, d.value, d.tooltip].where((t) => t.isNotEmpty).join(', ').replaceAll('\n', ', ');
      final button = d.flagsCollection.isButton;
      if ((words.isNotEmpty || button) && !d.flagsCollection.isHidden) out.add((words, button));
      expect(d.flagsCollection.isImage && words.isEmpty, isFalse, reason: 'a picture that only says it is one: $n');
      if (n.mergeAllDescendantsIntoThisNode) return;
      n.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder).forEach(visit);
    }

    visit(tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!);
    return out;
  }

  testWidgets('every page says in words what it shows', (tester) async {
    final words = tester.ensureSemantics();
    final all = await openApp(tester, demo: true, phone: const Phone(Size(392, 1800)));
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final router = GoRouter.of(tester.element(find.byType(Shell)));
    String gid(String name) => app.read(booksProvider).firstWhere((b) => b.group.name == name).group.id;
    String pid(String name) => app.read(peopleProvider).firstWhere((p) => p.name.startsWith(name)).id;
    final flat = gid('Flat 402'), kabir = pid('Kabir');
    final wifi = all.keys
        .firstWhere((k) => k.startsWith('groups/$flat/entries/') && all[k]!['title'] == 'Wifi')
        .split('/')
        .last;
    for (final MapEntry(key: path, value: said) in {
      '/': [
        r'^You get ₹14,488\.\d+ overall$',
        r'^Meena Iyer, you owe ₹2,420\.\d+, Flat 402, Personal, private$',
        r'^Ravi Kumar, owes you ₹8,276\.25, 3 days late, only you see this$',
        r'^Wifi, ₹999, paid by you in Flat 402$',
      ],
      '/groups/$flat': [
        r'^You owe, ₹1,620\.\d+$',
        r'^Settle up$',
        r'^Add a bill$',
        r'^18 December, You paid Meena, ₹10,000$',
        r'^16 December, Electricity, Kabir paid ₹2,140, you owe ₹713\.\d+$',
      ],
      '/groups/$flat/e/$wifi': [
        r'Wifi, ₹999, You get ₹666 for this, 19 Dec',
        r'^You, share ₹333, Paid ₹999$',
        r'^Kabir, share ₹333$',
      ],
      '/private/$kabir': [
        r'^Only you see this\. Nobody is told$',
        r'^Kabir owes you ₹1,200\. Due in 4 days$',
        r'^I lent more$',
        r'^Make it public for Kabir$',
        r'^Concert ticket, Due in 4 days, ₹1,200 left$',
        r'^Kabir paid back$',
      ],
      '/people/p-${pid('Meena')}': [
        r'^You owe Meena ₹2,420\.\d+$',
        r"^Meena isn't on Splitlr yet\. Invite them$",
        r'^Personal, Only you, you owe ₹800$',
        r"^I've paid$",
      ],
      '/private/add?to=$kabir': [
        r'^Turn around: you got the money$',
        r'^Currency: Indian rupee$',
        r'^Lent, What happened$',
        r'^Who borrowed from you\?$',
        r'^From your contacts$',
        r'^More options, Interest, photo, show them too$',
        r'^Only you can see it, Save$',
      ],
      '/add': [r'^With Ravi Kumar, Change$', r'^You paid, Change$', r'^Date, Today$'],
      '/groups': [
        r'^Flat 402, you owe ₹1,620\.\d+$',
        r'^Goa trip, you get ₹11,828\.75$',
        r'^Ravi Kumar, owes you ₹380$',
      ],
      '/activity': [r'^Spent ₹27,984\.\d+ this month$', r'^You recorded: You paid Meena, ₹10,000, Flat 402, just now$'],
    }.entries) {
      router.go(path);
      await settle(tester);
      final now = heard(tester);
      final page = path.replaceAll(RegExp('[A-Za-z0-9_-]{12,}'), 'x');
      for (final s in said) {
        expect(
          now.any((w) => RegExp(s).hasMatch(w.$1)),
          isTrue,
          reason: '$s on $page:\n${now.map((w) => w.$1).join('\n')}',
        );
      }
      expect(now.where((w) => w.$2 && w.$1.isEmpty), isEmpty, reason: 'a button without words on $page');
      expect(now.where((w) => w.$1.contains('\u2192')), isEmpty, reason: 'an arrow is only for the eye, on $page');
    }
    await closeApp(tester);
    words.dispose();
  });

  testWidgets('a group starts with its buttons, and its months are headings', (tester) async {
    final words = tester.ensureSemantics();
    await openApp(tester, demo: true, phone: const Phone(Size(392, 844)));
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final flat = app.read(booksProvider).firstWhere((b) => b.group.name == 'Flat 402').group.id;
    GoRouter.of(tester.element(find.byType(Shell))).go('/groups/$flat');
    await settle(tester);
    final now = [for (final (said, _) in heard(tester)) said];
    int at(String start) => now.indexWhere((w) => w.startsWith(start));
    final order = [
      for (final w in ['Back', 'Invite', 'Group settings', 'Add a bill', 'Flat 402', 'December']) at(w),
    ];
    expect(order, isNot(contains(-1)), reason: now.join('\n'));
    expect(order, orderedEquals([...order]..sort()), reason: now.join('\n'));
    expect(tester.getSemantics(find.text('December')).flagsCollection.isHeader, isTrue);
    await closeApp(tester);
    words.dispose();
  });

  testWidgets('who got the money is said once, and the result after it', (tester) async {
    final words = tester.ensureSemantics();
    await openApp(tester, demo: true, phone: const Phone(Size(392, 1100)));
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final kabir = app.read(peopleProvider).firstWhere((p) => p.name.startsWith('Kabir'));
    unawaited(GoRouter.of(tester.element(find.byType(Shell))).push('/private/add', extra: Prefill(personId: kabir.id)));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).first, '500');
    await settle(tester);
    final now = heard(tester);
    expect(now.where((w) => w.$1 == 'Kabir got the money' && !w.$2), hasLength(1), reason: '$now');
    expect(now.where((w) => w.$1 == 'Turn around: you got the money' && w.$2), hasLength(1));
    final after = now.indexWhere((w) => w.$1.startsWith('After this, Kabir owes you'));
    expect(after, greaterThan(now.indexWhere((w) => w.$1.startsWith('Lent'))));
    await closeApp(tester);
    words.dispose();
  });

  testWidgets('two columns are read one after the other', (tester) async {
    final words = tester.ensureSemantics();
    await openApp(tester, demo: true, phone: const Phone(Size(1280, 900), bars: false));
    await settle(tester, frames: 30);
    final app = ProviderScope.containerOf(tester.element(find.byType(Shell)));
    final flat = app.read(booksProvider).firstWhere((b) => b.group.name == 'Flat 402').group.id;
    void inOrder(List<String> starts) {
      final now = [for (final (said, _) in heard(tester)) said];
      var at = -1;
      for (final s in starts) {
        final next = now.indexWhere((w) => w.startsWith(s), at + 1);
        expect(next, greaterThan(at), reason: '$s comes too early or not at all:\n${now.join('\n')}');
        at = next;
      }
    }

    // The bills on the left before the people on the right, and who you owe before the rest.
    inOrder(['Vegetables and milk', 'Movie tickets', 'You owe', 'Meena Iyer', 'You get', 'Ravi Kumar', 'Arjun']);
    GoRouter.of(tester.element(find.byType(Shell))).go('/groups/$flat');
    await settle(tester);
    inOrder(['Flat 402', '22 December', '19 December', '4 December', 'Settle up', 'Still to pay', 'Everyone']);
    await closeApp(tester);
    words.dispose();
  });
}
