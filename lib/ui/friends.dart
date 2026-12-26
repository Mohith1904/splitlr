import 'dart:async';
import 'dart:math' as math;

import 'package:collection/collection.dart';

import '../app/state.dart';
import '../core/loans.dart';
import '../core/numbers.dart';
import '../data/books.dart';
import '../data/models.dart';
import '../services/pay.dart';
import 'balances_tile.dart';
import 'covers.dart';
import 'entry_row.dart';
import 'figures.dart';
import 'first_look.dart';
import 'kit.dart';
import 'mark_paid.dart';
import 'number_page.dart';
import 'parts.dart';
import 'people_picker.dart';
import 'prefill.dart';
import 'private_actions.dart';
import 'shell.dart';
import 'tell.dart';
import 'wall_hero.dart';

/// The only heading in a list. On its own, or a screen reader finds it at the top.
Widget _title(String text) => Semantics(container: true, child: SectionTitle(text));

/// Someone in your list, whether or not anything is owed.
class FriendLine {
  const FriendLine(this.key, this.name, {this.photoUrl, this.standing, this.friend, this.person});
  final String key, name;
  final String? photoUrl;

  /// Null when you're even.
  final Standing? standing;
  final Friend? friend;
  final Person? person;

  /// What a form starts with for them.
  Prefill get start => Prefill(personKey: friend == null ? null : key, personId: person?.id);
}

/// Everyone you split with or have noted down: open balances first, the biggest
/// at the top, then everyone you're even with by name.
final friendLinesProvider = Provider<List<FriendLine>>((ref) {
  final all = ref.watch(standingsProvider(Kind.all));
  final open = [...all.owe, ...all.owed].sorted((a, b) => b.total.abs().compareTo(a.total.abs()));
  final seen = {for (final s in open) s.key};
  // While private debts are hidden, so are the people you only have those with.
  final secret = ref.watch(showPrivateProvider)
      ? const <String>{}
      : {for (final b in ref.watch(privateBooksProvider)) 'p-${b.person.id}'};
  final friends = {for (final f in ref.watch(friendsProvider)) f.key: f};
  return [
    for (final s in open)
      FriendLine(s.key, s.name, photoUrl: s.photoUrl, standing: s, friend: s.friend, person: s.person),
    ...[
      for (final f in friends.values)
        if (!seen.contains(f.key)) FriendLine(f.key, f.name, photoUrl: f.photoUrl, friend: f, person: f.person),
      for (final p in ref.watch(peopleProvider))
        if (!seen.contains('p-${p.id}') && !friends.containsKey('p-${p.id}') && !secret.contains('p-${p.id}'))
          FriendLine('p-${p.id}', p.name, person: p),
    ].sortedBy((l) => l.name.toLowerCase()),
  ];
});

final friendLineProvider = Provider.family<FriendLine?, String>(
  (ref, key) => ref.watch(friendLinesProvider).firstWhereOrNull((l) => l.key == key),
);

/// Whose page is open on the website. The list shows the first one until somebody is picked.
final friendAtProvider = Provider.family<FriendLine?, String>((ref, path) {
  if (path == '/friends') return ref.watch(friendLinesProvider).firstOrNull;
  const people = '/people/';
  return path.startsWith(people)
      ? ref.watch(friendLineProvider(Uri.decodeComponent(path.substring(people.length))))
      : null;
});

enum _Show { all, owe, owed }

/// Everyone, biggest balance first.
class FriendsPage extends ConsumerWidget {
  const FriendsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => context.wide
      ? const _TwoSides(null)
      : Scaffold(
          appBar: const TabHeader(title: 'Friends', actions: [_AddFriend()]),
          body: PageList(children: [_FriendList(onOpen: (key) => context.push('/people/$key'))]),
        );
}

/// Where you stand with one friend, across everything you share.
class PersonPage extends ConsumerWidget {
  const PersonPage(this.fkey, {super.key});
  final String fkey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (context.wide) return _TwoSides(fkey);
    final line = ref.watch(friendLineProvider(fkey));
    return AppPage(
      title: line?.name ?? 'Friend',
      fallback: '/friends',
      actions: [if (line != null) _ContactButton(line)],
      bottom: line?.standing == null ? null : _PaidButton(line!.standing!),
      children: [PersonView(fkey)],
    );
  }
}

/// The website: the list on the left, one friend on the right.
class _TwoSides extends ConsumerWidget {
  const _TwoSides(this.chosen);
  final String? chosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(friendLinesProvider);
    final at = chosen ?? lines.firstOrNull?.key;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, box) {
          final side = math.max(20.0, (box.maxWidth - siteWidth) / 2 + 20);
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 430,
                  child: Section(
                    child: ListView(
                      padding: EdgeInsets.only(top: top + 8, bottom: 24),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 4, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Semantics(header: true, child: Text('Friends', style: Type.title)),
                              ),
                              const _AddFriend(),
                              IconButton(
                                icon: const Icon(LucideIcons.search),
                                tooltip: 'Search',
                                onPressed: () => context.push('/search'),
                              ),
                            ],
                          ),
                        ),
                        _FriendList(chosen: at, onOpen: (key) => context.go('/people/$key')),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 28),
                Expanded(
                  child: at == null
                      ? ref.watch(loadingProvider)
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: EdgeInsets.only(top: top + 8),
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: SizedBox(
                                    width: 560,
                                    child: FriendsWelcome(onAdd: () => addFriend(context, ref)),
                                  ),
                                ),
                              )
                      : Section(
                          key: ValueKey(at),
                          child: ListView(
                            padding: EdgeInsets.only(top: top + 4, bottom: 24),
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 940),
                                child: PersonView(at, big: true),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AddFriend extends ConsumerWidget {
  const _AddFriend();

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    icon: const Icon(LucideIcons.userPlus),
    tooltip: 'Add a friend',
    onPressed: () => addFriend(context, ref),
  );
}

/// Asks who, and opens their page.
Future<void> addFriend(BuildContext context, WidgetRef ref) async {
  final who = await askPerson(context, title: 'Add a friend', action: 'Add', number: true);
  if (who == null || !context.mounted) return;
  attempt(() async {
    final p = await who.save(ref.read(ledgerProvider));
    if (context.mounted) unawaited(context.push('/people/p-${p.id}'));
  });
}

class _FriendList extends ConsumerStatefulWidget {
  const _FriendList({required this.onOpen, this.chosen});
  final ValueChanged<String> onOpen;
  final String? chosen;

  @override
  ConsumerState<_FriendList> createState() => _FriendListState();
}

class _FriendListState extends ConsumerState<_FriendList> {
  _Show _show = _Show.all;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cur = ref.watch(currencyProvider);
    final lines = ref.watch(friendLinesProvider);
    final open = [
      for (final l in lines)
        if (l.standing case final s?)
          if (_show == _Show.all || (_show == _Show.owe) == (s.side < 0)) (l, s),
    ];
    final even = _show == _Show.all ? lines.where((l) => l.standing == null).toList() : const <FriendLine>[];
    final hidden = !ref.watch(showPrivateProvider);
    final personal = hidden ? 0 : ref.watch(privateOverviewProvider).net;
    final large = largeText(context);

    Widget row(
      Widget face,
      String name, {
      required VoidCallback onTap,
      String? note,
      String? said,
      bool on = false,
      bool late = false,
      bool lock = false,
      Widget? trailing,
    }) {
      final tone = late ? c.orange : c.muted;
      final inside = Semantics(
        selected: on,
        child: RowInk(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  face,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: Type.strong.copyWith(height: 1.2),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (note != null)
                          Row(
                            children: [
                              if (lock) ...[Icon(LucideIcons.lock, size: 13, color: tone), const SizedBox(width: 4)],
                              Flexible(
                                child: Text(
                                  note,
                                  semanticsLabel: said,
                                  style: Type.small.copyWith(color: tone, fontWeight: late ? FontWeight.w500 : null),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        // With large text the amount goes under the name.
                        if (trailing != null && large) trailing,
                      ],
                    ),
                  ),
                  if (trailing != null && !large) ...[const SizedBox(width: 10), trailing],
                ],
              ),
            ),
          ),
        ),
      );
      if (widget.chosen == null) return inside;
      // On the website the open one is a pill, so that's what the others light up as.
      return Material(
        color: on ? c.pick : Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: RowReach(EdgeInsets.zero, child: inside),
      );
    }

    Widget friend(FriendLine l, [Standing? s]) {
      final face = Avatar(l.name, photoUrl: l.photoUrl, size: 46);
      final on = l.key == widget.chosen;
      void open() => widget.onOpen(l.key);
      if (s == null) return row(face, l.name, onTap: open, on: on);
      final about = standingNote(s);
      return row(
        face,
        l.name,
        onTap: open,
        on: on,
        note: about?.$1 ?? standingPlaces(s),
        said: standingSaid(s),
        late: about?.$2 ?? false,
        lock: standingIsSecret(s),
        trailing: ToldAmount(
          s.side < 0 ? 'you owe' : 'owes you',
          standingMoney(s, cur),
          color: s.side < 0 ? c.orange : c.jade,
        ),
      );
    }

    Widget panel(List<Widget> rows) => Panel(
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, r) in rows.indexed)
            RowReach(EdgeInsets.fromLTRB(6, i == 0 ? 6 : 0, 6, i == rows.length - 1 ? 6 : 0), child: r),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lines.isNotEmpty) ...[
          Segments<_Show>(
            options: const [(_Show.all, 'All'), (_Show.owe, 'You owe'), (_Show.owed, 'You get')],
            value: _show,
            onChanged: (v) => setState(() => _show = v),
          ),
          const SizedBox(height: 12),
        ],
        if (ref.watch(loadingProvider))
          const Loading()
        else if (lines.isEmpty)
          // The website has it on the right, where a friend's page would be.
          context.wide ? const SizedBox.shrink() : FriendsWelcome(onAdd: () => addFriend(context, ref))
        else if (open.isEmpty && even.isEmpty)
          _show == _Show.owe
              ? const EmptyNote(pictures: ['beach', 'coconut', 'sunglasses'], title: "You don't owe anyone")
              : const EmptyNote(pictures: ['purse'], title: 'Nobody owes you'),
        if (open.isNotEmpty) panel([for (final (l, s) in open) friend(l, s)]),
        if (even.isNotEmpty) ...[
          _title('All settled'),
          panel([for (final l in even) friend(l)]),
        ],
        if (lines.isNotEmpty || !context.wide) const SizedBox(height: 14),
        panel([
          row(
            IconBadge(LucideIcons.lock, color: c.own, background: c.ownSoft, size: 46),
            'Personal',
            onTap: () => context.push('/private'),
            note: 'Only you',
            said: 'Only you see these',
            lock: true,
            trailing: personal != 0
                ? Owed(personal, cur, positive: 'you get', negative: 'you owe')
                : hidden || ref.watch(privateBooksProvider).isNotEmpty
                ? Text(
                    hidden
                        ? 'Hidden'
                        : ref.watch(privateBooksProvider).every((b) => b.settled)
                        ? 'All settled'
                        : 'Even overall',
                    style: Type.small.copyWith(color: c.muted),
                  )
                : null,
          ),
        ]),
      ],
    );
  }
}

class _ContactButton extends ConsumerWidget {
  const _ContactButton(this.line, {this.color});
  final FriendLine line;
  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    icon: Icon(LucideIcons.pencil, size: 20, color: color),
    tooltip: line.person == null ? 'Change picture' : 'Contact details',
    onPressed: () =>
        line.person == null ? chooseFigure(context, ref, line.name) : editPersonSheet(context, line.person!),
  );
}

/// One friend: the amount beside their figure, what to do about it, how it adds
/// up, and your latest bills together.
class PersonView extends ConsumerWidget {
  const PersonView(this.fkey, {super.key, this.big = false});
  final String fkey;
  final bool big;

  static final _copy = TextButton.styleFrom(
    minimumSize: const Size(44, 40),
    padding: EdgeInsets.zero,
    alignment: AlignmentDirectional.centerEnd,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final line = ref.watch(friendLineProvider(fkey));
    if (line == null) {
      return ref.watch(loadingProvider) ? const Loading() : const EmptyNote(title: 'Not in your list');
    }
    final first = line.name.split(' ').first;
    final s = line.standing;
    final f = line.friend;
    final person = line.person;
    final personal = person == null || !ref.watch(showPrivateProvider)
        ? null
        : ref.watch(privateBookProvider(person.id));
    final recent = [
      if (f != null)
        for (final (book, mid) in f.books)
          for (final e in book.entries)
            if ((e.paid.containsKey(mid) || e.owed.containsKey(mid)) &&
                (e.paid.containsKey(book.meId) || e.owed.containsKey(book.meId)))
              (book, e),
    ].sorted((a, b) => b.$2.date.compareTo(a.$2.date)).take(20).toList();
    final waiting = f == null || f.uid != null
        ? const <(GroupBook, String)>[]
        : f.books.where((b) => !b.$1.group.members[b.$2]!.joined).toList();
    void invite() {
      final group = waiting.first.$1.group;
      // Without an account that page says what's missing.
      if (ref.read(meProvider).guest) return unawaited(context.push('/groups/${group.id}/invite'));
      attempt(
        () => tellFriend(context, ProviderScope.containerOf(context), group, name: line.name, phone: person?.phone),
      );
    }

    final upi = s?.upiId ?? f?.upiId ?? person?.upiId;
    final books = f?.books ?? const <(GroupBook, String)>[];
    final fresh = books.isEmpty && personal == null;
    // With a single row the amount on the wall says it already.
    final told = books.length + (personal == null ? 0 : 1) == 1 && (s == null || s.currency != null);
    final more = [
      if (upi != null)
        RowTile(
          leading: Icon(LucideIcons.landmark, size: 20, color: c.muted, semanticLabel: "$first's UPI ID"),
          title: upi,
          titleStyle: Type.body,
          dense: true,
          trailing: CopyWord(upi, style: _copy),
        )
      else if (person != null && s != null && s.side < 0)
        ChoiceField(
          icon: LucideIcons.qrCode,
          label: 'Add UPI ID',
          said: first,
          value: null,
          onTap: () => editPersonSheet(context, person),
        ),
      if (person != null && waiting.isNotEmpty && fullNumber(person.phone) == null)
        ChoiceField(
          icon: LucideIcons.smartphone,
          label: 'Add mobile number',
          said: first,
          value: null,
          onTap: () => editPersonSheet(context, person),
        ),
      if (big && s != null && s.side > 0)
        ChoiceField(
          icon: LucideIcons.qrCode,
          label: 'My QR code',
          said: 'UPI',
          value: null,
          onTap: () => myUpiSheet(context, ref, amount: s.currency == 'INR' ? math.max(0, s.whole) : 0),
        ),
      if (big && waiting.isNotEmpty)
        RowTile(
          leading: Icon(LucideIcons.userPlus, size: 20, color: c.muted),
          title: 'Not on Splitlr yet',
          titleStyle: Type.body,
          dense: true,
          trailing: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(64, 42)),
            onPressed: invite,
            child: Text('Invite', semanticsLabel: 'Invite $first'),
          ),
        ),
    ];

    final owing = s != null && (f?.byGroup.isNotEmpty ?? false) || (personal?.balances.isNotEmpty ?? false);
    final part = owing ? () => _recordPart(context, f, personal) : null;

    final wall = PassWall.of(s?.sums ?? const {});

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (who, hello) in ref.watch(knocksProvider))
          if (who.id == person?.id)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: KnockCard(who, hello, key: ValueKey(hello.uid)),
            ),
        if (big && s == null)
          QuietHero(
            name: line.name,
            photoUrl: line.photoUrl,
            words: fresh ? 'No bills yet' : 'All settled',
            named: true,
            actions: [_ContactButton(line)],
          )
        else if (big)
          // A bill with them is added with the button above.
          _Hero(line, s!, part: part)
        else ...[
          if (wall.isEmpty)
            QuietHero(name: line.name, photoUrl: line.photoUrl, words: fresh ? 'No bills yet' : 'All settled')
          else
            PassWall(
              name: line.name,
              photoUrl: line.photoUrl,
              tone: wall.length == 1 ? wall.single.$2 : 0,
              amounts: wall,
              said: [for (final (sum, side) in wall) side < 0 ? 'You owe $first $sum' : '$first owes you $sum']
                  .join('. '),
              notes: [if (s != null) ?standingNote(s)?.$1],
            ),
          const SizedBox(height: 18),
          RoundTools([
            RoundTool(LucideIcons.plus, 'Add a bill', () => context.push('/add', extra: line.start)),
            if (personal == null && person != null && ref.watch(showPrivateProvider))
              RoundTool(
                LucideIcons.banknote,
                'Personal',
                () => context.push('/private/add', extra: Prefill(personId: person.id)),
                said: 'Add a personal debt',
              ),
            if (s != null && s.side > 0)
              RoundTool(
                LucideIcons.messageCircle,
                'Remind',
                () => remindStanding(context, ref, s),
                said: 'Send a reminder',
              ),
            if (s != null && s.side < 0 && canPayStanding(s))
              RoundTool(
                hasPayApps ? LucideIcons.wallet : LucideIcons.qrCode,
                'Pay',
                () => payStanding(context, s),
                said: 'Pay by UPI',
              ),
            // Before what can wait, so that it's in sight.
            if (waiting.isNotEmpty)
              RoundTool(LucideIcons.userPlus, 'Invite', invite, said: "$first isn't on Splitlr yet. Invite them"),
            if (s != null && s.side > 0)
              RoundTool(
                LucideIcons.qrCode,
                'My QR',
                () => myUpiSheet(context, ref, amount: s.currency == 'INR' ? math.max(0, s.whole) : 0),
                said: 'My QR code',
              ),
            if (part != null) RoundTool(LucideIcons.chartPie, 'Part paid', part, said: 'Part payment'),
          ]),
          const SizedBox(height: 4),
        ],
        if (!fresh) ...[
          // Right under the sum they make up.
          const SpokenTitle('How it adds up', room: 12),
          Panel.rows([
            for (final (book, _) in books)
              RowTile(
                leading: _GroupThumb(book),
                title: book.group.isDirect ? 'No group' : book.group.name,
                subtitle: book.entries.isEmpty ? 'No bills yet' : null,
                trailing: told || book.entries.isEmpty
                    ? null
                    : Owed(f!.byGroup.where((b) => b.$1 == book).firstOrNull?.$3 ?? 0, book.group.currency),
                // Without an amount it needs a sign that there is more behind it.
                chevron: told,
                onTap: () => context.push('/groups/${book.group.id}'),
              ),
            if (personal != null)
              RowTile(
                leading: IconBadge(LucideIcons.lock, color: c.own, background: c.ownSoft, size: 50),
                title: 'Personal',
                subtitle: 'Only you',
                trailing: told ? null : OwedAll(personal.balances),
                chevron: told,
                onTap: () => context.push('/private/${person!.id}'),
              ),
          ]),
        ],
        if (more.isNotEmpty) ...[const SizedBox(height: 12), Panel.rows(more)],
        if (recent.isNotEmpty) ...[
          _title('Latest bills'),
          Panel.rows([
            for (final (book, e) in recent)
              EntryRow(book.group, e, meId: book.meId, showGroup: !book.group.isDirect, book: book),
          ]),
        ],
      ],
    );
  }

  /// Someone paid back only some of it: pick what it was for, then how much.
  Future<void> _recordPart(BuildContext context, Friend? f, PrivateBook? personal) async {
    void shared(GroupBook book, String mid, int amount) {
      final (from, to) = amount > 0 ? (mid, book.meId) : (book.meId, mid);
      context.push('/groups/${book.group.id}/settle?from=$from&to=$to');
    }

    void own(int amount) => context.push(
      '/private/add',
      extra: Prefill(personId: personal!.person.id, kindName: (amount > 0 ? LoanKind.gotBack : LoanKind.paidBack).name),
    );

    // What it may have been for, and the page for each.
    final all = [
      for (final (book, mid, amount) in f?.byGroup ?? const <(GroupBook, String, int)>[])
        (
          sign: _GroupThumb(book, size: 40) as Widget,
          name: book.group.isDirect ? 'No group' : book.group.name,
          sum: Owed(amount, book.group.currency) as Widget,
          open: () => shared(book, mid, amount),
        ),
      if (personal != null && personal.balances.isNotEmpty)
        (
          sign: IconBadge(LucideIcons.lock, color: context.c.own, background: context.c.ownSoft, size: 40) as Widget,
          name: 'Personal',
          sum: OwedAll(personal.balances) as Widget,
          open: () => own(personal.balances.values.first),
        ),
    ];
    if (all.length == 1) return all.single.open();
    final picked = await showSheet<VoidCallback>(
      context,
      (ctx) => SheetBody(
        title: 'What was it for?',
        padded: false,
        children: [
          for (final x in all)
            RowTile(
              leading: x.sign,
              title: x.name,
              trailing: x.sum,
              dense: true,
              onTap: () => Navigator.pop(ctx, x.open),
            ),
        ],
      ),
    );
    if (context.mounted) picked?.call();
  }
}

class _GroupThumb extends StatelessWidget {
  const _GroupThumb(this.book, {this.size = 50});
  final GroupBook book;
  final double size;

  @override
  Widget build(BuildContext context) => book.group.isDirect
      ? IconBadge(LucideIcons.usersRound, size: size)
      : ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.32),
          child: SizedBox.square(dimension: size, child: CoverPic(book.group)),
        );
}

/// Records that everything between you two has been paid.
class _PaidButton extends ConsumerStatefulWidget {
  const _PaidButton(this.s, {this.style});
  final Standing s;

  /// For the one on the wall. The other is the page's main button.
  final ButtonStyle? style;

  @override
  ConsumerState<_PaidButton> createState() => _PaidButtonState();
}

class _PaidButtonState extends ConsumerState<_PaidButton> {
  bool _busy = false;

  void _mark() {
    if (_busy) return;
    setState(() => _busy = true);
    final wall = PassWall.of(widget.s.sums);
    final money = wall.length == 1 ? wall.single.$1 : standingMoney(widget.s, ref.read(currencyProvider));
    attempt(() async {
      try {
        await markPaid(context, widget.s, money);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final owe = widget.s.side < 0;
    final word = owe ? "I've paid" : 'They paid';
    if (widget.style != null) {
      return OutlinedButton(style: widget.style, onPressed: _busy ? null : _mark, child: OneLine(word));
    }
    return FilledButton.icon(
      onPressed: _busy ? null : _mark,
      icon: Icon(owe ? LucideIcons.arrowUpRight : LucideIcons.arrowDownLeft, size: 19),
      label: Text(word),
    );
  }
}

/// The amount beside their figure, and what to do about it, on the website.
class _Hero extends ConsumerWidget {
  const _Hero(this.line, this.s, {this.part});
  final FriendLine line;
  final Standing s;

  /// Records that only some of it was paid.
  final VoidCallback? part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = line.name.split(' ').first;
    return WallHero(
      name: line.name,
      photoUrl: line.photoUrl,
      tone: s.side,
      line: s.side < 0 ? 'You owe $first' : '$first owes you',
      amount: standingMoney(s, ref.watch(currencyProvider)),
      notes: [?standingNote(s)?.$1],
      lock: standingIsSecret(s),
      big: true,
      corner: _ContactButton(line, color: Colors.white),
      buttons: [
        if (s.side > 0)
          RemindButton(s, style: WallHero.solid)
        else if (canPayStanding(s))
          PayButton(s, style: WallHero.solid),
        _PaidButton(s, style: WallHero.clear),
        if (part != null) OutlinedButton(style: WallHero.clear, onPressed: part, child: const OneLine('Part payment')),
      ],
    );
  }
}
