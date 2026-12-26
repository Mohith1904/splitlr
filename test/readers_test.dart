import 'package:splitlr/core/bill_reader.dart';
import 'package:splitlr/core/dates.dart';
import 'package:splitlr/core/quick_add.dart';
import 'package:splitlr/core/split.dart';
import 'package:splitlr/core/splitwise_csv.dart';
import 'package:flutter_test/flutter_test.dart';

const people = [
  QuickPerson('r', 'Ravi Kumar'),
  QuickPerson('p', 'Priya'),
  QuickPerson('a', 'Arjun'),
  QuickPerson('s', 'Sai Teja'),
];
const groups = [
  QuickGroup('g1', 'Goa trip', {'r', 'p'}),
  QuickGroup('g2', 'Flat 402', {'a'}),
];
final now = parseDay('2026-12-22'); // a Tuesday

QuickAdd q(String s, {Map<String, int> balances = const {}}) =>
    parseQuickAdd(s, people: people, groups: groups, now: now, balances: balances)!;

List<String?> ids(QuickAdd r) => r.people.map((p) => p.id).toList();

void main() {
  group('quick add: expenses', () {
    test('the example from the feature list', () {
      final r = q('dinner 1200 with Ravi and Priya');
      expect(r.kind, QuickKind.expense);
      expect(r.amount, 120000);
      expect(r.title, 'Dinner');
      expect(ids(r), ['r', 'p']);
      expect(r.payer, isNull);
      expect(r.includeMe, isTrue);
      expect(r.mode, SplitMode.equal);
      expect(r.category?.id, 'food');
    });
    test('many ways to write an amount', () {
      for (final (s, minor) in [
        ('1200', 120000), ('1,200', 120000), ('₹1200', 120000), ('rs 1200', 120000), ('Rs.1200', 120000), //
        ('1200rs', 120000), ('1200/-', 120000), ('1.2k', 120000), ('1200 rupees', 120000), ('99.50', 9950),
        ('1.5 lakh', 15000000), ('2l', 20000000),
      ]) {
        expect(q('dinner $s with ravi').amount, minor, reason: s);
      }
      final usd = q(r'hotel $80 with ravi');
      expect((usd.amount, usd.currency), (8000, 'USD'));
      expect(q('lunch 40 aed with priya').currency, 'AED');
    });
    test('who paid', () {
      expect(q('Ravi paid 900 for lunch with Priya').payer?.id, 'r');
      expect(q('lunch 900 paid by priya with ravi').payer?.id, 'p');
      expect(q('I paid 900 for lunch with ravi').payer, isNull);
      expect(q('Ravi paid 900 for lunch with Priya').title, 'Lunch');
    });
    test('groups, by full name or part of it', () {
      final r = q('petrol 2000 in goa');
      expect((r.group?.id, r.title, r.kind), ('g1', 'Petrol', QuickKind.expense));
      expect(q('Goa trip boat ride 3000').group?.id, 'g1');
      expect(q('wifi 799 #flat 402').group?.id, 'g2');
      expect(q('wifi 799 #flat 402').amount, 79900);
    });
    test('dates', () {
      expect(dayKey(q('tea 40 yesterday with ravi').date!), '2026-12-21');
      expect(dayKey(q('tea 40 day before yesterday').date!), '2026-12-20');
      expect(dayKey(q('tea 40 3 days ago').date!), '2026-12-19');
      expect(dayKey(q('movie 600 last friday with priya').date!), '2026-12-18');
      expect(dayKey(q('movie 600 on 12 dec').date!), '2026-12-12');
      expect(dayKey(q('movie 600 dec 12').date!), '2026-12-12');
      expect(dayKey(q('movie 600 12/11/2026').date!), '2026-11-12');
      expect(q('tea 40 3 days ago').amount, 4000);
      expect(q('movie 600 on 12 dec').title, 'Movie');
    });
    test('uneven splits', () {
      final r = q('rent 20000 with arjun 60/40');
      expect((r.mode, r.myShare, r.shares.values.single), (SplitMode.percent, 60, 40));
      final e = q('dinner 1200 ravi 300 priya 500');
      expect(e.mode, SplitMode.exact);
      expect(e.amount, 120000);
      expect(e.shares.values, [30000, 50000]);
      expect(e.myShare, 40000);
    });
    test('paying for someone else entirely', () {
      final r = q('paid 500 for ravi');
      expect(r.includeMe, isFalse);
      expect(ids(r), ['r']);
      expect(q('movie 500 for me and ravi').includeMe, isTrue);
    });
    test('descriptions keep their middle words', () {
      expect(q('lunch at Truffles 850 with ravi').title, 'Lunch at Truffles');
      expect(q('bread and butter 120 with priya').title, 'Bread and butter');
      expect(q('1200 dinner with ravi, priya & arjun').people.length, 3);
    });
    test('new names, but never ordinary words', () {
      final r = q('coffee 300 with Kiran and Meena Iyer');
      expect(r.people.map((p) => p.name), ['Kiran', 'Meena Iyer']);
      expect(r.people.every((p) => p.isNew), isTrue);
      expect(q('pizza 600 with friends').people, isEmpty);
      expect(q('dinner 800 with ravi and drinks').people.length, 1);
    });
    test('small typing slips in names', () {
      expect(ids(q('dinner 1200 with Pryia')), ['p']);
      expect(ids(q('dinner 1200 with arjan')), ['a']);
    });
    test('the biggest or marked number wins', () {
      final r = q('2 coffees 300 with ravi');
      expect((r.amount, r.title), (30000, '2 coffees'));
    });
    test('no people and no group is personal spending', () {
      final r = q('auto 120');
      expect((r.kind, r.title, r.category?.id), (QuickKind.personal, 'Auto', 'transport'));
    });
    test('still useful when something is missing', () {
      expect(q('dinner with ravi').amount, isNull);
      expect(q('500').title, '');
      expect(parseQuickAdd('   '), isNull);
    });
  });

  group('quick add: private debts', () {
    void check(String s, QuickKind kind, {Map<String, int> balances = const {}, int amount = 50000}) {
      final r = q(s, balances: balances);
      expect(r.kind, kind, reason: s);
      expect(r.amount, amount, reason: s);
      expect(ids(r), ['r'], reason: s);
    }

    test('lending', () {
      for (final s in [
        'lent 500 to Ravi', 'lent ravi 500', 'gave 500 to ravi', 'gave Ravi 500', 'Ravi borrowed 500', //
        'ravi owes me 500', 'loaned ravi 500 yesterday', 'udhar 500 to ravi', 'Ravi took 500',
      ]) {
        check(s, QuickKind.lent);
      }
    });
    test('borrowing', () {
      for (final s in [
        'borrowed 500 from Ravi', 'took 500 from ravi', 'I owe ravi 500', 'ravi lent me 500', 'Ravi gave me 500', //
      ]) {
        check(s, QuickKind.borrowed);
      }
    });
    test('being paid back', () {
      for (final s in [
        'Ravi paid me back 500', 'ravi paid back 500', 'Ravi returned 500', 'got back 500 from ravi', //
        'received 500 from ravi', 'ravi paid me 500',
      ]) {
        check(s, QuickKind.gotBack);
      }
    });
    test('paying back', () {
      for (final s in ['paid ravi back 500', 'paid back 500 to ravi', 'returned 500 to ravi', 'repaid ravi 500']) {
        check(s, QuickKind.paidBack);
      }
    });
    test('unclear wording goes by who already owes whom', () {
      check('paid ravi 500', QuickKind.lent);
      check('paid ravi 500', QuickKind.paidBack, balances: {'r': -80000});
      check('got 500 from ravi', QuickKind.borrowed);
      check('got 500 from ravi', QuickKind.gotBack, balances: {'r': 80000});
      check('Ravi gave me 500', QuickKind.gotBack, balances: {'r': 80000});
    });
    test('keeps the reason', () {
      final r = q('lent 2000 to Sai Teja for bike repair');
      expect((r.title, r.people.single.id, r.amount), ('Bike repair', 's', 200000));
    });
    test('lending to someone new', () {
      final r = q('lent 700 to Kiran');
      expect((r.kind, r.people.single.name, r.people.single.isNew), (QuickKind.lent, 'Kiran', true));
    });
  });

  group('bills', () {
    BillGuess read(String s) => readBill(s.trim().split('\n'), 'INR', now: now);

    test('restaurant bill with quantity, rate and amount columns', () {
      final b = read('''
SPICE GARDEN
12, MG Road, Bengaluru
GSTIN: 29ABCDE1234F1Z5
Bill No: 1042      Date: 20/12/2026
Table: 7
Item            Qty   Rate    Amount
Paneer Tikka     1    280.00   280.00
Butter Naan      4     45.00   180.00
Dal Makhani      1    240.00   240.00
Lime Soda        3     70.00   210.00
Sub Total                      910.00
CGST @2.5%                      22.75
SGST @2.5%                      22.75
Service Charge 5%               45.50
Grand Total                   1001.00
Thank you visit again
''');
      expect(b.items.map((i) => (i.name, i.qty, i.amount)), [
        ('Paneer Tikka', 1, 28000), ('Butter Naan', 4, 18000), ('Dal Makhani', 1, 24000), ('Lime Soda', 3, 21000), //
      ]);
      expect((b.extras.tax, b.extras.service, b.total, b.gap), (4550, 4550, 100100, 0));
      expect((b.shop, dayKey(b.date!)), ('Spice Garden', '2026-12-20'));
    });

    test('an address, a PIN code and phone numbers are not items', () {
      // What Android really read from a photographed bill.
      final b = read('''
SEA BREEZE CAFE
Calangute, Goa 403516
GSTIN: 30ABCDE1234F1Z5
Ph: 98765 43210
Bill No: 1842   12/12/2026
Table: 7   21:14
Item   Qty   Rate   Amount
Garlic Prawns   1   520.00   520.00
Fish Thali   2   350.00   700.00
Veg Biryani   1   280.00   280.00
Lime Soda   3   90.00   270.00
Sub Total   1770.00
CGST @2.5%   44.25
SGST @2.5%   44.25
Service Charge   88.50
GRAND TOTAL   1947.00
Thank you! Visit again
''');
      expect(b.items.map((i) => (i.name, i.qty, i.amount)), [
        ('Garlic Prawns', 1, 52000), ('Fish Thali', 2, 70000), ('Veg Biryani', 1, 28000), ('Lime Soda', 3, 27000), //
      ]);
      expect((b.shop, b.total, b.gap, dayKey(b.date!)), ('Sea Breeze Cafe', 194700, 0, '2026-12-12'));

      // No column titles, and the PIN code is written with a space.
      final c = read('''
KFC
Shop 12, Forum Mall
Bengaluru 560 095
98765 43210
Order 4512
20-Dec-2026 9:14 PM
2 x ZINGER BURGER   398
PEPSI 500ML   60
Total   458
''');
      expect(c.items.map((i) => (i.name, i.qty, i.amount)), [('Zinger Burger', 2, 39800), ('Pepsi 500ML', 1, 6000)]);
      expect((c.shop, c.total, c.gap), ('KFC', 45800, 0));

      // Nothing but a total to go by.
      final d = read('''
Hotel Annapoorna
Coimbatore 641002
Tea   20.00
Dosa   80.00
''');
      expect(d.items.map((i) => i.name), ['Tea', 'Dosa']);
    });

    test('dishes whose names look like something else', () {
      final b = read('''
CASH MEMO
SHREE SAGAR
VEGETABLE BIRYANI   220.00
KOTHU PAROTTA   180.00
GRAND THALI   450.00
DATE MILKSHAKE   120.00
WELCOME DRINK   90.00
VAT 69 30ML   300.00
GROUND COFFEE   150.00
SARSON TEL 1L   180.00
MOBILE COVER   299.00
CGST@2.5%   49.73
SGST@2.5%   49.73
TOTAL TAX   99.46
ROUND OFF   -0.46
NET   2088.00
''');
      expect(b.items.map((i) => i.name), [
        'Vegetable Biryani', 'Kothu Parotta', 'Grand Thali', 'Date Milkshake', 'Welcome Drink', //
        'Vat 69 30ML', 'Ground Coffee', 'Sarson Tel 1L', 'Mobile Cover',
      ]);
      expect((b.shop, b.extras.tax, b.extras.service, b.total, b.gap), ('Shree Sagar', 9946, -46, 208800, 0));
    });

    test('supermarket and petrol bills', () {
      final b = read('''
AVENUE SUPERMARTS LTD
TAX INVOICE
Bill No: 123456   Date: 20/12/2026
HSN   Particulars   Qty   Rate   Value
1006   INDIA GATE BASMATI 5KG   1   599.00   599.00
0401   AMUL TAAZA 1L   2   54.00   108.00
Items: 2   Qty: 3   707.00
GST IND   Taxable Amount   CGST   SGST
1)   673.33   16.83   16.83
CASH   707.00
''');
      expect(b.items.map((i) => (i.name, i.qty, i.amount)), [
        ('India Gate Basmati 5KG', 1, 59900), ('Amul Taaza 1L', 2, 10800), //
      ]);
      expect((b.total ?? b.sum, b.extras.tax), (70700, 0));

      final p = read('''
INDIAN OIL
Bill No: 5521
Rate   102.50
Volume   10.50
Amount   1076.25
''');
      expect((p.shop, p.items.length, p.total), ('Indian Oil', 0, 107625));
    });

    test('a total before tax, then another after it', () {
      final b = read('''
Udupi Grand
Masala Dosa   2   90.00   180.00
Total   180.00
GST 5%   9.00
Total   189.00
Total Points   450
''');
      expect((b.items.single.qty, b.total, b.gap), (2, 18900, 0));
    });

    test('a misread total does not throw the items away', () {
      final b = read('''
Udupi Grand
Masala Dosa   180
Filter Coffee   60
Total   24
''');
      expect((b.items.length, b.total, b.gap), (2, 2400, -21600));
    });

    test('delivery order screenshot with discount', () {
      final b = read('''
Meghana Foods
1 x Chicken Biryani    ₹349
2 x Raita    ₹60
Item Total    ₹409
Delivery fee    ₹35
Platform fee    ₹6
GST and restaurant charges    ₹28.40
Discount (TRYNEW)    -₹80
To Pay    ₹398.40
''');
      expect(b.items.map((i) => (i.name, i.qty, i.amount)), [('Chicken Biryani', 1, 34900), ('Raita', 2, 6000)]);
      expect(b.extras.discount, 8000);
      expect((b.total, b.gap), (39840, 0));
    });

    test('misread digits and a price on the next line', () {
      final b = read('''
CAFE
Cold Coffee       18O.00
Veg Sandwich
150.00
Total   330.00
''');
      expect(b.items.map((i) => i.amount), [18000, 15000]);
      expect(b.items.last.name, 'Veg Sandwich');
      expect(b.gap, 0);
    });

    test('scattered pieces are put back into rows', () {
      final rows = joinRows(const [
        TextPiece('280.00', 300, 101, 350, 119),
        TextPiece('Naan', 10, 130, 60, 148),
        TextPiece('Paneer Tikka', 10, 100, 120, 118),
        TextPiece('45.00', 300, 131, 350, 149),
      ]);
      expect(rows, ['Paneer Tikka   280.00', 'Naan   45.00']);
    });
  });

  group('Splitwise import', () {
    const csv = '''
Date,Description,Category,Cost,Currency,Me,Ravi K,Priya

2026-01-05,Dinner,Dining out,900.00,INR,600.00,-300.00,-300.00
2026-01-06,"Taxi, airport",Taxi,100.00,INR,-33.33,66.67,-33.33
2026-01-08,Ravi K paid Me,Payment,200.00,INR,-200.00,200.00,0.00
2026-01-09,Hotel,Hotel,80.00,USD,40.00,0.00,-40.00

2026-12-22,Total balance, , ,INR,366.67,-33.33,-333.33
''';
    test('rebuilds expenses and balances', () {
      final r = readSplitwise(csv);
      expect(r.people, ['Me', 'Ravi K', 'Priya']);
      expect((r.lines.length, r.skipped, r.currency), (4, 0, 'INR'));
      expect(r.lines[0].paid, {'Me': 90000});
      expect(r.lines[0].owed, {'Ravi K': 30000, 'Priya': 30000, 'Me': 30000});
      expect((r.lines[1].title, r.lines[1].category), ('Taxi, airport', 'transport'));
      expect(r.lines[2].isPayment, isTrue);
      expect(r.lines[2].paid, {'Ravi K': 20000});
      expect(r.lines[2].owed, {'Me': 20000});
      expect(r.lines[3].currency, 'USD');
      for (final l in r.lines) {
        expect(l.paid.values.fold<int>(0, (a, b) => a + b), l.amount);
        expect(l.owed.values.fold<int>(0, (a, b) => a + b), l.amount);
      }
    });
    test('says so when the file is something else', () {
      expect(() => readSplitwise('a,b,c\n1,2,3'), throwsA(isA<ImportProblem>()));
    });
  });
}
