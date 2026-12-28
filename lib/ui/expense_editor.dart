import 'dart:async';

import '../app/state.dart';
import '../core/bill_reader.dart';
import '../core/categories.dart';
import '../core/dates.dart';
import '../core/ids.dart';
import '../core/interest.dart';
import '../core/money.dart';
import '../core/pictures.dart';
import '../core/quick_add.dart';
import '../core/split.dart';
import '../core/balances.dart';
import '../data/models.dart';
import '../services/pictures.dart';
import '../services/scanner.dart';
import 'bill_pictures.dart';
import 'group_bits.dart';
import 'interest_sheet.dart';
import 'groups.dart';
import 'kit.dart';
import 'people_picker.dart';
import 'photo_view.dart';
import 'prefill.dart';
import 'split_editor.dart';
import 'tell.dart';

/// Adds or edits an expense, shared or just your own.
class ExpenseEditor extends ConsumerStatefulWidget {
  const ExpenseEditor({super.key, this.prefill, this.groupId, this.entryId, this.spendId});

  final Prefill? prefill;

  /// Set together with [entryId] when editing a shared expense.
  final String? groupId;
  final String? entryId;

  /// Set when editing your own spending.
  final String? spendId;

  @override
  ConsumerState<ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends ConsumerState<ExpenseEditor> with Unsaved {
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _note = TextEditingController();

  bool _ready = false;
  bool _tried = false;
  int _tries = 0;

  String _currency = 'INR';
  double? _rate; // to the group's currency; null while unknown
  String? _rateFor;

  String _category = 'other';
  String _pic = 'other';

  /// Set once someone picks the picture themselves. The words don't change it
  /// any more after that.
  bool _pictureChosen = false;

  /// What the words say, whatever was chosen.
  BillLook? _look;

  /// Makes a set of pictures, such as any meal, come out the same while typing
  /// and different for the next bill.
  final _seed = newId();
  DateTime _date = today();
  Repeat? _repeat;
  Picture? _photo;
  bool _reading = false;
  String? _photoId;

  /// Null for your own spending.
  Group? _group;

  /// The group doesn't exist yet and is made on saving.
  bool _isDraft = false;

  /// Nobody has been chosen yet, not even "Just me".
  bool _undecided = false;

  /// A scanned bill, kept in case people are chosen after scanning.
  SplitSpec? _scanned;
  List<Picked> _people = const [];
  List<Group> _places = const [];

  String _payer = '';
  bool _manyPay = false;
  Map<String, int> _paid = {};
  SplitSpec _spec = const SplitSpec();
  List<String> _leftOut = const [];

  /// Interest after a free time. Starts with what the group usually has, until
  /// it's changed here.
  Terms? _terms;
  bool _termsChosen = false;

  Entry? _before;
  Spend? _beforeSpend;

  bool get _editing => widget.entryId != null || widget.spendId != null;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  // ---- filling the form in ----

  void _start() {
    if (_ready) return;
    final me = ref.read(meProvider);
    _currency = ref.read(currencyProvider);

    if (widget.entryId != null) {
      final group = ref.read(groupProvider(widget.groupId!));
      final e = ref.read(entriesProvider(widget.groupId!)).value?.where((e) => e.id == widget.entryId).firstOrNull;
      if (group == null || e == null) return;
      _before = e;
      _group = group;
      _currency = e.currency;
      _rate = e.rate;
      _rateFor = '${e.currency}-${dayKey(e.date)}';
      _amount.text = typedAmount(e.amount, e.currency);
      _title.text = e.title;
      _note.text = e.note ?? '';
      _category = e.category;
      _pic = isPicture(e.pic) ? e.pic! : billPicture(e.title, e.category, seed: e.id);
      _pictureChosen = true;
      _look = lookAt(e.title);
      _date = e.date;
      _photoId = e.photoId;
      _manyPay = e.paid.length > 1;
      _paid = {...e.paid};
      _payer = e.paid.keys.firstOrNull ?? '';
      _spec = e.split.people.isEmpty ? SplitSpec(mode: SplitMode.exact, values: e.owed) : e.split;
      _terms = e.terms;
      _termsChosen = true;
      _ready = true;
      return;
    }
    if (widget.spendId != null) {
      final s = ref.read(spendsProvider).where((s) => s.id == widget.spendId).firstOrNull;
      if (s == null) return;
      _beforeSpend = s;
      _currency = s.currency;
      _amount.text = typedAmount(s.amount, s.currency);
      _title.text = s.title;
      _note.text = s.note ?? '';
      _category = s.category;
      _pic = isPicture(s.pic) ? s.pic! : billPicture(s.title, s.category, seed: s.id);
      _pictureChosen = true;
      _look = lookAt(s.title);
      _date = s.date;
      _photoId = s.photoId;
      _ready = true;
      return;
    }

    if (!ref.read(allGroupsProvider).hasValue || !ref.read(allPeopleProvider).hasValue) return;
    final p = widget.prefill;
    final q = p?.quick;
    if (q != null) {
      // Typed as a sentence, but typed.
      touched = true;
      _currency = q.currency;
      if (q.amount != null) _amount.text = typedAmount(q.amount!, q.currency);
      _title.text = q.title;
      if (q.date != null) _date = q.date!;
    }

    if (p?.title case final title?) _title.text = title;

    final friend = p?.personKey == null ? null : ref.read(friendProvider(p!.personKey!));
    // Without a bill together they are only in your own list so far.
    final person = ref.read(peopleProvider).where((x) => x.id == p?.personId).firstOrNull;
    final gid = p?.groupId ?? q?.group?.id;
    if (gid != null && ref.read(groupProvider(gid)) != null) {
      _useGroup(ref.read(groupProvider(gid))!);
      if (q == null) _currency = _group!.currency;
    } else if (friend != null) {
      _usePeople([Picked(friend.name, person: friend.person, uid: friend.uid)]);
    } else if (person != null) {
      _usePeople([Picked(person.name, person: person)]);
    } else if (q != null && q.people.isNotEmpty) {
      _usePeople([for (final n in q.people) _picked(n)]);
    } else if (p == null || (!p.justMe && q == null)) {
      // Nothing to go on: start with the group used last.
      final recent = ref.read(recentGroupsProvider).where((g) => g.active.length > 1).firstOrNull;
      if (recent != null) {
        _useGroup(recent);
        _currency = recent.currency;
      } else {
        _undecided = true;
      }
    }
    if (q != null && _group != null) _applyQuick(q, me.uid);
    _guess();
    if (p?.picture case final picture? when _look?.pictures.contains(picture) ?? false) _pic = picture;
    _ready = true;
  }

  Picked _picked(QuickName n) {
    final person = ref.read(peopleProvider).where((p) => p.id == n.id).firstOrNull;
    if (person != null) return Picked(person.name, person: person);
    final friend = ref.read(friendsProvider).where((f) => f.key == n.id).firstOrNull;
    return Picked(friend?.name ?? n.name, uid: friend?.uid);
  }

  void _applyQuick(QuickAdd q, String uid) {
    final g = _group!;
    final mine = g.memberOf(uid)!.id;
    String? idOf(QuickName n) {
      final p = _picked(n);
      return g.active.where((m) => m.uid != uid && (p.isMember(m, uid) || _sameName(m, p))).firstOrNull?.id;
    }

    final named = {for (final n in q.people) n: idOf(n)};
    _leftOut = [
      for (final e in named.entries)
        if (e.value == null) e.key.name,
    ];
    final ids = [for (final id in named.values) ?id];
    if (q.payer != null) _payer = idOf(q.payer!) ?? mine;
    if (ids.isEmpty) return;

    final sharers = [if (q.includeMe) mine, ...ids];
    _spec = switch (q.mode) {
      SplitMode.percent || SplitMode.exact || SplitMode.shares => SplitSpec(
        mode: q.mode,
        values: {
          if (q.myShare != null && q.includeMe) mine: q.myShare!,
          for (final e in q.shares.entries) ?named[e.key]: e.value,
        },
      ),
      _ => SplitSpec.equally(sharers),
    };
  }

  /// Names only match on their own when neither side is linked to a contact.
  bool _sameName(Member m, Picked p) =>
      p.person == null && p.uid == null && m.name.toLowerCase() == p.name.toLowerCase();

  void _useGroup(Group g) {
    _group = g;
    _isDraft = false;
    _people = const [];
    _places = const [];
    _reset(g);
  }

  /// Picks where an expense with these people should live.
  void _usePeople(List<Picked> people) {
    final uid = ref.read(meProvider).uid;
    final all = ref.read(recentGroupsProvider);
    bool has(Group g, Picked p) => g.active.any((m) => p.isMember(m, uid));
    final shared = all.where((g) => !g.isDirect && people.every((p) => has(g, p))).toList();
    Group? home;
    if (people.length == 1) {
      home = all.where((g) => g.isDirect && has(g, people.single)).firstOrNull;
    } else {
      // An earlier get-together with exactly these people.
      home = shared.where((g) => g.kind == GroupKind.other && g.active.length == people.length + 1).firstOrNull;
    }
    _people = people;
    _isDraft = home == null;
    _group = home ?? _draft(people);
    _places = [_group!, ...shared.where((g) => g.id != home?.id).take(4)];
    _reset(_group!);
  }

  Group _draft(List<Picked> people) {
    final me = ref.read(meProvider);
    final name = ref.read(profileProvider).value?.name ?? me.name;
    final mine = newId();
    return Group(
      id: newId(),
      name: people.length == 1 ? '' : nameList(people.map((p) => p.name.split(' ').first), show: 4),
      kind: people.length == 1 ? GroupKind.direct : GroupKind.other,
      currency: ref.read(currencyProvider),
      uids: [me.uid],
      members: {
        mine: Member(id: mine, name: name, uid: me.uid),
        for (final p in people)
          if (newId() case final id)
            id: Member(
              id: id,
              name: p.name,
              uid: p.uid ?? p.person?.uid,
              contact: p.person == null ? null : '${me.uid}/${p.person!.id}',
            ),
      },
    );
  }

  void _reset(Group g) {
    final uid = ref.read(meProvider).uid;
    _payer = g.memberOf(uid)?.id ?? g.active.first.id;
    _manyPay = false;
    _paid = {};
    final ids = g.active.map((m) => m.id).toSet();
    final usual = g.defaultSplit;
    // The items on a bill stay. Who had them starts over.
    final bill = _spec.mode == SplitMode.items ? _spec : _scanned;
    _spec = bill != null
        ? SplitSpec(
            mode: SplitMode.items,
            items: [for (final i in bill.items) i.copyWith(shares: const {})],
            extras: bill.extras,
          )
        : usual != null && usual.people.isNotEmpty && ids.containsAll(usual.people)
        ? usual
        : SplitSpec.equally(ids);
    _scanned = null;
    _leftOut = const [];
    _usualTerms();
    unawaited(_loadRate());
  }

  /// The day free time is counted from. A bill that is written down late is
  /// free from today, not from a day that has gone by.
  DateTime get _freeFrom => _date.isAfter(today()) ? _date : today();

  void _usualTerms() {
    if (!_termsChosen) _terms = _group?.usualTerms?.startingOn(_freeFrom);
  }

  Future<void> _loadRate() async {
    final g = _group;
    if (g == null || g.currency == _currency) {
      _rate = 1;
      return;
    }
    final want = '$_currency-${dayKey(_date)}-${g.currency}';
    if (_rateFor == want) return;
    _rateFor = want;
    _rate = null;
    final r = await ref.read(ratesProvider).rate(_currency, g.currency, day: _date);
    if (mounted && _rateFor == want) setState(() => _rate = r);
  }

  // ---- reading it back ----

  int get _total => parseAmount(_amount.text, _currency) ?? 0;

  List<Slot> get _slots {
    final g = _group;
    if (g == null) return const [];
    final uid = ref.read(meProvider).uid;
    final used = {..._spec.people, ..._paid.keys, _payer};
    final list = [
      ...g.active,
      // Someone who has left stays on the expenses they were part of.
      ...g.members.values.where((m) => m.left && used.contains(m.id)),
    ];
    final slots = [for (final m in list) Slot(m.id, m.name, photoUrl: m.photoUrl, isMe: m.uid == uid)];
    return [...slots.where((s) => s.isMe), ...slots.where((s) => !s.isMe)];
  }

  /// As it was saved, for as long as nothing about it is changed. Worked out again, the odd
  /// paisa could go to somebody else.
  SplitResult get _result {
    final was = _before;
    if (was != null && _total == was.amount && _currency == was.currency && _spec.isSame(was.split)) {
      return SplitResult(was.owed);
    }
    return computeSplit(_total, _currency, _spec, seedKey: was?.id ?? _title.text);
  }

  String? get _problem {
    if (_total <= 0) return 'Enter an amount';
    if (_undecided) return 'Choose who this is with';
    if (_group == null) return null;
    if (_rate == null || _rate! <= 0) return 'Enter the exchange rate';
    if (_manyPay) {
      final sum = _paid.values.fold<int>(0, (a, b) => a + b);
      if (sum < _total) return '${formatMoney(_total - sum, _currency)} has no payer yet';
      if (sum > _total) return 'Payers add up to ${formatMoney(sum - _total, _currency)} too much';
    }
    return _result.problem;
  }

  Future<void> _save() async {
    if (_total > 0 && _undecided) return _pickWho();
    if (_problem != null) {
      return setState(() {
        _tried = true;
        _tries++;
      });
    }
    final ledger = ref.read(ledgerProvider);
    final photos = ref.read(photosProvider);
    final title = _title.text.trim().isEmpty ? Category.of(_category).label : _title.text.trim();
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final me = ref.read(meProvider);
    _remember();

    if (_group == null) {
      final photoId = _photo == null ? _photoId : await photos.save('users/${me.uid}', _photo!.bytes);
      await ledger.saveSpend(
        Spend(
          id: _beforeSpend?.id ?? '',
          title: title,
          amount: _total,
          currency: _currency,
          date: _date,
          category: _category,
          pic: _pic,
          note: note,
          photoId: photoId,
        ),
        isNew: _beforeSpend == null,
      );
      _finish(_beforeSpend == null ? '$title added to your spending' : 'Saved');
      return;
    }

    final g = _group!;
    if (_isDraft) {
      await keepFigures(ref, _people.map((p) => p.name));
      await ledger.createGroup(
        id: g.id,
        name: g.name,
        kind: g.kind,
        currency: g.currency,
        memberIds: g.members.keys.toList(),
        members: await membersFrom(ledger, _people),
      );
    }
    final photoId = _photo == null ? _photoId : await photos.save('groups/${g.id}', _photo!.bytes);
    final total = _total;
    await ledger.saveEntry(
      g,
      Entry(
        id: '',
        groupId: g.id,
        kind: EntryKind.expense,
        title: title,
        amount: total,
        currency: _currency,
        rate: _rate!,
        date: _date,
        paid: _manyPay
            ? {
                for (final e in _paid.entries)
                  if (e.value > 0) e.key: e.value,
              }
            : {_payer: total},
        owed: {
          for (final e in _result.owed.entries)
            if (e.value != 0) e.key: e.value,
        },
        split: _spec,
        terms: _terms,
        category: _category,
        pic: _pic,
        note: note,
        photoId: photoId,
      ),
      before: _before,
      repeat: _repeat,
    );
    final where = g.isDirect ? 'with ${_people.firstOrNull?.name ?? _slots.last.name}' : 'to ${g.name}';
    if (!mounted) return;
    final app = ProviderScope.containerOf(context), page = Navigator.of(context, rootNavigator: true).context;
    if (_before == null) {
      if (friendToTell(app, g) case final who?) {
        return _finish('$title added', action: 'Tell $who', onAction: () => attempt(() => tellOther(page, app, g.id)));
      }
    }
    _finish(_before == null ? '$title added $where' : 'Saved');
  }

  void _setTerms(Terms? t) => _change(() {
    _terms = t;
    _termsChosen = true;
  });

  /// Who won't read about the interest in the app and has to be told.
  String? get _told {
    final uid = ref.read(meProvider).uid;
    final names = [
      for (final m in _group!.active)
        if (m.uid != uid && !m.joined && (_result.owed[m.id] ?? 0) > 0) m.name.split(' ').first,
    ];
    if (names.isEmpty) return null;
    return "${nameList(names)} ${names.length == 1 ? "isn't" : "aren't"} on Splitlr yet, so tell them yourself.";
  }

  Future<void> _pickTerms() async {
    // The most anyone would owe for this one, for the example.
    final net = {..._result.owed};
    (_manyPay ? _paid : {_payer: _total}).forEach((id, v) => net[id] = (net[id] ?? 0) - v);
    final most = net.values.fold(0, (a, v) => v > a ? v : a);
    final picked = await pickTerms(
      context,
      from: _freeFrom,
      now: _terms,
      usual: _group?.usualTerms,
      amount: most > 0 ? most : 1000 * Currency.of(_currency).unit,
      currency: _currency,
      told: _told,
    );
    if (picked != null) _setTerms(picked.$1);
  }

  void _finish(String message, {String? action, VoidCallback? onAction}) {
    toast(message, action: action, onAction: onAction);
    if (mounted) close(_group == null ? '/spending' : '/groups/${_group!.id}');
  }

  void _deleteSpend() {
    final s = _beforeSpend!;
    final ledger = ref.read(ledgerProvider);
    attempt(() => ledger.setSpendDeleted(s, true));
    close('/spending');
    toast('${s.title} deleted', action: 'Undo', onAction: () => attempt(() => ledger.setSpendDeleted(s, false)));
  }

  String get _back => widget.groupId == null ? '/' : '/groups/${widget.groupId}';

  void _change(VoidCallback edit) => setState(() {
    touched = true;
    edit();
  });

  // ---- bill photo ----

  Future<void> _scan() async {
    final pic = await choosePicture(context, title: 'Scan a bill');
    if (pic == null) return;
    _change(() {
      _photo = pic;
      _reading = true;
    });
    BillGuess? bill;
    try {
      bill = readBill(await readLines(pic), _currency);
    } on Object {
      // Treated the same as a bill with nothing readable on it.
    }
    if (!mounted) return;
    setState(() => _reading = false);
    if (bill == null || (bill.items.isEmpty && bill.total == null)) {
      toast("Couldn't read that bill. The photo is attached.");
      return;
    }
    final read = bill;
    _change(() {
      _amount.text = typedAmount(read.total ?? read.sum, _currency);
      if (_title.text.isEmpty && read.shop != null) {
        _title.text = read.shop!;
        _guess();
      }
      if (read.date != null) _date = read.date!;
      if (read.items.isNotEmpty) {
        final spec = SplitSpec(mode: SplitMode.items, items: read.items, extras: read.extras);
        _group == null ? _scanned = spec : _spec = spec;
      }
    });
    final items = read.items.length == 1 ? '1 item' : '${read.items.length} items';
    toast(
      read.items.isEmpty
          ? 'Read only the total'
          : read.gap != 0
          ? "Read $items. They don't add up to the total."
          : _group == null
          ? 'Read $items'
          : 'Read $items. Who had what?',
    );
  }

  Future<void> _addPhoto() async {
    final pic = await choosePicture(context);
    if (pic != null) _change(() => _photo = pic);
  }

  /// Finds the picture and the category for what's typed.
  void _guess() {
    final look = lookAt(_title.text, taught: ref.read(profileProvider).value?.pictures ?? const {});
    _look = look != null && look.sure ? look : _lastTime() ?? look;
    if (_pictureChosen) return;
    _category = _look?.category ?? 'other';
    // Not one that the last few bills here have already.
    _pic = oneOf(_look?.pictures ?? const ['other'], _seed, avoid: _seen());
  }

  /// For words that mean nothing in general, such as the name of a milkman:
  /// what a bill with the same name got before, from anyone in your groups.
  BillLook? _lastTime() {
    final words = billKey(_title.text);
    if (words.length < 3) return null;
    for (final b in ref.read(booksProvider)) {
      for (final e in b.entries) {
        if (e.isExpense && e.category != 'other' && isPicture(e.pic) && billKey(e.title) == words) {
          return BillLook(e.pic!, e.category);
        }
      }
    }
    for (final s in ref.read(spendsProvider)) {
      if (s.category != 'other' && isPicture(s.pic) && billKey(s.title) == words) return BillLook(s.pic!, s.category);
    }
    return null;
  }

  List<String> _seen() {
    final g = _group;
    final last = g == null
        ? ref.read(spendsProvider).take(5).map((s) => s.pic)
        : _isDraft
        ? const <String?>[]
        : (ref.read(bookProvider(g.id))?.entries ?? const []).take(5).map((e) => e.pic);
    return [...last.nonNulls];
  }

  Future<void> _pickPicture() async {
    final id = await pickBillPicture(context, title: _title.text, picture: _pic, look: _look);
    if (id == null) return;
    _change(() {
      _pic = id;
      _category = categoryOfPicture(id)!;
      _pictureChosen = true;
    });
  }

  /// The next bill with the same words gets the same picture, if the words alone
  /// would have led somewhere else.
  void _remember() {
    final words = billKey(_title.text);
    if (!_pictureChosen || _editing || words.isEmpty || (_look?.pictures.contains(_pic) ?? false)) return;
    attempt(() => ref.read(ledgerProvider).rememberPicture(words, _pic));
  }

  // ---- screen ----

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(allGroupsProvider)
      ..watch(allPeopleProvider)
      ..watch(allSpendsProvider);
    if (widget.groupId != null) ref.watch(entriesProvider(widget.groupId!));
    _start();
    if (!_ready) {
      return AppPage(title: 'Bill', close: true, fallback: _back, children: const [Loading()]);
    }

    final c = context.c;
    final g = _group;
    final shared = g != null;
    final result = _result;
    final each = SplitEditor.sameForAll(_spec, result);

    return guarded(
      fallback: _back,
      NewFaces(
        child: AppPage(
          title: _editing ? 'Edit' : 'New bill',
          close: true,
          fallback: _back,
          actions: [
            if (_beforeSpend != null)
              IconButton(icon: const Icon(LucideIcons.trash2), tooltip: 'Delete', onPressed: _deleteSpend),
            if (canScan)
              largeText(context)
                  ? IconButton(
                      icon: const Icon(LucideIcons.scanLine),
                      tooltip: 'Scan bill',
                      onPressed: _reading ? null : _scan,
                    )
                  : TextButton.icon(
                      onPressed: _reading ? null : _scan,
                      icon: const Icon(LucideIcons.scanLine, size: 19),
                      label: const Text('Scan', semanticsLabel: 'Scan bill'),
                    ),
          ],
          bottom: BusyButton(label: 'Save', onPressed: _save),
          problem: _tried ? _problem : null,
          tries: _tries,
          children: [
            AmountEntry(
              controller: _amount,
              currency: _currency,
              autofocus: !_editing && _amount.text.isEmpty,
              onChanged: (_) => _change(() {}),
              onCurrency: (v) => _change(() {
                _currency = v;
                unawaited(_loadRate());
              }),
            ),
            if (shared && g.currency != _currency) _rateRow(g),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox.square(
                  dimension: 52,
                  child: IconButton(
                    tooltip: 'Picture and category: ${Category.of(_category).label}',
                    style: IconButton.styleFrom(
                      backgroundColor: c.surface,
                      overlayColor: c.ink,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(smallCorner),
                        side: BorderSide(color: c.line),
                      ),
                    ),
                    icon: Swap(icon: true, child: BillPic.of(_pic, key: ValueKey(_pic), size: 30)),
                    onPressed: _pickPicture,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'What for?'),
                    onChanged: (_) => _change(_guess),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _whoPanel(g),
            if (_leftOut.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Notice('Not in ${g == null || g.isDirect ? 'this group' : g.name}: ${_leftOut.join(', ')}'),
              ),
            if (shared) ...[
              if (_manyPay) ...[const SectionTitle('Paid by'), _manyPanel()],
              // The words at the right are as tall when they're empty, so nothing
              // moves when they come and go.
              SectionTitle(
                'Split',
                top: 18,
                trailing: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 12, 8),
                  child: Text(each == null ? '' : '${formatMoney(each, _currency)} each', style: Type.amount),
                ),
              ),
              SplitEditor(
                total: _total,
                currency: _currency,
                slots: _slots,
                spec: _spec,
                result: result,
                each: each,
                onChanged: _setSplit,
                onUseTotal: (t) => _change(() => _amount.text = typedAmount(t, _currency)),
              ),
            ],
            const SizedBox(height: 14),
            _details(shared),
          ],
        ),
      ),
    );
  }

  /// Split by item, the total follows the items until you type your own.
  void _setSplit(SplitSpec s) => _change(() {
    final follows = _total == 0 || (_spec.items.isNotEmpty && _total == _spec.itemsTotal);
    if (s.mode == SplitMode.items && follows) {
      _amount.text = s.itemsTotal > 0 ? typedAmount(s.itemsTotal, _currency) : '';
    }
    _spec = s;
  });

  Widget _rateRow(Group g) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _rate == null
                  ? '1 $_currency in ${g.currency}'
                  : '${formatMoney(convertMinor(_total, _currency, g.currency, _rate!), g.currency)} at 1 $_currency =',
              style: Type.small.copyWith(color: c.muted),
            ),
          ),
          const SizedBox(width: 8),
          NumberField(
            label: 'Exchange rate',
            value: _rate,
            width: 128,
            prefix: '${Currency.of(g.currency).symbol} ',
            hint: 'Rate',
            onChanged: (v) => _change(() => _rate = v?.toDouble()),
          ),
        ],
      ),
    );
  }

  /// Who it is with, and who paid.
  Widget _whoPanel(Group? g) {
    final friend = g != null && g.isDirect ? _slots.lastOrNull : null;
    final (icon, title) = _undecided
        ? (LucideIcons.userPlus, 'Who is this with?')
        : g == null
        ? (LucideIcons.wallet, 'Just me')
        : g.isDirect
        ? (LucideIcons.user, 'With ${friend?.name ?? ''}')
        : _isDraft
        ? (LucideIcons.usersRound, 'New group with ${g.name}')
        : (groupIcon(g.kind), g.name);
    return Panel.rows([
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RowTile(
            leading: friend == null ? IconBadge(icon) : Avatar(friend.name, photoUrl: friend.photoUrl),
            title: title,
            trailing: _editing ? null : _arrow(_undecided ? 'Choose' : 'Change'),
            onTap: _editing ? null : _pickWho,
          ),
          if (_places.length > 1)
            Padding(
              padding: const EdgeInsets.only(left: 18, bottom: 12),
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Where should it go?',
                child: OnTile(child: _placeChoices(g)),
              ),
            ),
        ],
      ),
      if (g != null && !_manyPay) _payerRow(),
    ]);
  }

  /// The small arrow of a row that opens something, with a word for it.
  Widget _arrow(String word) => Icon(LucideIcons.chevronRight, size: 18, color: context.c.faint, semanticLabel: word);

  Widget _placeChoices(Group? g) => Choices(
    options: [
      for (final p in _places)
        (
          p.id,
          p.isDirect
              ? 'Just you two'
              : p == _places.first && _placeIsNew
              ? 'A new group'
              : p.name,
        ),
    ],
    value: g?.id ?? '',
    onChanged: (id) => _change(() {
      final picked = _places.firstWhere((p) => p.id == id);
      final people = _people, places = _places, isNew = _placeIsNew;
      _group = picked;
      _isDraft = isNew && picked == places.first;
      _reset(picked);
      // Only the people you named share it, even in a bigger group.
      final uid = ref.read(meProvider).uid;
      final ids = [
        for (final m in picked.active)
          if (m.uid == uid || people.any((p) => p.isMember(m, uid)) || _isDraft) m.id,
      ];
      if (ids.length > 1 && _spec.mode != SplitMode.items) _spec = SplitSpec.equally(ids);
      _people = people;
      _places = places;
    }),
  );

  bool get _placeIsNew => _places.isNotEmpty && ref.read(groupProvider(_places.first.id)) == null;

  Widget _payerRow() {
    final slots = _slots;
    final pool = _payer == poolId;
    final payer = slots.where((s) => s.id == _payer).firstOrNull ?? slots.first;
    final first = payer.name.split(' ').first;
    // Two people called Ravi need their whole names.
    final alone = slots.where((s) => s.name.split(' ').first == first).length == 1;
    return RowTile(
      leading: pool ? const IconBadge(LucideIcons.piggyBank) : Avatar(payer.name, photoUrl: payer.photoUrl),
      title: pool
          ? 'Trip pool paid'
          : payer.isMe
          ? 'You paid'
          : '${alone ? first : payer.name} paid',
      trailing: _arrow('Change'),
      onTap: _pickPayer,
    );
  }

  Future<void> _pickPayer() async {
    final slots = _slots;
    final picked = await pickOne<String>(
      context,
      title: 'Who paid?',
      selected: _payer,
      options: [
        for (final s in slots) (s.id, s.label),
        if (_group!.poolOn) (poolId, 'Trip pool'),
        ('', 'Several people'),
      ],
      leading: (id) => id.isEmpty
          ? const IconBadge(LucideIcons.usersRound, size: 36)
          : id == poolId
          ? const IconBadge(LucideIcons.piggyBank, size: 36)
          : Avatar(slots.firstWhere((s) => s.id == id).name, size: 36),
    );
    if (picked == null) return;
    _change(() {
      if (picked.isEmpty) {
        _manyPay = true;
        _paid = {if (_payer != poolId) _payer: _total};
      } else {
        _payer = picked;
      }
    });
  }

  /// What each of several people paid.
  Widget _manyPanel() {
    final sum = _paid.values.fold<int>(0, (a, b) => a + b);
    return Panel.rows([
      for (final s in _slots)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Row(
            children: [
              Avatar(s.name, photoUrl: s.photoUrl, size: 34),
              const SizedBox(width: 10),
              Expanded(child: Text(s.label, style: Type.strong)),
              MoneyField(
                label: '${s.label} paid',
                value: _paid[s.id],
                currency: _currency,
                onChanged: (v) => _change(() => v == null ? _paid.remove(s.id) : _paid[s.id] = v),
              ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${formatMoney(sum, _currency)} of ${formatMoney(_total, _currency)}',
                style: Type.smallStrong.copyWith(color: sum == _total ? context.c.jade : context.c.orange),
              ),
            ),
            TextButton(onPressed: () => _change(() => _manyPay = false), child: const Text('One person paid')),
          ],
        ),
      ),
    ]);
  }

  Widget _details(bool shared) {
    final photo = _photo != null || _photoId != null;
    return Panel.rows([
      ChoiceField(
        icon: LucideIcons.calendar,
        label: friendlyDay(_date),
        said: 'Date',
        value: null,
        onTap: () async {
          final d = await pickDate(context, _date, last: addDays(today(), 366));
          if (d != null) {
            _change(() {
              _date = d;
              _usualTerms();
              unawaited(_loadRate());
            });
          }
        },
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: NoteField(controller: _note, onChanged: () => _change(() {})),
              ),
              if (!photo)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    icon: Icon(LucideIcons.camera, size: 20, color: context.c.muted),
                    tooltip: 'Add a photo of the bill',
                    onPressed: _addPhoto,
                  ),
                ),
            ],
          ),
          if (photo)
            PhotoStrip(
              bytes: _photo?.bytes,
              owner: _group == null ? 'users/${ref.read(meProvider).uid}' : 'groups/${_group!.id}',
              photoId: _photoId,
              reading: _reading,
              onRemove: () => _change(() {
                _photo = null;
                _photoId = null;
              }),
            ),
        ],
      ),
      if (shared)
        MoreRows(
          key: const ValueKey('more'),
          hint: _before == null ? 'Interest, repeat' : 'Interest',
          rows: [
            (
              _terms != null,
              ChoiceField(
                icon: LucideIcons.percent,
                label: 'Interest',
                long: true,
                value: _terms?.text(),
                clearLabel: 'No interest',
                onClear: _terms == null ? null : () => _setTerms(null),
                onTap: _pickTerms,
              ),
            ),
            if (_before == null)
              (
                _repeat != null,
                ChoiceField(
                  icon: LucideIcons.repeat,
                  label: 'Repeat',
                  value: _repeat?.label,
                  clearLabel: "Don't repeat",
                  onClear: _repeat == null ? null : () => _change(() => _repeat = null),
                  onTap: () async {
                    final r = await pickOne<String>(
                      context,
                      title: 'Repeat this bill',
                      selected: _repeat?.name ?? '',
                      options: [('', 'Never'), for (final r in Repeat.values) (r.name, r.label)],
                    );
                    if (r != null) _change(() => _repeat = Repeat.parse(r));
                  },
                ),
              ),
          ],
        ),
    ]);
  }

  Future<void> _pickWho() async {
    final r = await showSheet<_Who>(context, (_) => _WhoSheet(groupId: _isDraft ? null : _group?.id, people: _people));
    if (r == null) return;
    _change(() {
      _undecided = false;
      if (r.people.isNotEmpty) {
        _usePeople(r.people);
      } else if (r.groupId != null) {
        _useGroup(ref.read(groupProvider(r.groupId!))!);
        if (_total == 0) _currency = _group!.currency;
        unawaited(_loadRate());
      } else {
        _group = null;
        _isDraft = false;
        _people = const [];
        _places = const [];
        _leftOut = const [];
        _repeat = null;
      }
    });
  }
}

class _Who {
  const _Who({this.groupId, this.people = const []});
  final String? groupId;
  final List<Picked> people;
}

class _WhoSheet extends ConsumerStatefulWidget {
  const _WhoSheet({required this.groupId, required this.people});
  final String? groupId;
  final List<Picked> people;

  @override
  ConsumerState<_WhoSheet> createState() => _WhoSheetState();
}

class _WhoSheetState extends ConsumerState<_WhoSheet> {
  late List<Picked> _people = widget.people;
  final _typed = TextEditingController();

  @override
  void initState() {
    super.initState();
    _typed.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _typed.text.trim().toLowerCase();
    final groups = ref
        .watch(recentGroupsProvider)
        .where((g) => !g.isDirect && g.active.length > 1 && g.name.toLowerCase().contains(q))
        .toList();
    final uid = ref.watch(meProvider).uid;
    // A name still in the box counts too.
    final typed = PeopleField.read(ref, _typed.text);
    final everyone = [..._people, if (typed != null && !_people.any(typed.same)) typed];
    return SheetBody(
      title: 'Who is this with?',
      padded: false,
      footer: everyone.isEmpty
          ? null
          : FilledButton(
              onPressed: () => Navigator.pop(context, _Who(people: everyone)),
              child: Text(
                'Done',
                semanticsLabel: 'Done, split with ${nameList(everyone.map((p) => p.name.split(' ').first))}',
              ),
            ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: PeopleField(
            picked: _people,
            onChanged: (p) => setState(() => _people = p),
            label: 'Type a name',
            controller: _typed,
          ),
        ),
        if (_people.isEmpty) ...[
          if (groups.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text('Groups', style: Type.smallStrong.copyWith(color: context.c.muted)),
            ),
          for (final g in groups)
            RowTile(
              dense: true,
              leading: IconBadge(groupIcon(g.kind), size: 36),
              title: g.name,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _faces([
                    for (final m in g.active)
                      if (m.uid != uid) m,
                  ]),
                  const SizedBox(width: 8),
                  SizedBox(width: 20, child: g.id == widget.groupId ? const Icon(LucideIcons.check, size: 20) : null),
                ],
              ),
              onTap: () => Navigator.pop(context, _Who(groupId: g.id)),
            ),
          if (q.isEmpty) ...[
            const Divider(),
            RowTile(
              dense: true,
              leading: const IconBadge(LucideIcons.wallet, size: 36),
              title: 'Just me',
              onTap: () => Navigator.pop(context, const _Who()),
            ),
          ],
        ],
      ],
    );
  }

  /// Who is in a group, close together.
  Widget _faces(List<Member> people) {
    final shown = people.length > 4 ? people.take(3).toList() : people;
    return Semantics(
      label: nameList(people.map((m) => m.name.split(' ').first)),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CloseFaces(
            size: 30,
            step: 19,
            names: [for (final m in shown) m.name],
            faces: [
              for (final m in shown)
                DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, color: context.c.surface),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Avatar(m.name, photoUrl: m.photoUrl, size: 26),
                  ),
                ),
            ],
          ),
          if (shown.length < people.length)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text('+${people.length - shown.length}', style: Type.small.copyWith(color: context.c.muted)),
            ),
        ],
      ),
    );
  }
}
