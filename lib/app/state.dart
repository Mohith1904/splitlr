import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';
import '../core/figures.dart';
import '../core/numbers.dart';
import '../data/books.dart';
import '../data/doc_store.dart';
import '../data/ledger.dart';
import '../data/local_store.dart';
import '../data/models.dart';
import '../data/photos.dart';
import '../data/rates.dart';
import '../data/transfer.dart';
import '../services/cloud.dart';
import '../services/push.dart';
import '../services/reminders.dart';

// Filled in at start-up.
final prefsProvider = Provider<SharedPreferences>((_) => throw UnimplementedError());
final localStoreProvider = Provider<LocalStore>((_) => throw UnimplementedError());

/// Null when the app was built without a Firebase project.
final cloudProvider = Provider<Cloud?>((_) => null);

// ---- who is using the app --------------------------------------------------

/// Null until someone picks "Use without an account" or signs in.
class Session extends Notifier<Me?> {
  static const _guestKey = 'guestName';

  /// Whether to ask for the number of whoever has just signed in, before anything else.
  bool asksNumber = false;

  @override
  Me? build() {
    final signedIn = ref.watch(cloudProvider)?.current;
    if (signedIn != null) return signedIn;
    final name = ref.watch(prefsProvider).getString(_guestKey);
    return name == null ? null : Me(uid: Me.guestUid, name: name, guest: true);
  }

  Future<void> continueAsGuest(String name) async {
    final clean = name.trim().isEmpty ? 'You' : name.trim();
    await ref.read(prefsProvider).setString(_guestKey, clean);
    final me = Me(uid: Me.guestUid, name: clean, guest: true);
    await Ledger(ref.read(localStoreProvider), me).ensureProfile();
    state = me;
  }

  /// Signs in with Google and brings along anything saved on this device.
  /// Returns false if they changed their mind.
  Future<bool> signIn() async {
    final cloud = ref.read(cloudProvider);
    if (cloud == null) throw const SignInProblem('This copy of the app has no Firebase project yet.');
    final me = await cloud.signIn();
    if (me == null) return false;

    final account = cloud.storeFor(me.uid);
    final local = ref.read(localStoreProvider);
    final saved = await local.everything();
    if (saved.isNotEmpty) {
      await moveToAccount(saved, account, me.uid);
      await local.clear();
    }
    final profile = await Ledger(account, me).ensureProfile();
    await ref.read(prefsProvider).remove(_guestKey);
    asksNumber = profile.phone == null && !profile.phoneLater;
    state = me;
    if (Push.canReceive) unawaited(ref.read(settingsProvider.notifier).setPush(true).catchError((Object _) => false));
    return true;
  }

  Future<void> signOut() async {
    final me = state;
    if (Push.canReceive && me != null && !me.guest && ref.read(settingsProvider).push) {
      try {
        await Push.turnOff(ref.read(storeProvider), me.uid, ref.read(prefsProvider));
        await ref.read(cloudProvider)!.allSynced();
      } on Object {
        // Signing out matters more.
      }
    }
    await ref.read(cloudProvider)?.signOut();
    state = null;
  }
}

final sessionProvider = NotifierProvider<Session, Me?>(Session.new);

/// The signed-in or guest user. Only read below screens that need one.
final meProvider = Provider<Me>(
  (ref) => ref.watch(sessionProvider) ?? const Me(uid: Me.guestUid, name: 'You', guest: true),
);

final storeProvider = Provider<DocStore>((ref) {
  final me = ref.watch(meProvider);
  return me.guest ? ref.watch(localStoreProvider) : ref.watch(cloudProvider)!.storeFor(me.uid);
});

final photosProvider = Provider<PhotoStore>((ref) => DocPhotoStore(ref.watch(storeProvider)));

final ratesProvider = Provider<Rates>((ref) => Rates(ref.watch(prefsProvider)));

/// The account to tell friends from, or null when there's no way to.
final _announcer = Provider<Cloud?>(
  (ref) => Push.available && !ref.watch(meProvider).guest ? ref.watch(cloudProvider) : null,
);

/// Called with (group, activity) after each change, to notify friends.
final activitySinkProvider = Provider<ActivitySink?>((ref) {
  final cloud = ref.watch(_announcer);
  if (cloud == null) return null;
  return (gid, activityId) {
    final g = ref.read(groupProvider(gid));
    // Nobody to tell if you're the only one with an account.
    if (g != null && g.uids.length < 2) return;
    unawaited(Push.announce(cloud, gid, activityId: activityId));
  };
});

final ledgerProvider = Provider<Ledger>(
  (ref) => Ledger(
    ref.watch(storeProvider),
    ref.watch(meProvider),
    profile: ref.watch(profileProvider).value ?? const Profile(),
    onActivity: ref.watch(activitySinkProvider),
    onAsk: switch (ref.watch(_announcer)) {
      final cloud? => (gid) => unawaited(Push.announce(cloud, gid)),
      null => null,
    },
    onHello: switch (ref.watch(_announcer)) {
      final cloud? => (uid) => unawaited(Push.hello(cloud, uid)),
      null => null,
    },
  ),
);

/// Changes the server refused, shown as a message at the bottom.
final problemsProvider = StreamProvider<StoreProblem>((ref) => ref.watch(storeProvider).problems);

// ---- live data -------------------------------------------------------------

final profileProvider = StreamProvider<Profile>((ref) {
  final me = ref.watch(meProvider);
  return ref
      .watch(storeProvider)
      .watchDoc('users/${me.uid}')
      .map((d) => d == null ? Profile(name: me.name) : Profile.from(d.data));
});

final allGroupsProvider = StreamProvider<List<Group>>((ref) {
  final me = ref.watch(meProvider);
  return ref
      .watch(storeProvider)
      .watch('groups', whereArray: 'uids', contains: me.uid)
      .map((docs) => docs.map(Group.from).toList());
});

final entriesProvider = StreamProvider.family<List<Entry>, String>(
  (ref, gid) => ref
      .watch(storeProvider)
      .watch('groups/$gid/entries', catchUp: true)
      .map((docs) => [for (final d in docs) Entry.from(gid, d)]),
);

final activityProvider = StreamProvider.family<List<Activity>, String>(
  (ref, gid) => ref
      .watch(storeProvider)
      .watch('groups/$gid/activity', catchUp: true)
      .map((docs) => [for (final d in docs) Activity.from(gid, d)]),
);

final commentsProvider = StreamProvider.family<List<Comment>, String>(
  (ref, gid) => ref
      .watch(storeProvider)
      .watch('groups/$gid/comments', catchUp: true)
      .map((docs) => docs.map(Comment.from).toList()),
);

final recurringProvider = StreamProvider.family<List<Recurring>, String>(
  (ref, gid) => ref
      .watch(storeProvider)
      .watch('groups/$gid/recurring', catchUp: true)
      .map((docs) => [for (final d in docs) ?Recurring.from(d)]),
);

final requestsProvider = StreamProvider.family<List<JoinRequest>, String>(
  (ref, gid) =>
      ref.watch(storeProvider).watch('groups/$gid/requests').map((docs) => docs.map(JoinRequest.from).toList()),
);

StreamProvider<List<T>> _mine<T>(String collection, T Function(Doc) from) => StreamProvider<List<T>>((ref) {
  final me = ref.watch(meProvider);
  return ref
      .watch(storeProvider)
      .watch('users/${me.uid}/$collection', catchUp: true)
      .map((docs) => docs.map(from).toList());
});

/// Accounts with the number of someone in your list. Answered ones stay in it.
final hellosProvider = StreamProvider<List<Hello>>((ref) {
  final me = ref.watch(meProvider);
  return ref.watch(storeProvider).watch('users/${me.uid}/hellos').map((docs) => docs.map(Hello.from).toList());
});

/// The accounts that wait for someone with your number to join.
final _waitingProvider = StreamProvider<List<String>>((ref) {
  final me = ref.watch(meProvider);
  final key = ref.watch(profileProvider.select((p) => p.value?.phoneKey));
  if (me.guest || key == null) return Stream.value(const []);
  return ref
      .watch(storeProvider)
      .watch('numbers/$key/waiting')
      .map(
        (docs) => [
          for (final d in docs)
            if (d.id != me.uid) d.id,
        ],
      );
});

final allPeopleProvider = _mine('people', Person.from);
final allLoansProvider = _mine('loans', Loan.from);
final allSpendsProvider = _mine('spends', Spend.from);

// ---- worked out from the live data -----------------------------------------

/// Groups you're in, one-to-one spaces included. Where people see or pick a
/// group, use [recentGroupsProvider].
final groupsProvider = Provider<List<Group>>((ref) {
  final all = ref.watch(allGroupsProvider).value ?? const [];
  return all.where((g) => !g.deleted).sorted((a, b) {
    final x = b.updatedAt ?? DateTime(2100), y = a.updatedAt ?? DateTime(2100);
    return x.compareTo(y);
  });
});

/// The same groups, most recently used first.
final recentGroupsProvider = Provider<List<Group>>((ref) {
  final groups = ref.watch(groupsProvider);
  final used = {
    for (final g in groups) g.id: ref.watch(entriesProvider(g.id).select((e) => lastUse(g, e.value ?? const []))),
  };
  return groups.sorted((a, b) => used[b.id]!.compareTo(used[a.id]!));
});

final groupProvider = Provider.family<Group?, String>(
  (ref, gid) => (ref.watch(allGroupsProvider).value ?? const []).where((g) => g.id == gid).firstOrNull,
);

final peopleProvider = Provider<List<Person>>(
  (ref) =>
      (ref.watch(allPeopleProvider).value ?? const []).where((p) => !p.deleted).sortedBy((p) => p.name.toLowerCase()),
);

final personProvider = Provider.family<Person?, String>(
  (ref, id) => (ref.watch(allPeopleProvider).value ?? const []).where((p) => p.id == id).firstOrNull,
);

final loansProvider = Provider<List<Loan>>(
  (ref) => (ref.watch(allLoansProvider).value ?? const []).where((l) => !l.deleted).toList(),
);

final spendsProvider = Provider<List<Spend>>(
  (ref) => (ref.watch(allSpendsProvider).value ?? const []).where((s) => !s.deleted).toList(),
);

/// The day it is. Changes at midnight, and when the app is opened again after
/// that, so what is due and what has grown is never yesterday's.
class Day extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    _wait();
    return today();
  }

  /// A sleeping phone or tab doesn't count the time, so the app asks for this
  /// whenever it comes back.
  void look() {
    if (state != today()) state = today();
    _wait();
  }

  void _wait() {
    _timer?.cancel();
    final now = timeNow();
    _timer = Timer(addDays(dayOf(now), 1).difference(now) + const Duration(seconds: 1), look);
  }
}

final dayProvider = NotifierProvider<Day, DateTime>(Day.new);

/// Balances, suggested payments and sorted entries for one group.
final bookProvider = Provider.family<GroupBook?, String>((ref, gid) {
  ref.watch(dayProvider);
  final group = ref.watch(groupProvider(gid));
  final entries = ref.watch(entriesProvider(gid)).value;
  if (group == null || entries == null) return null;
  return GroupBook(group, entries, ref.watch(meProvider).uid);
});

final booksProvider = Provider<List<GroupBook>>(
  (ref) => [for (final g in ref.watch(groupsProvider)) ?ref.watch(bookProvider(g.id))],
);

/// Still loading something that affects totals.
final loadingProvider = Provider<bool>((ref) {
  if (!ref.watch(allGroupsProvider).hasValue) return true;
  bool waits(AsyncValue<Object?> v) => !v.hasValue && !v.hasError;
  // Who somebody is, how they look and what's personal between you count as well. Without
  // them amounts and faces would change once the page is there.
  return waits(ref.watch(profileProvider)) ||
      waits(ref.watch(allPeopleProvider)) ||
      waits(ref.watch(allLoansProvider)) ||
      ref.watch(groupsProvider).any((g) => waits(ref.watch(entriesProvider(g.id))));
});

/// Everyone you share expenses with, and where you stand with each.
final friendsProvider = Provider<List<Friend>>(
  (ref) => buildFriends(ref.watch(booksProvider), ref.watch(peopleProvider), ref.watch(meProvider).uid),
);

final friendProvider = Provider.family<Friend?, String>(
  (ref, key) => ref.watch(friendsProvider).where((f) => f.key == key).firstOrNull,
);

/// Private debts, grouped by person.
final privateBooksProvider = Provider<List<PrivateBook>>((ref) {
  ref.watch(dayProvider);
  return buildPrivateBooks(ref.watch(loansProvider), ref.watch(allPeopleProvider).value ?? const []);
});

final privateBookProvider = Provider.family<PrivateBook?, String>(
  (ref, personId) => ref.watch(privateBooksProvider).where((b) => b.person.id == personId).firstOrNull,
);

final currencyProvider = Provider<String>((ref) => ref.watch(profileProvider).value?.currency ?? 'INR');

/// Converts between currencies using rates already on the device. Null when
/// there is no rate yet; asks for it in the background so the next build has it.
class LiveRates extends Notifier<Map<(String, String), double>> {
  final _asked = <(String, String)>{};

  @override
  Map<(String, String), double> build() => const {};

  double? get(String from, String to) {
    if (from == to) return 1;
    final hit = state[(from, to)] ?? ref.read(ratesProvider).last(from, to);
    if (_asked.add((from, to))) {
      unawaited(
        ref.read(ratesProvider).rate(from, to).then((r) {
          if (r != null && ref.mounted && state[(from, to)] != r) state = {...state, (from, to): r};
        }),
      );
    }
    return hit;
  }
}

final liveRatesProvider = NotifierProvider<LiveRates, Map<(String, String), double>>(LiveRates.new);

Overview _overview(Ref ref, List<Friend> friends, List<PrivateBook> private) {
  final cur = ref.watch(currencyProvider);
  ref.watch(liveRatesProvider);
  final rates = ref.read(liveRatesProvider.notifier);
  return Overview.of(friends, private, cur, (from) => rates.get(from, cur));
}

/// Who owes what in one kind of money, in your main currency. Private debts are
/// left out while they're hidden.
final standingsProvider = Provider.family<Standings, Kind>((ref, kind) {
  final cur = ref.watch(currencyProvider);
  ref.watch(liveRatesProvider);
  final rates = ref.read(liveRatesProvider.notifier);
  return buildStandings(
    ref.watch(friendsProvider),
    ref.watch(showPrivateProvider) ? ref.watch(privateBooksProvider) : const [],
    kind,
    cur,
    (from) => rates.get(from, cur),
  );
});

/// The newest bills in one kind of money, with the group each is in.
final latestBillsProvider = Provider.family<List<(GroupBook, Entry)>, Kind>((ref, kind) {
  if (kind == Kind.personal) return const [];
  final far = DateTime(2100);
  return [
        for (final b in ref.watch(booksProvider))
          if (kind == Kind.all || b.group.isDirect == (kind == Kind.solo))
            for (final e in b.entries.where((e) => e.isExpense).take(6)) (b, e),
      ]
      .sorted((a, b) {
        final d = b.$2.date.compareTo(a.$2.date);
        return d != 0 ? d : (b.$2.createdAt ?? far).compareTo(a.$2.createdAt ?? far);
      })
      .take(6)
      .toList();
});

/// What the switch on Home is set to.
class HomeKind extends Notifier<Kind> {
  @override
  Kind build() {
    // Once nothing is open Home has no switch, so it starts over with everything.
    ref.watch(standingsProvider(Kind.all).select((now) => now.isEmpty));
    // Going back to everything beats an empty page once private debts are hidden.
    ref.listen(showPrivateProvider, (_, shown) {
      if (!shown && state == Kind.personal) state = Kind.all;
    });
    return Kind.all;
  }

  void show(Kind kind) => state = kind;
}

final homeKindProvider = NotifierProvider<HomeKind, Kind>(HomeKind.new);

/// Everyone's wooden figure, by name. Kept with your profile, so they look the
/// same on your phone and on the web.
final figuresProvider = Provider<Map<String, int>>((ref) {
  final given = ref.watch(profileProvider).value?.figures ?? const <String, int>{};
  return giveFigures(given, [
    ref.watch(profileProvider).value?.name ?? ref.watch(meProvider).name,
    for (final p in ref.watch(peopleProvider)) p.name,
    for (final f in ref.watch(friendsProvider)) f.name,
  ]);
});

/// The ones of names that were typed into a form but not saved yet.
final typedFiguresProvider = Provider<Map<String, int>>((_) => {});

/// Saves the figures these names had in the form.
Future<void> keepFigures(WidgetRef ref, Iterable<String> names) async {
  final given = ref.read(figuresProvider), typed = ref.read(typedFiguresProvider);
  final all = {...given};
  for (final name in names) {
    if (figureKey(name).isNotEmpty) all[figureKey(name)] = figureTyped(name, given, typed);
  }
  // A face is no reason not to save the rest.
  if (all.length > given.length) await ref.read(ledgerProvider).setFigures(all).catchError((Object _) {});
}

/// Saves the figures handed out to new people.
final keepFiguresProvider = Provider<void>((ref) {
  final profile = ref.watch(profileProvider).value;
  if (profile == null || ref.watch(loadingProvider) || !ref.watch(allPeopleProvider).hasValue) return;
  final all = ref.watch(figuresProvider);
  if (all.length == profile.figures.length) return;
  unawaited(ref.read(ledgerProvider).setFigures(all).catchError((Object _) {}));
});

/// Totals of private debts alone.
final privateOverviewProvider = Provider<Overview>((ref) => _overview(ref, const [], ref.watch(privateBooksProvider)));

/// Your own spending: your share of group expenses plus what you bought alone.
final spendingProvider = Provider<List<SpendLine>>((ref) {
  final cur = ref.watch(currencyProvider);
  ref.watch(liveRatesProvider);
  final rates = ref.read(liveRatesProvider.notifier);
  return buildSpending(ref.watch(booksProvider), ref.watch(spendsProvider), cur, (from) => rates.get(from, cur));
});

/// What you've spent since the first of the month.
final spentThisMonthProvider = Provider<int>((ref) {
  final now = today();
  return ref
      .watch(spendingProvider)
      .where((s) => s.date.year == now.year && s.date.month == now.month)
      .fold(0, (a, s) => a + s.amount);
});

/// Requests to join any of your groups.
final pendingRequestsProvider = Provider<List<(Group, JoinRequest)>>((ref) {
  if (ref.watch(meProvider).guest) return const [];
  return [
    for (final g in ref.watch(groupsProvider))
      if (g.code != null)
        for (final r in ref.watch(requestsProvider(g.id)).value ?? const <JoinRequest>[]) (g, r),
  ];
});

/// Accounts that may be someone in your list, for you to say. Until then they see nothing.
final knocksProvider = Provider<List<(Person, Hello)>>((ref) {
  final open = (ref.watch(hellosProvider).value ?? const []).where((h) => !h.no).toList();
  if (open.isEmpty) return const [];
  final people = ref.watch(peopleProvider);
  return [
    for (final h in open)
      if (people.where((p) => p.uid == null && p.waits == h.phoneKey).firstOrNull case final p?) (p, h),
  ];
});

/// How many have added you by your number and still have to say that it's you. After two
/// weeks they won't.
final waitedForProvider = Provider<int>((ref) {
  final since = ref.watch(profileProvider.select((p) => p.value?.greeted)) ?? const {};
  final old = addDays(ref.watch(dayProvider), -14);
  return (ref.watch(_waitingProvider).value ?? const []).where((uid) => !(since[uid]?.isBefore(old) ?? false)).length;
});

/// Whether to ask for your number. Friends can't find you without it.
final wantsNumberProvider = Provider<bool>((ref) {
  if (ref.watch(meProvider).guest) return false;
  final p = ref.watch(profileProvider).value;
  return p != null && p.phone == null && !p.phoneLater;
});

/// Everyone's activity across your groups, newest first.
final feedProvider = Provider<List<Activity>>((ref) {
  final all = [for (final g in ref.watch(groupsProvider)) ...?ref.watch(activityProvider(g.id)).value];
  return all.sorted((a, b) => b.at.compareTo(a.at));
});

final unseenProvider = Provider<int>((ref) {
  final seen = ref.watch(profileProvider).value?.seenActivity;
  final me = ref.watch(meProvider).uid;
  final fresh = ref.watch(feedProvider).where((a) => a.byUid != me && (seen == null || a.at.isAfter(seen))).length;
  return fresh + ref.watch(pendingRequestsProvider).length + ref.watch(knocksProvider).length;
});

/// Adds repeating bills that have come due since the app was last open.
final repeatingBillsProvider = Provider<void>((ref) {
  for (final g in ref.watch(groupsProvider)) {
    final bills = ref.watch(recurringProvider(g.id)).value ?? const [];
    final due = bills
        .where((b) => !b.stopped && b.repeat.due(b.start, after: b.last, until: today()).isNotEmpty)
        .toList();
    if (due.isEmpty) continue;
    unawaited(ref.read(ledgerProvider).addDueBills(g.id, due).catchError((Object _) => 0));
  }
});

/// Once a friend takes over their name in a group, remembers their account on
/// your own contact, so every group you share adds up under one person.
final linkPeopleProvider = Provider<void>((ref) {
  final me = ref.watch(meProvider).uid;
  final people = {for (final p in ref.watch(peopleProvider)) p.id: p};
  final done = <String>{};
  for (final g in ref.watch(groupsProvider)) {
    for (final m in g.members.values) {
      final p = people[m.contactFor(me)];
      if (p == null || m.uid == null || m.uid == me || p.uid == m.uid || !done.add(p.id)) continue;
      unawaited(ref.read(ledgerProvider).editPerson(p, uid: m.uid).catchError((Object _) {}));
    }
  }
  // What you share may be older than their account. Without this they'd never see it, while
  // it adds up on your side.
  final groups = ref.watch(groupsProvider), tried = ref.watch(_letInProvider);
  for (final g in groups) {
    for (final m in g.active) {
      final uid = m.uid != null ? null : people[m.contactFor(me)]?.uid;
      if (uid == null || uid == me || g.uids.contains(uid) || !tried.add('${g.id} ${m.id} $uid')) continue;
      final photo = groups.expand((g) => g.members.values).where((m) => m.uid == uid).firstOrNull?.photoUrl;
      unawaited(ref.read(ledgerProvider).letIn(g, m, uid: uid, photoUrl: photo).catchError((Object _) {}));
    }
  }
});

/// Tried once each, so a refusal can't turn into a loop.
final _letInProvider = Provider<Set<String>>((ref) => {});

/// What was last tried for each of the things below, so a refusal can't turn into a loop.
final _triedProvider = Provider<Map<String, String>>((ref) {
  ref.watch(meProvider);
  return {};
});

/// Lets friends find you by your number, and says hello to the ones who wait for you.
final myNumberProvider = Provider<void>((ref) {
  final profile = ref.watch(profileProvider).value;
  if (ref.watch(meProvider).guest || profile == null) return;
  final key = profile.phone == null ? null : numberKey(profile.phone!);
  final tried = ref.watch(_triedProvider), ledger = ref.read(ledgerProvider);
  if (key != profile.phoneKey) {
    if (tried['number'] == '$key') return;
    tried['number'] = '$key';
    // Only from then on the server says who waits.
    final app = ref.container;
    unawaited(ledger.beFoundBy(key).then((_) => app.invalidate(_waitingProvider)).catchError((Object _) {}));
    return;
  }
  for (final uid in ref.watch(_waitingProvider).value ?? const <String>[]) {
    if (profile.greeted.containsKey(uid) || tried['hello $uid'] == key) continue;
    tried['hello $uid'] = '$key';
    unawaited(ledger.greet(uid).catchError((Object _) {}));
  }
});

/// Waits at the number of everyone who has bills with you but no account yet. Not for people
/// you only noted something down about: they must never find out.
final waitForFriendsProvider = Provider<void>((ref) {
  final me = ref.watch(meProvider).uid, profile = ref.watch(profileProvider).value;
  final people = ref.watch(allPeopleProvider).value;
  if (ref.watch(meProvider).guest || profile == null || people == null) return;
  if (!ref.watch(allGroupsProvider).hasValue) return;
  final here = {
    for (final g in ref.watch(groupsProvider))
      for (final m in g.active)
        if (m.uid == null) ?m.contactFor(me),
  };
  final tried = ref.watch(_triedProvider), ledger = ref.read(ledgerProvider);
  // Records come in bit by bit at the start, so this waits until they've settled.
  final soon = Timer(const Duration(seconds: 2), () {
    for (final p in people) {
      final waits = !p.deleted && p.uid == null && here.contains(p.id);
      final number = waits ? fullNumber(p.phone, mine: profile.phone) : null;
      final key = number == null || number == profile.phone ? null : numberKey(number);
      if (key == p.waits || tried['wait ${p.id}'] == '$key') continue;
      tried['wait ${p.id}'] = '$key';
      unawaited(ledger.waitFor(p, key, people: people).catchError((Object _) {}));
    }
  });
  ref.onDispose(soon.cancel);
});

/// Puts your UPI ID in groups that don't have it yet, such as ones you've just
/// joined, so friends can see where to pay you.
final shareUpiProvider = Provider<void>((ref) {
  final me = ref.watch(meProvider).uid;
  final upi = ref.watch(profileProvider).value?.upiId;
  if (upi == null) return;
  final done = ref.watch(_sharedUpiProvider);
  for (final g in ref.watch(groupsProvider)) {
    final m = g.memberOf(me);
    if (m == null || m.upiId == upi || !done.add('${g.id} $upi')) continue;
    unawaited(ref.read(ledgerProvider).shareUpi(g).catchError((Object _) {}));
  }
});

/// Tried once each, so a refusal can't turn into a loop.
final _sharedUpiProvider = Provider<Set<String>>((ref) => {});

/// When the server stops sharing a group with you, for instance because someone
/// removed you, reads your list of groups again so it goes away at once.
final accessProvider = Provider<void>((ref) {
  void check(AsyncValue<Object?>? _, AsyncValue<Object?> next) {
    if (next.error case StoreProblem(denied: true)) ref.invalidate(allGroupsProvider);
  }

  for (final g in ref.watch(groupsProvider)) {
    ref
      ..listen(entriesProvider(g.id), check)
      ..listen(activityProvider(g.id), check);
  }
});

/// Keeps this phone's reminders in step with your private debts.
final remindersProvider = Provider<void>((ref) {
  if (kIsWeb || !ref.watch(allLoansProvider).hasValue || !ref.watch(allPeopleProvider).hasValue) return;
  final s = ref.watch(settingsProvider);
  final plan = s.reminders
      ? planReminders(
          ref.watch(privateBooksProvider),
          shared: ref.watch(booksProvider),
          now: timeNow(),
          hideDetails: s.lock != LockScope.off,
        )
      : const <Reminder>[];
  unawaited(Reminders.replaceAll(plan).catchError((Object _) {}));
});

/// Groups you asked to join and haven't been let into yet, kept on this device.
class Asks extends Notifier<Map<String, String>> {
  static const _key = 'asks';

  @override
  Map<String, String> build() {
    final saved = ref.watch(prefsProvider).getStringList(_key) ?? const [];
    final inside = {for (final g in ref.watch(groupsProvider)) g.id};
    return {
      for (final s in saved)
        if (s.split('|') case [final gid, ...final name] when !inside.contains(gid)) gid: name.join('|'),
    };
  }

  Future<void> add(String gid, String name) => _save({...state, gid: name});

  Future<void> remove(String gid) => _save({...state}..remove(gid));

  Future<void> _save(Map<String, String> next) async {
    state = next;
    await ref.read(prefsProvider).setStringList(_key, [for (final e in next.entries) '${e.key}|${e.value}']);
  }
}

final asksProvider = NotifierProvider<Asks, Map<String, String>>(Asks.new);

// ---- settings kept on this device ------------------------------------------

enum LockScope { off, privateOnly, wholeApp }

enum Look { system, light, dark }

@immutable
class Settings {
  const Settings({
    this.look = Look.system,
    this.hidePrivate = false,
    this.lock = LockScope.off,
    this.biometrics = false,
    this.reminders = true,
    this.push = false,
    this.opening = true,
  });

  final Look look;
  final bool hidePrivate;
  final LockScope lock;
  final bool biometrics;
  final bool reminders;
  final bool push;

  /// Whether the website's Home comes to life when it opens.
  final bool opening;

  Settings copyWith({
    Look? look,
    bool? hidePrivate,
    LockScope? lock,
    bool? biometrics,
    bool? reminders,
    bool? push,
    bool? opening,
  }) => Settings(
    opening: opening ?? this.opening,
    look: look ?? this.look,
    hidePrivate: hidePrivate ?? this.hidePrivate,
    lock: lock ?? this.lock,
    biometrics: biometrics ?? this.biometrics,
    reminders: reminders ?? this.reminders,
    push: push ?? this.push,
  );
}

class SettingsStore extends Notifier<Settings> {
  SharedPreferences get _prefs => ref.read(prefsProvider);

  @override
  Settings build() {
    final p = ref.watch(prefsProvider);
    return Settings(
      look: Look.values.asNameMap()[p.getString('look')] ?? Look.system,
      hidePrivate: p.getBool('hidePrivate') ?? false,
      lock: LockScope.values.asNameMap()[p.getString('lock')] ?? LockScope.off,
      biometrics: p.getBool('biometrics') ?? false,
      reminders: p.getBool('reminders') ?? true,
      push: p.getBool('push') ?? false,
      opening: p.getBool('opening') ?? true,
    );
  }

  Future<void> change(Settings Function(Settings) edit) async {
    final s = state = edit(state);
    await Future.wait([
      _prefs.setString('look', s.look.name),
      _prefs.setBool('hidePrivate', s.hidePrivate),
      _prefs.setString('lock', s.lock.name),
      _prefs.setBool('biometrics', s.biometrics),
      _prefs.setBool('reminders', s.reminders),
      _prefs.setBool('push', s.push),
      _prefs.setBool('opening', s.opening),
    ]);
  }

  /// Turns friends' notifications on or off for this phone. Returns false if
  /// Android wouldn't allow them.
  Future<bool> setPush(bool on) async {
    final uid = ref.read(meProvider).uid;
    final store = ref.read(storeProvider);
    if (on && !await Push.turnOn(store, uid, _prefs)) return false;
    if (!on) await Push.turnOff(store, uid, _prefs);
    await change((s) => s.copyWith(push: on));
    return true;
  }
}

final settingsProvider = NotifierProvider<SettingsStore, Settings>(SettingsStore.new);

/// True once the PIN or fingerprint has been given. Goes back to false after a
/// while in the background.
class Unlocked extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool open) => state = open;
}

final unlockedProvider = NotifierProvider<Unlocked, bool>(Unlocked.new);

/// Whether private debts are behind the lock right now.
final privateLockedProvider = Provider<bool>(
  (ref) => ref.watch(settingsProvider.select((s) => s.lock)) == LockScope.privateOnly && !ref.watch(unlockedProvider),
);

/// Whether private amounts may appear outside the personal pages.
final showPrivateProvider = Provider<bool>(
  (ref) => !ref.watch(settingsProvider.select((s) => s.hidePrivate)) && !ref.watch(privateLockedProvider),
);
