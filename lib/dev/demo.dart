import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/balances.dart';
import '../core/dates.dart';
import '../core/interest.dart';
import '../core/loans.dart';
import '../core/pictures.dart';
import '../core/split.dart';
import '../data/doc_store.dart';
import '../data/ledger.dart';
import '../data/local_store.dart';
import '../data/models.dart';

/// Rupees on 22 December 2026. The preview can't look rates up.
const _rupees = {
  'AED': 25.161,
  'EUR': 98.87,
  'GBP': 118.16,
  'LKR': 0.2774,
  'NPR': 0.62442,
  'SGD': 71.024,
  'THB': 2.7067,
  'USD': 92.4,
};

/// Saves those rates where [Rates] looks when it can't reach the service.
Future<void> seedRates(SharedPreferences prefs) async {
  for (final MapEntry(key: code, value: rate) in _rupees.entries) {
    await prefs.setDouble('rate:$code:INR:last', rate);
  }
}

/// Fills the app with believable data for screenshots, tests and the preview.
/// Not compiled into the real app. [more] fills it the way the designs show it:
/// ten friends, three groups, a trip abroad with a shared pool, a bill split by
/// item, comments, and debts only you know about.
Future<void> seedDemo(LocalStore real, SharedPreferences prefs, {bool more = false}) async {
  // Made in memory, then saved in one go. One record at a time takes seconds in
  // a browser.
  final store = LocalStore(await newDatabaseFactoryMemory().openDatabase('demo'));
  await (more ? _fillShowcase(store) : _fill(store));
  await real.clear();
  await real.commit([
    for (final MapEntry(key: path, value: data) in (await store.everything()).entries) SetDoc(path, data),
  ]);
  await prefs.setString('guestName', 'Asha');
}

Future<void> _fill(LocalStore store) async {
  const me = Me(uid: Me.guestUid, name: 'Asha', guest: true);
  final l = Ledger(store, me);
  await l.ensureProfile();
  await l.editProfile(upiId: 'asha@okbank');
  final t = today();
  DateTime ago(int days) => addDays(t, -days);

  final ravi = await l.addPerson('Ravi Kumar', upiId: 'ravi@okbank', phone: '9800000001');
  final priya = await l.addPerson('Priya Nair');
  final arjun = await l.addPerson('Arjun');
  final meena = await l.addPerson('Meena Iyer');
  final kabir = await l.addPerson('Kabir');

  Future<Group> load(String id) async => Group.from((await store.read('groups/$id'))!);

  Future<void> spend(
    Group g,
    String title,
    int rupees,
    String payer,
    int days,
    String category, {
    SplitSpec? split,
    String currency = 'INR',
    double rate = 1,
    String? note,
    Repeat? repeat,
  }) {
    String id(String name) =>
        name == 'me' ? g.memberOf(me.uid)!.id : g.members.values.firstWhere((m) => m.name.startsWith(name)).id;
    final minor = rupees * 100;
    final s = split ?? SplitSpec.equally(g.active.map((m) => m.id));
    return l.saveEntry(
      g,
      Entry(
        id: '',
        groupId: g.id,
        kind: EntryKind.expense,
        title: title,
        amount: minor,
        currency: currency,
        rate: rate,
        date: ago(days),
        paid: {(payer == 'pool' ? poolId : id(payer)): minor},
        owed: computeSplit(minor, currency, s).owed,
        split: s,
        category: category,
        pic: _seen(title),
        note: note,
      ),
      repeat: repeat,
    );
  }

  final goa = await load(
    await l.createGroup(
      name: 'Goa trip',
      kind: GroupKind.trip,
      currency: 'INR',
      members: [
        NewMember('Ravi Kumar', person: ravi),
        NewMember('Priya Nair', person: priya),
        NewMember('Arjun', person: arjun),
      ],
    ),
  );
  await spend(goa, 'Beach house, 3 nights', 18000, 'me', 12, 'stay');
  await spend(goa, 'Scooter rental', 3200, 'Ravi', 11, 'transport');
  await spend(goa, 'Dinner at Thalassa', 5460, 'Priya', 11, 'food', note: 'Ravi had the lobster');
  await spend(goa, 'Sunset cruise', 4000, 'Arjun', 10, 'fun');
  await spend(goa, 'Petrol', 850, 'Ravi', 10, 'transport');
  await spend(goa, 'Groceries and drinks', 2275, 'me', 9, 'groceries');

  final flat = await load(
    await l.createGroup(
      name: 'Flat 402',
      kind: GroupKind.home,
      currency: 'INR',
      members: [
        NewMember('Meena Iyer', person: meena),
        NewMember('Kabir', person: kabir),
      ],
    ),
  );
  await spend(flat, 'Rent', 36000, 'Meena', 20, 'home', repeat: Repeat.monthly);
  await spend(flat, 'Electricity', 2140, 'Kabir', 8, 'bills');
  await spend(flat, 'Wifi', 999, 'me', 5, 'bills');
  await spend(flat, 'Vegetables and milk', 640, 'me', 2, 'groceries');
  final fm = flat.memberOf(me.uid)!.id;
  final mid = flat.members.values.firstWhere((m) => m.name.startsWith('Meena')).id;
  await l.recordPayment(flat, from: fm, to: mid, amount: 1000000, date: ago(6), method: 'upi');

  final two = await load(await l.directWith(ravi, const []));
  await spend(two, 'Movie tickets', 760, 'me', 3, 'fun');

  Future<void> loan(Person p, LoanKind k, int rupees, int days, {int? due, String? note, double rate = 0}) =>
      l.saveLoan(
        Loan(
          id: '',
          personId: p.id,
          kind: k,
          amount: rupees * 100,
          currency: 'INR',
          date: ago(days),
          due: due == null ? null : addDays(t, due),
          note: note,
          terms: rate == 0 ? null : Terms(freeUntil: ago(days), rate: rate, monthly: false),
        ),
      );
  await loan(ravi, LoanKind.lent, 5000, 46, note: 'Bike repair', due: -3);
  await loan(ravi, LoanKind.gotBack, 1500, 12);
  await loan(kabir, LoanKind.lent, 1200, 9, note: 'Concert ticket', due: 4);
  await loan(meena, LoanKind.borrowed, 800, 4, note: 'Cash for the cab');
  await loan(arjun, LoanKind.lent, 700, 90);
  await loan(arjun, LoanKind.gotBack, 700, 70);
  await loan(arjun, LoanKind.lent, 300, 40);
  await loan(arjun, LoanKind.gotBack, 300, 28);

  for (final (title, rupees, days, cat) in [
    ('Metro card', 500, 1, 'transport'),
    ('Lunch', 220, 1, 'food'),
    ('Running shoes', 3499, 6, 'shopping'),
    ('Dentist', 1500, 14, 'health'),
    ('Coffee', 180, 0, 'food'),
    ('Books', 899, 33, 'education'),
    ('Birthday gift for Mom', 2500, 38, 'gifts'),
    ('Train to Mysuru', 640, 64, 'transport'),
    ('New headphones', 5990, 95, 'shopping'),
  ]) {
    await l.saveSpend(
      Spend(
        id: '',
        title: title,
        amount: rupees * 100,
        currency: 'INR',
        date: ago(days),
        category: cat,
        pic: _seen(title),
      ),
    );
  }
  await l.setBudget('all', 2500000);
  await l.setBudget('food', 300000);
  await l.setBudget('shopping', 300000);
}

Future<void> _fillShowcase(LocalStore store) async {
  const me = Me(uid: Me.guestUid, name: 'Asha', guest: true);
  final l = Ledger(store, me);
  await l.ensureProfile();
  await l.editProfile(upiId: 'asha@example');
  await l.setFigures(const {
    'asha': 11, 'kabir': 1, 'ravi': 2, 'meena': 3, 'dev': 4, 'sana': 5, //
    'nisha': 6, 'priya': 7, 'arjun': 8, 'tara': 9, 'imran': 10,
  });
  final t = today();
  DateTime ago(int days) => addDays(t, -days);

  final people = <String, Person>{};
  for (final name in ['Kabir', 'Ravi', 'Meena', 'Arjun', 'Priya', 'Dev', 'Sana', 'Nisha', 'Imran', 'Tara']) {
    people[name] = await l.addPerson(name, upiId: '${name.toLowerCase()}@example');
  }

  Future<Group> load(String id) async => Group.from((await store.read('groups/$id'))!);
  String idIn(Group g, String name) =>
      name == 'me' ? g.memberOf(me.uid)!.id : g.members.values.firstWhere((m) => m.name == name).id;
  Future<Group> group(String name, GroupKind kind, List<String> who) async => load(
    await l.createGroup(
      name: name,
      kind: kind,
      currency: 'INR',
      members: [for (final p in who) NewMember(p, person: people[p])],
    ),
  );

  Future<void> bill(
    Group g,
    String title,
    num amount,
    String payer,
    int days,
    String category, {
    SplitSpec? split,
    String currency = 'INR',
    double rate = 1,
    Repeat? repeat,
    Terms? terms,
  }) {
    final minor = (amount * 100).round();
    final s = split ?? SplitSpec.equally(g.active.map((m) => m.id));
    return l.saveEntry(
      g,
      Entry(
        id: '',
        groupId: g.id,
        kind: EntryKind.expense,
        title: title,
        amount: minor,
        currency: currency,
        rate: rate,
        date: ago(days),
        paid: {(payer == 'pool' ? poolId : idIn(g, payer)): minor},
        owed: computeSplit(minor, currency, s).owed,
        split: s,
        terms: terms,
        category: category,
        pic: _seen(title),
      ),
      repeat: repeat,
    );
  }

  /// One last bill, split so that everyone ends up at the balance given. [payer]
  /// is left out: theirs follows from the others.
  Future<void> level(Group g, String title, String payer, int days, String category, Map<String, int> goal) async {
    final entries = [for (final d in await store.readAll('groups/${g.id}/entries')) Entry.from(g.id, d)];
    final net = foldPool(netBalances(entries.map((e) => e.line), 'INR'), g.poolHolder);
    final shares = {
      for (final MapEntry(key: who, value: rupees) in goal.entries)
        idIn(g, who): (net[idIn(g, who)] ?? 0) - rupees * 100,
    };
    final own = shares.values.reduce((a, b) => a > b ? a : b);
    final split = SplitSpec(mode: SplitMode.exact, values: {...shares, idIn(g, payer): own});
    await bill(g, title, shares.values.fold(own, (a, b) => a + b) / 100, payer, days, category, split: split);
  }

  final dubai = await group('Dubai weekend', GroupKind.trip, ['Kabir', 'Ravi']);
  final [mine, kabirs, ravis] = [
    for (final n in ['me', 'Kabir', 'Ravi']) idIn(dubai, n),
  ];
  await l.setPool(dubai, on: true, holder: mine);
  for (final from in [mine, kabirs, ravis]) {
    await l.recordPayment(dubai, from: from, to: poolId, amount: 1000000, date: ago(41), method: 'upi');
  }
  final aed = _rupees['AED']!;
  await bill(dubai, 'Desert safari', 540, 'pool', 40, 'fun', currency: 'AED', rate: aed);
  await bill(dubai, 'Museum tickets', 447, 'pool', 39, 'fun', currency: 'AED', rate: aed);
  await bill(dubai, 'Airport taxi', 85, 'Kabir', 38, 'transport', currency: 'AED', rate: aed);
  await bill(
    dubai,
    'Dinner by the creek',
    315,
    'Ravi',
    39,
    'food',
    currency: 'AED',
    rate: aed,
    split: SplitSpec(
      mode: SplitMode.items,
      items: [
        BillItem(name: 'Mixed grill', amount: 12000, shares: {mine: 1, kabirs: 1}),
        BillItem(name: 'Lamb biryani', amount: 11400, qty: 2, shares: {ravis: 2}),
        BillItem(name: 'Mint lemonade', amount: 6600, qty: 3, shares: {mine: 1, ravis: 1, kabirs: 1}),
      ],
      extras: const BillExtras(tax: 1500),
    ),
  );
  await level(await load(dubai.id), 'Hotel, 2 nights', 'Kabir', 38, 'stay', {'me': -9195, 'Ravi': 3215});

  final flat = await group('Flat 402', GroupKind.home, ['Meena']);
  await l.editGroup(flat, cover: 'flat');
  await bill(flat, 'Rent', 24000, 'Meena', 20, 'home', repeat: Repeat.monthly);
  await bill(flat, 'Electricity', 2140, 'Meena', 8, 'bills');
  await bill(flat, 'Wifi', 1000, 'me', 7, 'bills');
  await l.recordPayment(
    flat,
    from: idIn(flat, 'me'),
    to: idIn(flat, 'Meena'),
    amount: 1095000,
    date: ago(6),
    method: 'upi',
  );

  Future<void> between(
    String name,
    List<(String, num, String, int, String)> bills, {
    Map<String, Terms> terms = const {},
  }) async {
    final g = await load(await l.directWith(people[name]!, const []));
    for (final (title, amount, payer, days, category) in bills) {
      await bill(g, title, amount, payer, days, category, terms: terms[title]);
    }
  }

  await between('Tara', [('Chai and samosas', 100, 'me', 12, 'food')]);
  await between('Imran', [('Lunch', 370, 'me', 9, 'food')]);
  // Free for a few more days, and one whose free time is over.
  await between(
    'Ravi',
    [('Concert tickets', 4700, 'Ravi', 5, 'fun')],
    terms: {'Concert tickets': Terms(freeUntil: addDays(t, 6), rate: 2)},
  );
  final over = addMonths(ago(2), -1);
  await between(
    'Nisha',
    [('Cooking class', 2020, 'me', daysBetween(over, t) + 14, 'fun'), ('Movie', 740, 'Nisha', 2, 'fun')],
    terms: {'Cooking class': Terms(freeUntil: over, rate: 1)},
  );

  final goa = await group('Goa trip', GroupKind.trip, ['Arjun', 'Priya']);
  await bill(goa, 'Dinner at Thalassa', 5460, 'Priya', 3, 'food');
  await bill(goa, 'Sunset cruise', 3900, 'Arjun', 3, 'fun');
  await bill(goa, 'Scooter rental', 1500, 'Arjun', 3, 'transport');
  await level(goa, 'Beach house, 3 nights', 'me', 4, 'stay', {'Arjun': -3479, 'Priya': -1771});
  await bill(goa, 'Groceries', 2274, 'me', 1, 'groceries');
  await bill(goa, 'Breakfast', 627, 'Priya', 0, 'food');

  Future<void> loan(String name, LoanKind k, int rupees, int days, {int? due, String? note}) => l.saveLoan(
    Loan(
      id: '',
      personId: people[name]!.id,
      kind: k,
      amount: rupees * 100,
      currency: 'INR',
      date: ago(days),
      due: due == null ? null : addDays(t, due),
      note: note,
    ),
  );
  await loan('Dev', LoanKind.lent, 5000, 46, note: 'Bike repair', due: -3);
  await loan('Dev', LoanKind.gotBack, 1500, 12);
  await loan('Sana', LoanKind.lent, 1200, 9, note: 'Concert ticket', due: 4);
  await loan('Arjun', LoanKind.lent, 700, 90);
  await loan('Arjun', LoanKind.gotBack, 700, 70);
  await loan('Arjun', LoanKind.lent, 300, 40);
  await loan('Arjun', LoanKind.gotBack, 300, 28);

  for (final (title, rupees, days, cat) in [
    ('Metro card', 500, 1, 'transport'),
    ('Running shoes', 3499, 6, 'shopping'),
    ('Dentist', 1500, 14, 'health'),
    ('Coffee', 180, 0, 'food'),
    ('Books', 899, 33, 'education'),
    ('Birthday gift for Mom', 2500, 38, 'gifts'),
    ('Train to Mysuru', 640, 64, 'transport'),
    ('New headphones', 5990, 95, 'shopping'),
  ]) {
    await l.saveSpend(
      Spend(
        id: '',
        title: title,
        amount: rupees * 100,
        currency: 'INR',
        date: ago(days),
        category: cat,
        pic: _seen(title),
      ),
    );
  }
  await l.setBudget('all', 3000000);
  await l.setBudget('food', 500000);
  await l.setBudget('shopping', 300000);

  final dinner = (await store.readAll('groups/${goa.id}/entries'))
      .firstWhere((d) => d.data['title'] == 'Dinner at Thalassa');
  for (final (n, (by, text)) in [
    ('Priya', 'Best view of the whole trip'),
    ('Arjun', 'I owe everyone a dessert for that lobster'),
  ].indexed) {
    final at = timeNow().toUtc().subtract(Duration(days: 3, minutes: 40 - n * 12));
    await store.commit([
      SetDoc('groups/${goa.id}/comments/sample$n', {
        'entryId': dinner.id,
        'text': text,
        'by': by,
        'byUid': 'sample-$n',
        'at': at,
        'updatedAt': at,
      }),
    ]);
  }
}

/// The picture a title gets while somebody types it.
String? _seen(String title) => (lookAt(title)?.sure ?? false) ? billPicture(title, 'other', seed: title) : null;
