import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/remind.dart';
import 'package:splitlr/core/upi.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/models.dart';
import 'package:splitlr/services/pin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime day(String s) => parseDay(s);

Loan loan(
  String id,
  LoanKind kind,
  int amount, {
  String person = 'r',
  String? due,
  String date = '2026-12-01',
  String? note,
}) => Loan(
  id: id,
  personId: person,
  kind: kind,
  amount: amount,
  currency: 'INR',
  date: day(date),
  due: due == null ? null : day(due),
  note: note,
);

const people = [Person(id: 'r', name: 'Ravi Kumar'), Person(id: 'p', name: 'Priya')];

void main() {
  group('due date reminders', () {
    final noon = DateTime(2026, 12, 22, 12);

    test('come the day before, on the day, then 3 days and each week after', () {
      final books = buildPrivateBooks([
        loan('a', LoanKind.lent, 350000, due: '2026-12-25', note: 'Bike repair'),
      ], people);
      final plan = planReminders(books, now: noon);
      expect(plan.map((r) => dayKey(r.at)).take(5), [
        '2026-12-24',
        '2026-12-25',
        '2026-12-28',
        '2027-01-01',
        '2027-01-08',
      ]);
      expect(plan.every((r) => r.at.hour == 10), isTrue);
      expect(plan[0].title, 'Ravi owes you ₹3,500');
      expect(plan[0].body, 'Due tomorrow, for Bike repair');
      expect(plan[1].body, 'Due today, for Bike repair');
      expect(plan[2].body, '3 days late, for Bike repair');
      expect(plan[0].path, '/private/r');
    });

    test('ask only for what is left, and stop once it is paid back', () {
      final part = [
        loan('a', LoanKind.lent, 350000, due: '2026-12-25'),
        loan('b', LoanKind.gotBack, 150000, date: '2026-12-10'),
      ];
      expect(planReminders(buildPrivateBooks(part, people), now: noon).first.title, 'Ravi owes you ₹2,000');
      final all = [...part, loan('c', LoanKind.gotBack, 200000, date: '2026-12-11')];
      expect(planReminders(buildPrivateBooks(all, people), now: noon), isEmpty);
    });

    test('work in the other direction, and skip debts with no date', () {
      final books = buildPrivateBooks([
        loan('a', LoanKind.borrowed, 90000, person: 'p', due: '2026-12-23'),
        loan('b', LoanKind.lent, 5000),
      ], people);
      final plan = planReminders(books, now: noon);
      expect(plan.first.title, 'You owe Priya ₹900');
      expect(plan.any((r) => r.title.contains('Ravi')), isFalse);
    });

    test("say nothing about who or how much when the app is locked", () {
      final books = buildPrivateBooks([loan('a', LoanKind.lent, 350000, due: '2026-12-25', note: 'Bike')], people);
      for (final r in planReminders(books, now: noon, hideDetails: true)) {
        expect('${r.title} ${r.body}', isNot(matches(RegExp(r'Ravi|3,500|Bike'))));
        expect(r.path, '/private');
      }
    });

    test('tell you before free time ends, once for bills that end in the same week', () {
      final free = Terms(freeUntil: day('2027-01-10'), rate: 2);
      Entry bill(String id, int amount, Terms? terms, {String title = 'Rent'}) => Entry(
        id: id,
        groupId: 'g',
        kind: EntryKind.expense,
        title: title,
        amount: amount,
        currency: 'INR',
        date: day('2026-12-20'),
        paid: {'b': amount},
        owed: {'a': amount},
        terms: terms,
      );
      GroupBook book(List<Entry> all, {String me = 'asha'}) => GroupBook(
        const Group(
          id: 'g',
          name: 'Flat 402',
          kind: GroupKind.home,
          currency: 'INR',
          uids: ['asha'],
          members: {
            'a': Member(id: 'a', name: 'Asha', uid: 'asha'),
            'b': Member(id: 'b', name: 'Bala', uid: 'bala'),
          },
        ),
        all,
        me,
      );
      final plan = planReminders(
        const [],
        shared: [
          book([
            bill('1', 300000, free),
            bill('2', 100000, free.until(day('2027-01-14'))),
            bill('3', 50000, free.until(day('2027-02-20')), title: 'Lamp'),
            bill('4', 90000, null),
          ]),
        ],
        now: noon,
      );
      expect(plan.map((r) => dayKey(r.at)), ['2027-01-07', '2027-01-10', '2027-02-17', '2027-02-20']);
      expect(plan[0].title, 'You owe ₹4,000 in Flat 402');
      expect(plan[0].body, 'Free until 10 Jan, then about ₹80 more a month');
      expect(plan[1].body, 'Last free day, then about ₹80 more a month');
      expect(plan[2].body, 'Free until 20 Feb, for Lamp, then about ₹10 more a month');
      expect(plan[0].path, '/groups/g');
      // Not whoever is owed, and not for a few paise.
      expect(
        planReminders(
          const [],
          shared: [
            book([bill('1', 300000, free)], me: 'bala'),
          ],
          now: noon,
        ),
        isEmpty,
      );
      expect(
        planReminders(
          const [],
          shared: [
            book([bill('1', 4000, free)]),
          ],
          now: noon,
        ),
        isEmpty,
      );
      final locked = planReminders(
        const [],
        shared: [
          book([bill('1', 300000, free)]),
        ],
        now: noon,
        hideDetails: true,
      );
      expect('${locked.map((r) => '${r.title} ${r.body}')}', isNot(matches(RegExp('3,000|Flat|Rent'))));
    });

    test('and for a personal debt with free time but no date to pay', () {
      final l = Loan(
        id: 'x',
        personId: 'r',
        kind: LoanKind.borrowed,
        amount: 500000,
        currency: 'INR',
        date: day('2026-12-20'),
        terms: Terms(freeUntil: day('2027-01-05'), rate: 2),
      );
      final plan = planReminders(buildPrivateBooks([l], people), now: noon);
      expect(plan.map((r) => dayKey(r.at)), ['2027-01-02', '2027-01-05']);
      expect(plan.first.title, 'You owe Ravi ₹5,000');
      expect(plan.first.body, 'Free until 5 Jan, then 2% a month');
    });

    test('never fall in the past, and there are never too many', () {
      final late = [for (var i = 0; i < 40; i++) loan('l$i', LoanKind.lent, 100, due: '2026-12-${10 + i % 15}')];
      final plan = planReminders(buildPrivateBooks(late, people), now: noon);
      expect(plan.length, 60);
      expect(plan.every((r) => r.at.isAfter(noon)), isTrue);
    });
  });

  group('asking for money back', () {
    test('reads naturally', () {
      expect(
        reminderText(
          name: 'Ravi Kumar',
          amount: 350000,
          currency: 'INR',
          reason: 'Bike repair',
          since: day('2026-11-28'),
          upiId: 'asha@okaxis',
        ),
        'Hi Ravi, a small reminder about the ₹3,500 for bike repair from 28 Nov. You can send it to asha@okaxis. Thank you!',
      );
      expect(
        reminderText(name: 'Priya', amount: 5000, currency: 'INR', reason: 'UPI transfer'),
        'Hi Priya, a small reminder about the ₹50 for UPI transfer. Thank you!',
      );
    });

    test('WhatsApp numbers get their country code', () {
      expect(whatsAppNumber('98765 43210'), '919876543210');
      expect(whatsAppNumber('098765 43210'), '919876543210');
      expect(whatsAppNumber('+91 98765-43210'), '919876543210');
      expect(whatsAppNumber('+971 50 123 4567'), '971501234567');
      expect(whatsAppNumber('00971501234567'), '971501234567');
      expect('${whatsAppLink('Hi & bye', phone: '9876543210')}', 'https://wa.me/919876543210?text=Hi%20%26%20bye');
      expect('${whatsAppLink('Hi')}', 'https://wa.me/?text=Hi');
    });

    test('UPI codes carry the amount to the paisa', () {
      expect(
        upiLink(id: 'asha@okaxis', name: 'Asha R', amount: 123450, note: 'Goa trip'),
        'upi://pay?pa=asha@okaxis&pn=Asha%20R&am=1234.50&cu=INR&tn=Goa%20trip',
      );
      expect(isUpiId('9876543210@ybl'), isTrue);
      expect(isUpiId(' asha.r-1@okhdfcbank '), isTrue);
      expect(isUpiId('asha@gmail.com'), isFalse);
      expect(isUpiId('asha'), isFalse);
      expect(upiProblem(''), isNull);
      expect(upiProblem('asha@okbank'), isNull);
      expect(upiProblem('asha'), contains('name@bank'));
    });
  });

  group('the PIN', () {
    late SharedPreferences prefs;
    late Pin pin;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      pin = Pin(prefs);
      await pin.set('4821');
    });

    test('is checked, and never kept as typed', () async {
      expect(await pin.check('4821'), isTrue);
      expect(await pin.check('1234'), isFalse);
      expect(prefs.getKeys().map((k) => '${prefs.get(k)}').join(' '), isNot(contains('4821')));
    });

    test('makes you wait after five wrong tries, even with the right one', () async {
      for (var i = 0; i < 5; i++) {
        expect(await pin.check('000$i'), isFalse);
      }
      expect(pin.wait.inSeconds, inInclusiveRange(25, 30));
      expect(await pin.check('4821'), isFalse);
      await prefs.setInt('pinWait', 0);
      expect(await pin.check('4821'), isTrue);
      expect(pin.wait, Duration.zero);
    });

    test('can be removed', () async {
      await pin.clear();
      expect(pin.isSet, isFalse);
      expect(prefs.getKeys(), isEmpty);
    });
  });
}
