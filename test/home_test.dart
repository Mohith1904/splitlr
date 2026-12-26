import 'package:splitlr/core/figures.dart';
import 'package:splitlr/core/loans.dart';
import 'package:splitlr/core/pictures.dart';
import 'package:splitlr/data/books.dart';
import 'package:splitlr/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

const me = 'me';
const ravi = Person(id: 'r', name: 'Ravi Kumar', upiId: 'ravi@okbank');
const priya = Person(id: 'p', name: 'Priya');
const dev = Person(id: 'd', name: 'Dev');

/// A group with you and [others], where each owes you the amount given. A minus
/// means you owe them.
GroupBook book(String id, Map<Person, int> others, {GroupKind kind = GroupKind.trip, String currency = 'INR'}) {
  final group = Group(
    id: id,
    name: id,
    kind: kind,
    currency: currency,
    members: {
      'm0': const Member(id: 'm0', name: 'Asha', uid: me),
      for (final p in others.keys) 'm-${p.id}': Member(id: 'm-${p.id}', name: p.name, contact: '$me/${p.id}'),
    },
    uids: const [me],
    simplify: false,
  );
  var n = 0;
  return GroupBook(group, [
    for (final MapEntry(key: p, value: amount) in others.entries)
      Entry(
        id: '${n++}',
        groupId: id,
        kind: EntryKind.expense,
        title: 'Bill',
        amount: amount.abs(),
        currency: currency,
        date: DateTime(2026, 12, 20),
        paid: {(amount > 0 ? 'm0' : 'm-${p.id}'): amount.abs()},
        owed: {(amount > 0 ? 'm-${p.id}' : 'm0'): amount.abs()},
      ),
  ], me);
}

PrivateBook private(Person p, int amount, {String currency = 'INR'}) => buildPrivateBooks(
  [
    Loan(
      id: 'l-${p.id}',
      personId: p.id,
      kind: amount > 0 ? LoanKind.lent : LoanKind.borrowed,
      amount: amount.abs(),
      currency: currency,
      date: DateTime(2026, 12, 10),
    ),
  ],
  [p],
).single;

void main() {
  final books = [
    book('Goa', {ravi: -235000, priya: 211100}),
    book('Dubai', {ravi: -321500}),
    book('Ravi', {ravi: 50000}, kind: GroupKind.direct),
  ];
  final notes = [private(ravi, 150000), private(dev, 350000)];
  final friends = buildFriends(books, const [ravi, priya, dev], me);
  Standings show(Kind kind, {List<PrivateBook>? personal, double? Function(String)? rate}) =>
      buildStandings(friends, personal ?? notes, kind, 'INR', rate ?? (_) => 1);
  List<(String, int)> list(List<Standing> l) => [for (final s in l) (s.name, s.total)];

  group('who owes what', () {
    test('groups, no group and personal add up to everything', () {
      final [all, groups, solo, personal] = [for (final k in Kind.values) show(k)];
      expect(groups.net, -235000 + 211100 - 321500);
      expect(solo.net, 50000);
      expect(personal.net, 150000 + 350000);
      expect(all.net, groups.net + solo.net + personal.net);
    });

    test('each person is one line, however many places they are in', () {
      final all = show(Kind.all);
      expect(list(all.owe), [('Ravi Kumar', -235000 - 321500 + 50000 + 150000)]);
      final r = all.owe.single;
      expect(r.parts.map((p) => (p.kind, p.amount)), [
        (Kind.groups, -321500),
        (Kind.groups, -235000),
        (Kind.personal, 150000),
        (Kind.solo, 50000),
      ]);
      expect(r.key, 'p-r');
      expect(r.upiId, 'ravi@okbank');
      expect(r.hasPrivate, isTrue);
    });

    test('the biggest amount comes first', () {
      expect(list(show(Kind.all).owed), [('Dev', 350000), ('Priya', 211100)]);
      expect(show(Kind.all).owedTotal, 561100);
    });

    test('each kind only counts its own', () {
      expect(list(show(Kind.groups).owe), [('Ravi Kumar', -556500)]);
      expect(list(show(Kind.groups).owed), [('Priya', 211100)]);
      expect(show(Kind.solo).owe, isEmpty);
      expect(list(show(Kind.solo).owed), [('Ravi Kumar', 50000)]);
      expect(list(show(Kind.personal).owed), [('Dev', 350000), ('Ravi Kumar', 150000)]);
      expect(show(Kind.groups).owe.single.hasPrivate, isFalse);
    });

    test('private debts leave no trace when they are hidden', () {
      final all = show(Kind.all, personal: const []);
      expect(all.owed.map((s) => s.name), ['Priya']);
      expect(all.owe.single.hasPrivate, isFalse);
      expect(show(Kind.personal, personal: const []).isEmpty, isTrue);
    });

    test('someone whose debts cancel out is even', () {
      final even = buildStandings(friends, [private(ravi, 506500)], Kind.all, 'INR', (_) => 1);
      expect(even.owe, isEmpty);
      expect(even.owed.map((s) => s.name), ['Priya']);
    });

    test('other currencies are converted, and left out until there is a rate', () {
      final abroad = buildFriends(
        [
          book('Dubai', {ravi: -10000}, currency: 'AED'),
          book('Goa', {ravi: -5000}),
        ],
        const [ravi],
        me,
      );
      final known = buildStandings(abroad, const [], Kind.all, 'INR', (from) => from == 'AED' ? 25 : 1);
      expect(known.oweTotal, 255000);
      expect(known.owe.single.currency, isNull);
      expect(known.missing, isEmpty);

      final unknown = buildStandings(abroad, const [], Kind.all, 'INR', (from) => from == 'AED' ? null : 1);
      expect(unknown.oweTotal, 5000);
      expect(unknown.missing, {'AED'});

      final alone = buildFriends(
        [
          book('Dubai', {ravi: -10000}, currency: 'AED'),
        ],
        const [ravi],
        me,
      );
      final only = buildStandings(alone, const [], Kind.all, 'INR', (from) => from == 'AED' ? null : 1);
      expect(only.owe.single.side, -1, reason: 'still listed, in dirhams');
      expect((only.owe.single.currency, only.owe.single.exact), ('AED', -10000));
    });
  });

  group('wooden figures', () {
    test('friends look different for as long as there are enough', () {
      final all = giveFigures(const {}, [for (var i = 0; i < figureCount; i++) 'Friend $i']);
      expect(all.values.toSet().length, figureCount);
      final more = giveFigures(all, ['One more']);
      expect(more['one more'], inInclusiveRange(1, figureCount));
    });

    test('nobody changes when someone new arrives', () {
      final first = giveFigures(const {'ravi kumar': 2}, ['Ravi Kumar', 'Priya']);
      expect(first['ravi kumar'], 2);
      expect(first['priya'], isNot(2));
      final later = giveFigures(first, ['Aarav', 'Ravi Kumar', 'Priya']);
      expect(later['priya'], first['priya']);
      expect(figureFor(' RAVI kumar ', later), 2);
    });

    test('a figure that no longer exists is replaced', () {
      expect(figureFor('Ravi', const {'ravi': 99}), inInclusiveRange(1, figureCount));
    });
  });

  group('pictures', () {
    test('a bill gets the picture that fits its name', () {
      expect(billPicture('Airport taxi', 'transport'), 'cab');
      expect(billPicture('Train tickets', 'transport'), 'train');
      expect(billPicture('Movie tickets', 'fun'), 'movie');
      // Any of a whole set, but always the same for the same bill.
      expect(lookAt('Birthday dinner')!.pictures, contains(billPicture('Birthday dinner', 'food', seed: 'x')));
      expect(billPicture('Wifi', 'bills'), 'wifi');
    });

    test('the category decides when the two disagree', () {
      expect(billPicture('Milk for coffee', 'groceries'), 'milk');
      expect(usualPictures('stay'), contains(billPicture('Something', 'stay')));
      expect(billPicture('Taxi', 'other'), 'cab');
      expect(billPicture('Something', 'other'), 'other');
    });

    test('a group gets a cover that suits it, always the same one', () {
      expect(usualCover('Goa trip', 'trip', 'x'), 'beach');
      expect(usualCover('Leh Ladakh', 'trip', 'x'), 'snow');
      expect(usualCover('Sunday football', 'other', 'x'), 'turf');
      for (final kind in GroupKind.values) {
        for (final id in ['a', 'b', 'c', 'zz']) {
          expect(covers, contains(usualCover('Untitled', kind.name, id)));
        }
      }
      expect(usualCover('Us', 'trip', 'abc'), usualCover('Us', 'trip', 'abc'));
    });
  });
}
