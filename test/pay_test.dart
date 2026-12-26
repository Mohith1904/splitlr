import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:splitlr/app/state.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/money.dart';
import 'package:splitlr/core/upi.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/ledger.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/services/pay.dart';
import 'package:splitlr/ui/qr.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// Paying a friend in a payment app on this phone.
void main() {
  setUpAll(loadFonts);

  test('a number the way payment apps want it', () {
    for (final n in ['9876543210', '+91 98765 43210', '098765-43210', '0091 (98765) 43210', '919876543210']) {
      expect(upiNumber(n), '9876543210', reason: n);
    }
    // From elsewhere, a landline, or no number at all.
    for (final n in ['+65 9123 4567', '+1 987 654 3210', '022 2345 6789', '12345', '', null]) {
      expect(upiNumber(n), isNull, reason: '$n');
    }
    expect(spacedNumber('9876543210'), '98765 43210');
  });

  final dot = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  );
  const pay = MethodChannel('splitlr/pay');
  late List<(String app, String words)> opened;
  late bool opens;
  String? copied;

  /// The phone has these payment apps, in this order.
  void phone(WidgetTester t, List<(String, String)> apps) {
    opened = [];
    opens = true;
    copied = null;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String?;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(pay, (call) async {
      if (call.method == 'apps') {
        return [
          for (final (id, name) in apps) {'id': id, 'name': name, 'icon': dot},
        ];
      }
      if (opens) opened.add((call.arguments['app'] as String, call.arguments['words'] as String));
      return opens;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(pay, null));
  }

  const usual = [
    ('com.mybank', 'My Bank'),
    ('com.phonepe.app', 'PhonePe'),
    ('com.google.android.apps.nbu.paisa.user', 'GPay'),
  ];

  GoRouter router(WidgetTester t) => GoRouter.of(t.element(find.byType(Shell)));
  ProviderContainer app(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(Shell)));
  Ledger ledger(WidgetTester t) => app(t).read(ledgerProvider);
  Future<void> go(WidgetTester t, String path) async {
    unawaited(router(t).push(path));
    await settle(t);
  }

  Future<void> tap(WidgetTester t, Finder what, {int frames = 6}) async {
    await t.ensureVisible(what);
    await settle(t, frames: 2);
    await t.tap(what);
    await settle(t, frames: frames);
  }

  /// Away in the other app, and back.
  Future<void> away(WidgetTester t) async {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(t);
  }

  late Person bela;
  late String gid, me, b;
  GroupBook book(WidgetTester t) => app(t).read(bookProvider(gid))!;

  /// Bela paid 1,000 for you in a flat you share.
  Future<void> owing(WidgetTester t, {String? upi, String? number, bool interest = false}) async {
    await openApp(t);
    await t.runAsync(() async {
      final l = ledger(t);
      bela = await l.addPerson('Bela Shah', upiId: upi, phone: number);
      gid = await l.createGroup(
        name: 'Flat',
        kind: GroupKind.home,
        currency: 'INR',
        members: [NewMember('Bela Shah', person: bela)],
      );
      final g = await l.loadGroup(gid);
      me = g.memberOf('local')!.id;
      b = g.members.keys.firstWhere((k) => k != me);
      await l.saveEntry(
        g,
        Entry(
          id: '',
          groupId: gid,
          kind: EntryKind.expense,
          title: 'Rent',
          amount: 100000,
          currency: 'INR',
          date: addMonths(today(), -3),
          paid: {b: 100000},
          owed: {me: 100000},
          terms: interest ? Terms(freeUntil: addMonths(today(), -2), rate: 2) : null,
        ),
      );
    });
    await settle(t);
  }

  List<Entry> payments(WidgetTester t) => book(t).entries.where((e) => !e.isExpense).toList();

  testWidgets('pays from the payment page, in the app you choose', (t) async {
    phone(t, usual);
    await owing(t, upi: 'bela@okbank');
    await go(t, '/groups/$gid/settle');
    expect(find.text('bela@okbank'), findsOneWidget);
    expect(find.byType(QrCode), findsNothing, reason: 'nobody scans their own screen');
    await tap(t, find.text('Pay'));
    expect(find.text('Pay Bela'), findsOneWidget);
    // The usual ones first.
    final at = [
      for (final n in ['GPay', 'PhonePe', 'My Bank']) t.getCenter(find.text(n)).dx,
    ];
    expect(at, orderedEquals([...at]..sort()));

    await tap(t, find.text('PhonePe'));
    expect(opened, [('com.phonepe.app', '₹1,000 to Bela. UPI ID copied')]);
    expect(copied, 'bela@okbank');
    expect(find.text('Paid Bela?'), findsNothing, reason: 'not back yet');
    await away(t);
    expect(find.text('Paid Bela?'), findsOneWidget);

    // Not this time.
    await tap(t, find.text('Not yet'));
    expect(payments(t), isEmpty);
    await away(t);
    expect(find.text('Paid Bela?'), findsNothing, reason: 'nothing was opened since');

    await tap(t, find.text('PhonePe'));
    await away(t);
    await tap(t, find.text('Yes, paid'), frames: 14);
    expect(payments(t).map((e) => (e.amount, e.method)), [(100000, 'upi')]);
    expect(book(t).isSettled, isTrue);
    expect(find.textContaining('settled with everyone'), findsOneWidget);
    await settle(t, frames: 60);
    expect(app(t).read(prefsProvider).getString('payApp'), 'com.phonepe.app');
    await closeApp(t);
  });

  testWidgets('the app you used last comes first', (t) async {
    phone(t, usual);
    await owing(t, upi: 'bela@okbank');
    await t.runAsync(() => app(t).read(prefsProvider).setString('payApp', 'com.mybank'));
    await go(t, '/groups/$gid/settle');
    await tap(t, find.text('Pay'));
    expect(t.getCenter(find.text('My Bank')).dx, lessThan(t.getCenter(find.text('GPay')).dx));
    // One that has gone from the phone.
    opens = false;
    await tap(t, find.text('My Bank'));
    expect(find.text("My Bank didn't open"), findsOneWidget);
    await away(t);
    expect(find.text('Paid Bela?'), findsNothing);
    await settle(t, frames: 60);
    await closeApp(t);
  });

  testWidgets('a phone number does as well, and without either it asks for the ID', (t) async {
    phone(t, usual);
    await owing(t, number: '+91 98765 43210');
    await go(t, '/groups/$gid/settle');
    expect(find.text('98765 43210'), findsOneWidget);
    await tap(t, find.text('Pay'));
    expect(find.text('Opens with the number copied, ready to paste'), findsOneWidget);
    expect(find.text('QR code'), findsNothing, reason: 'that takes a UPI ID');
    await tap(t, find.text('GPay'));
    expect(opened.single.$2, '₹1,000 to Bela. Number copied');
    expect(copied, '9876543210');
    await away(t);
    await tap(t, find.text('Yes, paid'), frames: 14);
    expect(payments(t), hasLength(1));
    // It never leaves your own list.
    final all = await t.runAsync(app(t).read(localStoreProvider).everything);
    for (final MapEntry(:key, :value) in all!.entries) {
      if (!key.contains('/people/')) expect('$value'.replaceAll(' ', '').contains('98765'), isFalse, reason: key);
    }
    await settle(t, frames: 60);
    await closeApp(t);
  });

  testWidgets('without an ID and a number it asks for the ID first', (t) async {
    phone(t, usual);
    await owing(t);
    await go(t, '/groups/$gid/settle');
    await tap(t, find.text('Pay'));
    expect(find.text("Bela Shah's UPI ID"), findsOneWidget);
    await t.enterText(find.byType(EditableText).last, 'bela@okbank');
    await tap(t, find.text('Save'), frames: 10);
    // And goes right on.
    expect(find.text('GPay'), findsOneWidget);
    await tap(t, find.byTooltip('Close').last);
    expect(find.text('bela@okbank'), findsOneWidget);
    // Whoever changes their mind isn't sent anywhere.
    await tap(t, find.text('Pay'));
    expect(find.text('Pay Bela'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('what they wrote down while you were paying is not written down twice', (t) async {
    phone(t, usual);
    await owing(t, upi: 'bela@okbank');
    await go(t, '/groups/$gid/settle');
    await tap(t, find.text('Pay'));
    await tap(t, find.text('GPay'));
    await t.runAsync(() => ledger(t).recordPayment(book(t).group, from: me, to: b, amount: 100000, date: today()));
    await away(t);
    await tap(t, find.text('Yes, paid'), frames: 14);
    expect(payments(t), hasLength(1));
    expect(book(t).isSettled, isTrue);
    await closeApp(t);
  });

  testWidgets('from Home all of it is paid, with the interest, and nobody asks twice', (t) async {
    phone(t, usual);
    await owing(t, upi: 'bela@okbank', interest: true);
    final (_, x) = book(t).between(me, b);
    expect(x, greaterThan(0));
    await tap(t, find.text('Bela Shah').first, frames: 10);
    await tap(t, find.text('Pay'));
    final whole = formatMoney(100000 + x, 'INR');
    expect(find.text(whole), findsWidgets);
    await tap(t, find.text('GPay'));
    expect(opened.single.$2, '$whole to Bela. UPI ID copied');
    await away(t);
    await tap(t, find.text('Yes, paid'), frames: 20);
    expect(find.text('How much did you pay?'), findsNothing);
    expect(payments(t).map((e) => (e.amount, e.interest)), [(100000, x)]);
    expect(book(t).myInterest, isEmpty);
    await settle(t, frames: 60);
    await closeApp(t);
  });

  testWidgets('only rupees can be paid, and only they are marked as paid', (t) async {
    phone(t, usual);
    await owing(t, upi: 'bela@okbank');
    Loan dollars(LoanKind kind) =>
        Loan(id: '', personId: bela.id, kind: kind, amount: 2000, currency: 'USD', date: today());
    await t.runAsync(() => ledger(t).saveLoan(dollars(LoanKind.borrowed)));
    await settle(t);
    await go(t, '/people/p-${bela.id}');
    await tap(t, find.text('Pay'));
    await tap(t, find.text('GPay'));
    expect(opened.single.$2, '₹1,000 to Bela. UPI ID copied');
    await away(t);
    await tap(t, find.text('Yes, paid'), frames: 14);
    expect(payments(t), hasLength(1));
    expect(app(t).read(privateBookProvider(bela.id))!.balances, {'USD': -2000});
    // Dollars alone are nothing for these apps.
    expect(find.text('Pay'), findsNothing);
    await settle(t, frames: 60);
    await closeApp(t);
  });

  testWidgets('a personal debt is paid back the same way, and can be undone', (t) async {
    phone(t, usual);
    await openApp(t);
    final p = await t.runAsync(() => ledger(t).addPerson('Dev', phone: '9876543210'));
    await t.runAsync(
      () => ledger(
        t,
      ).saveLoan(Loan(id: '', personId: p!.id, kind: LoanKind.borrowed, amount: 45000, currency: 'INR', date: today())),
    );
    await settle(t);
    await go(t, '/private/${p!.id}');
    await tap(t, find.text('Pay'));
    await tap(t, find.text('PhonePe'));
    expect(opened.single.$2, '₹450 to Dev. Number copied');
    await away(t);
    await tap(t, find.text('Yes, paid'), frames: 12);
    expect(app(t).read(privateBookProvider(p.id))!.settled, isTrue);
    expect(find.textContaining('Paid Dev ₹450'), findsOneWidget);
    await tap(t, find.text('Undo'), frames: 12);
    expect(app(t).read(privateBookProvider(p.id))!.balances, {'INR': -45000});
    await settle(t, frames: 60);
    await closeApp(t);
  });

  testWidgets('without a payment app there is the code, and a way to say it is paid', (t) async {
    phone(t, const []);
    await owing(t, upi: 'bela@okbank');
    await go(t, '/groups/$gid/settle');
    await tap(t, find.text('Pay'));
    expect(find.byType(QrCode), findsOneWidget);
    await tap(t, find.text("I've paid").last, frames: 14);
    expect(payments(t), hasLength(1));
    await settle(t, frames: 60);
    await closeApp(t);
  });

  testWidgets('on a computer it is the code to scan, as before', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(hasPayApps, isFalse);
    await owing(t, upi: 'bela@okbank');
    await go(t, '/groups/$gid/settle');
    expect(find.byType(QrCode), findsOneWidget);
    expect(find.text('Mark as paid'), findsOneWidget);
    expect(find.text('Pay'), findsNothing);
    await closeApp(t);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the code can be saved as a picture', (t) async {
    const files = MethodChannel('splitlr/files');
    Uint8List? kept;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(files, (call) async {
      kept = call.arguments['bytes'] as Uint8List;
      return true;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(files, null));
    phone(t, usual);
    await owing(t, upi: 'bela@okbank');
    await go(t, '/groups/$gid/settle');
    await tap(t, find.text('Pay'));
    await tap(t, find.text('QR code'));
    await t.ensureVisible(find.text('Save'));
    await settle(t);
    await t.runAsync(() async {
      await t.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await settle(t);
    expect(kept!.sublist(1, 4), 'PNG'.codeUnits);
    expect(find.textContaining('Scan it from your photos'), findsOneWidget);
    await settle(t, frames: 60);
    await closeApp(t);
  });
}
