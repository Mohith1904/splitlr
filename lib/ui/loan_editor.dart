import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../app/state.dart';
import '../core/dates.dart';
import '../core/interest.dart';
import '../core/loans.dart';
import '../core/money.dart';
import '../core/pictures.dart';
import '../core/quick_add.dart';
import '../data/books.dart' show GroupBook, PrivateBook;
import '../data/ledger.dart' show publicTerms;
import '../data/models.dart';
import '../services/pictures.dart';
import '../services/reminders.dart';
import 'face_row.dart';
import 'group_settings.dart' show SwitchRow;
import 'interest_sheet.dart';
import 'kit.dart';
import 'make_public.dart';
import 'mark_paid.dart';
import 'parts.dart';
import 'people_picker.dart';
import 'photo_view.dart';
import 'prefill.dart';
import 'private_actions.dart' show OnlyYou;

/// Adds or edits something in the private record.
class LoanEditor extends ConsumerStatefulWidget {
  const LoanEditor({super.key, this.prefill, this.loanId});
  final Prefill? prefill;
  final String? loanId;

  @override
  ConsumerState<LoanEditor> createState() => _LoanEditorState();
}

class _LoanEditorState extends ConsumerState<LoanEditor> with Unsaved {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _amountBox = FocusNode();

  bool _ready = false, _tried = false;
  LoanKind _kind = LoanKind.lent;
  String _currency = 'INR';

  /// The one you chose, or your own. A debt in another currency only takes its place.
  String _chosen = 'INR';
  List<Picked> _who = const [];
  DateTime _date = today();
  DateTime? _due;
  Terms? _terms;
  Picture? _photo;
  String? _photoId;
  Loan? _before;

  /// Whether they see this one too. Null until it's changed here.
  bool? _show;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _amountBox.dispose();
    super.dispose();
  }

  void _start() {
    if (_ready || !ref.read(allPeopleProvider).hasValue || !ref.read(allLoansProvider).hasValue) return;
    final people = ref.read(peopleProvider);
    Picked? byId(String? id) {
      final p = ref.read(personProvider(id ?? ''));
      return p == null ? null : Picked(p.name, person: p);
    }

    _currency = _chosen = ref.read(currencyProvider);
    if (widget.loanId != null) {
      final l = (ref.read(allLoansProvider).value ?? const []).where((l) => l.id == widget.loanId).firstOrNull;
      if (l == null) return;
      _before = l;
      _kind = l.kind;
      _currency = _chosen = l.currency;
      _amount.text = typedAmount(l.amount, l.currency);
      _note.text = l.note ?? '';
      _date = l.date;
      _due = l.due;
      _terms = l.terms;
      _photoId = l.photoId;
      _who = [?byId(l.personId)];
      _ready = true;
      return;
    }

    final p = widget.prefill;
    final q = p?.quick;
    _kind = LoanKind.parse(p?.kindName ?? 'lent');
    _who = [?byId(p?.personId)];
    if (q != null) {
      // Typed as a sentence, but typed.
      touched = true;
      _kind = switch (q.kind) {
        QuickKind.borrowed => LoanKind.borrowed,
        QuickKind.gotBack => LoanKind.gotBack,
        QuickKind.paidBack => LoanKind.paidBack,
        _ => LoanKind.lent,
      };
      _currency = _chosen = q.currency;
      if (q.amount != null) _amount.text = typedAmount(q.amount!, q.currency);
      if (_kind.isLoan || q.title.isNotEmpty) _note.text = q.title;
      if (q.date != null) _date = q.date!;
      if (q.people.firstOrNull case final n?) {
        final person = people.where((x) => x.id == n.id).firstOrNull;
        // Friends somebody else added aren't among your own people yet.
        final uid = ref.read(friendsProvider).where((f) => f.key == n.id).firstOrNull?.uid;
        _who = [Picked(person?.name ?? n.name, person: person, uid: uid)];
      }
      if (q.amount == null) _payAll();
    } else {
      _payAll();
    }
    _ready = true;
  }

  /// Your own record with them, if this pays something back.
  PrivateBook? get _book {
    final person = _person?.person;
    return _kind.isLoan || person == null || _before != null ? null : ref.read(privateBookProvider(person.id));
  }

  /// Whether something only you know of is open that way round, now or on that day.
  bool get _ownIsOpen => _own != null || _side(_book?.balances ?? const {}) != null;

  /// What of that was open by the day it was paid, and in which currency.
  (String, int)? get _own => _side(_book?.openOnDay(_date) ?? const {});

  /// The shared bills with someone who sees new entries: what is open there that this could
  /// pay back, and the interest on top of it.
  ({GroupBook book, int owed, int extra, int interest})? get _shared {
    final person = _person?.person;
    if (person == null || _kind.isLoan || !_open) return null;
    final group = ref.read(ledgerProvider).existingDirect(person, ref.read(recentGroupsProvider));
    final book = group == null ? null : ref.read(bookProvider(group.id));
    final me = book?.meId, them = book?.other?.id;
    if (book == null || me == null || them == null) return null;
    final (from, to) = _kind == LoanKind.gotBack ? (them, me) : (me, them);
    final (owed, extra) = book.between(from, to, paidOn: _date);
    if (owed + extra == 0) return null;
    // What goes beyond the bills.
    final interest = book.group.currency == _currency ? book.interestIn(_total, from, to, paidOn: _date) : 0;
    return (book: book, owed: owed, extra: extra, interest: interest);
  }

  /// What can be paid back, wherever that is written down.
  (String, int)? get _debt =>
      _own ??
      switch (_shared) {
        final s? => (s.book.group.currency, s.owed + s.extra),
        null => null,
      };

  (String, int)? _side(Map<String, int> open) {
    final sides = open.entries.where((e) => _kind == LoanKind.gotBack ? e.value > 0 : e.value < 0);
    final side = sides.where((e) => e.key == _currency).firstOrNull ?? sides.firstOrNull;
    return side == null ? null : (side.key, side.value.abs());
  }

  /// Paying back starts with everything that's open.
  void _payAll() {
    _gone = false;
    _offered = _debt;
    if (_offered case (final currency, final all)?) {
      _currency = currency;
      _amount.text = typedAmount(all, currency);
      // Nothing is left to type, so on a phone the keyboard goes.
      if (FocusManager.instance.highlightMode == FocusHighlightMode.touch) _amountBox.unfocus();
    }
  }

  /// What was filled in last. It follows when that changes under your hands, because they
  /// wrote down the same payment, for example.
  (String, int)? _offered;
  bool _gone = false;

  void _follow() {
    final was = _offered, now = _debt;
    if (was == null || was == now || was != (_currency, _total)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _offered != was) return;
      setState(() {
        _amount.clear();
        _payAll();
        _gone = now == null;
      });
    });
  }

  /// Whether the amount is just what was filled in.
  bool get _filled => _debt == (_currency, _total);

  /// Another kind, another day, or somebody else: an amount that was only filled in
  /// follows, one that was typed stays.
  void _turn(VoidCallback f) => _change(() {
    final filled = _filled;
    f();
    if (_total > 0 && !filled) return;
    if (filled) _amount.clear();
    _currency = _chosen;
    _payAll();
  });

  /// Another currency takes what is open in that one, if anything.
  void _exchange(String currency) => _change(() {
    final filled = _filled;
    _currency = _chosen = currency;
    if (_total > 0 && !filled) return;
    _amount.clear();
    if (_debt?.$1 == currency) _payAll();
  });

  void _change(VoidCallback f) => setState(() {
    touched = true;
    f();
    // Something else is open now because of you, not because it was paid.
    if (_offered != _debt) _offered = null;
  });

  int get _total => parseAmount(_amount.text, _currency) ?? 0;

  /// Whether this goes to the shared bills. Only for new entries: one that is
  /// already personal is shown from the page about that person. And what pays back
  /// something only you know of stays with it.
  bool get _open => _before == null && !_ownIsOpen && (_show ?? _person?.person?.open ?? false);

  Picked? get _person => _who.firstOrNull;

  Future<void> _save() async {
    final who = _person;
    if (_total <= 0 || who == null) {
      return setState(() => _tried = true);
    }
    final ledger = ref.read(ledgerProvider);
    final app = ProviderScope.containerOf(context, listen: false);
    final page = Overlay.of(context, rootOverlay: true);
    final open = _open, interest = _shared?.interest ?? 0;
    // What changes from here on is this payment itself.
    _offered = null;
    // First what may not work, so trying again never adds someone twice.
    final like = who.person ?? Person(id: '', name: who.name, uid: who.uid);
    final String home = !open
        ? _currency
        : ledger.existingDirect(like, ref.read(recentGroupsProvider))?.currency ?? ref.read(currencyProvider);
    final rate = home == _currency ? 1.0 : await ref.read(ratesProvider).rate(_currency, home, day: _date);
    if (rate == null) return toast('Go online to get the exchange rate');
    await keepFigures(ref, [who.name]);
    final person = await who.save(ledger);
    if (mounted) setState(() => _who = [Picked(person.name, person: person)]);
    final group = open ? await sharedWith(ref, person) : null;
    final photoId = _photo == null
        ? _photoId
        : await ref
              .read(photosProvider)
              .save(group == null ? 'users/${ref.read(meProvider).uid}' : 'groups/${group.id}', _photo!.bytes);
    final loan = Loan(
      id: _before?.id ?? '',
      personId: person.id,
      kind: _kind,
      amount: _total,
      currency: _currency,
      date: _date,
      due: _kind.isLoan && !open ? _due : null,
      terms: _kind.isLoan ? _terms : null,
      side: _before?.side,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      photoId: photoId,
    );
    if (group != null) {
      await ledger.showNew(person: person, group: group, loan: loan, rate: rate, photoId: photoId, interest: interest);
      if (!mounted) return;
      final router = GoRouter.of(context);
      close('/people/p-${person.id}');
      toast(
        group.active.any((m) => m.uid != null && m.uid != ref.read(meProvider).uid)
            ? 'Saved. ${person.name.split(' ').first} can see this too.'
            : 'Saved. ${person.name.split(' ').first} will see this once they join.',
        action: 'View',
        onAction: () => router.push('/people/p-${person.id}'),
      );
      return;
    }
    final payment = _before == null && !_kind.isLoan;
    final settles = payment ? whatSettles(app, const [], notes: [loan]) : null;
    await ledger.saveLoan(loan, isNew: _before == null);
    // The first time someone sets a due date is when a reminder makes sense.
    if (_kind.isLoan && _due != null && ref.read(settingsProvider).reminders) unawaited(Reminders.ask());
    if (!mounted) return;
    final router = GoRouter.of(context);
    final fromPerson = widget.prefill?.personId != null || _before != null;
    close('/private/${person.id}');
    toast(
      settles ?? 'Saved',
      action: fromPerson ? null : 'View',
      onAction: fromPerson ? null : () => router.push('/private/${person.id}'),
      done: payment,
    );
    if (settles != null) celebrate(page, landing: toastRect);
  }

  void _delete() {
    final l = _before!;
    final ledger = ref.read(ledgerProvider);
    attempt(() => ledger.setLoanDeleted(l, true));
    close('/private/${l.personId}');
    toast('Deleted', action: 'Undo', onAction: () => attempt(() => ledger.setLoanDeleted(l, false)));
  }

  Future<void> _pickDue() async {
    final picked = await pickOne<int>(
      context,
      title: 'When is it due?',
      options: const [(7, 'In a week'), (14, 'In 2 weeks'), (30, 'In a month'), (0, 'Pick a date')],
      subtitle: (d) => d == 0 ? '' : friendlyDay(d == 30 ? addMonths(today(), 1) : addDays(today(), d)),
    );
    if (picked == null || !mounted) return;
    final date = switch (picked) {
      0 => await pickDate(context, _due ?? addDays(today(), 7), first: _date),
      30 => addMonths(today(), 1),
      _ => addDays(today(), picked),
    };
    if (date != null) _change(() => _due = date);
  }

  Future<void> _pickTerms() async {
    final picked = await pickTerms(
      context,
      from: _date,
      now: _terms,
      due: _open ? null : _due,
      amount: _total > 0 ? _total : 1000 * Currency.of(_currency).unit,
      currency: _currency,
      private: !_open,
    );
    if (picked != null) _change(() => _terms = picked.$1);
  }

  /// What the balance will be once this is saved.
  int? _after() {
    final p = _who.firstOrNull;
    if (p == null || _total <= 0 || _before != null) return null;
    final events = [
      for (final l in ref.read(loansProvider))
        if (l.personId == p.person?.id && l.currency == _currency) l.event,
      LoanEvent(
        id: 'new',
        kind: _kind,
        amount: _total,
        date: _date,
        terms: _kind.isLoan ? _terms : null,
        order: 9000000000000000,
      ),
    ];
    return summariseLoans(events, _currency).balance;
  }

  String get _question => switch (_kind) {
    LoanKind.lent => 'Who borrowed from you?',
    LoanKind.borrowed => 'Who did you borrow from?',
    LoanKind.gotBack => 'Who paid you back?',
    _ => 'Who did you pay back?',
  };

  void _pick(Picked p) => _turn(() {
    // Showing it was meant for the one before.
    if (!_who.any(p.same)) _show = null;
    _who = [p];
  });

  Future<void> _askWho() async {
    final p = await askPerson(context, title: _question, action: 'Done');
    if (p != null && mounted) _pick(p);
  }

  /// Where that leaves you two, in a few words.
  String _afterWords(int after) {
    final money = formatMoney(after.abs(), _currency);
    final gives = _kind == LoanKind.lent || _kind == LoanKind.paidBack;
    final before = after - (gives ? _total : -_total);
    if (after == 0) return 'All settled';
    // It makes an open sum smaller, or goes on top of what is there already.
    if (before.sign == after.sign) return before.abs() > after.abs() ? '$money left' : '$money in all';
    return _kind.isLoan ? '$money in all' : '$money too much';
  }

  String _afterSaid(int after, String first) => after == 0
      ? 'After this, you two are settled'
      : after > 0
      ? 'After this, $first owes you ${formatMoney(after, _currency)}'
      : 'After this, you owe $first ${formatMoney(-after, _currency)}';

  Widget _under(String words, {String? said}) => Semantics(
    // Of its own, or it would be read before what it follows from.
    container: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(
        words,
        semanticsLabel: said,
        textAlign: TextAlign.center,
        style: Type.small.copyWith(color: context.c.muted),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(allPeopleProvider)
      ..watch(allLoansProvider);
    _start();
    if (!_ready) {
      return AppPage(title: 'Personal debt', close: true, fallback: '/private', children: const [Loading()]);
    }
    if (_before case final l? when l.deleted) return _Gone(l);
    final c = context.c;
    final special = _kind == LoanKind.forgiven || _kind == LoanKind.moved;
    final after = _open ? null : _after();
    final due = _due;
    final first = (_person?.name ?? 'them').split(' ').first;
    final seen = _open ? _FriendToo(_person == null ? null : first) : const OnlyYou();
    if (!_kind.isLoan && _before == null) ref.watch(booksProvider);
    final debt = _debt, all = _filled;
    _follow();
    final canShow = _before == null && !_ownIsOpen;
    final gives = _kind == LoanKind.lent || _kind == LoanKind.paidBack;
    // With large text it doesn't fit beside the title.
    final below = largeText(context);

    return guarded(
      fallback: '/private',
      NewFaces(
        child: AppPage(
          title: _before == null
              ? 'Personal debt'
              : special
              ? _kind.label
              : 'Edit',
          close: true,
          fallback: '/private',
          actions: [
            if (!below)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: seen),
              ),
            if (_before != null)
              IconButton(icon: const Icon(LucideIcons.trash2), tooltip: 'Delete', onPressed: _delete),
          ],
          bottom: MergeSemantics(
            child: Semantics(
              // What the lock on the button says.
              label: _open ? null : 'Only you can see it',
              child: BusyButton(
                label: _open ? 'Save and show $first' : 'Save',
                icon: _open ? LucideIcons.eye : LucideIcons.lock,
                onPressed: _save,
              ),
            ),
          ),
          problem: !_tried
              ? null
              : _total <= 0
              ? 'Enter an amount'
              : _person == null
              ? 'Pick someone'
              : null,
          children: [
            if (below) Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 14), child: seen),
            MoneyPass(
              left: PassFace(
                ref.watch(meProvider).name,
                label: 'You',
                photoUrl: ref.watch(meProvider).photoUrl,
                onTap: special || !gives
                    ? null
                    : () => _turn(() => _kind = _kind.isLoan ? LoanKind.borrowed : LoanKind.gotBack),
                said: special
                    ? null
                    : gives
                    ? 'Turn around: you got the money'
                    : 'You got the money',
              ),
              right: PassFace(
                _person?.name,
                label: _person == null ? null : first,
                onTap: special
                    ? null
                    : _person == null
                    ? _askWho
                    : gives
                    ? null
                    : () => _turn(() => _kind = _kind.isLoan ? LoanKind.lent : LoanKind.paidBack),
                said: special
                    ? null
                    : _person == null
                    ? _question
                    : gives
                    ? '$first got the money'
                    : 'Turn around: $first got the money',
              ),
              toRight: gives,
              sign: _kind.isLoan ? CoinSign.money : CoinSign.back,
              symbol: Currency.of(_currency).symbol,
              child: Column(
                children: [
                  const SizedBox(height: 4),
                  PassAmount(
                    controller: _amount,
                    currency: _currency,
                    focus: _amountBox,
                    autofocus: _before == null && _amount.text.isEmpty,
                    onChanged: (_) => _change(() {}),
                    onCurrency: _exchange,
                  ),
                  const SizedBox(height: 4),
                  if (special)
                    Text(_kind.label, style: Type.smallStrong)
                  else
                    WordMenu(
                      said: 'What happened',
                      options: const [
                        (LoanKind.lent, LucideIcons.arrowUpRight, 'Lent'),
                        (LoanKind.borrowed, LucideIcons.arrowDownLeft, 'Borrowed'),
                        (LoanKind.gotBack, LucideIcons.undo2, 'Got back'),
                        (LoanKind.paidBack, LucideIcons.redo2, 'Paid back'),
                      ],
                      value: _kind,
                      onChanged: (k) => _turn(() => _kind = k),
                    ),
                  // Its place is kept, or everything below would jump.
                  if (PassAmount.result(_amount.text, _currency) case final sum?)
                    _under(sum)
                  else if (after != null && (after.abs() != _total || !_kind.isLoan))
                    _under(_afterWords(after), said: _afterSaid(after, first))
                  else if (_shared case (:final extra, :final interest, owed: _, book: _)? when extra > 0 && _total > 0)
                    _under(
                      interest == 0
                          ? 'without interest'
                          : interest == _total
                          ? 'interest'
                          : 'with ${formatMoney(interest, _currency)} interest',
                    )
                  else if (_gone && _total == 0)
                    _under('Paid already')
                  else
                    _under('\u00A0', said: ''),
                ],
              ),
            ),
            if (_before == null) ...[
              const SizedBox(height: 14),
              FaceRow(picked: _person, asked: _question, onPicked: _pick),
            ],
            const SizedBox(height: 12),
            if (_kind.isLoan || special)
              TextField(
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 4,
                onChanged: (_) => _change(() {}),
                decoration: InputDecoration(
                  hintText: special ? 'Note' : 'What for?',
                  // What it was for as a picture, as soon as the words say so.
                  prefixIcon: lookAt(_note.text) == null
                      ? null
                      : Padding(
                          padding: const EdgeInsetsDirectional.only(start: 18, end: 12),
                          child: BillPic.loan(_note.text, seed: _before?.id ?? '', size: 28),
                        ),
                  prefixIconConstraints: const BoxConstraints(),
                ),
              )
            else if (debt != null)
              Row(
                children: [
                  Expanded(
                    child: AmountTile(
                      formatMoney(debt.$2, debt.$1),
                      'all of it',
                      on: all,
                      onTap: () => _change(_payAll),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AmountTile(
                      all || _total == 0 ? 'Another' : formatMoney(_total, _currency),
                      // Dollars are no part of rupees.
                      all || _total == 0 || debt.$1 != _currency
                          ? 'amount'
                          : _total < debt.$2
                          ? 'a part'
                          : 'more',
                      on: !all,
                      said: 'Another amount',
                      onTap: () {
                        if (all) _change(_amount.clear);
                        _amountBox.requestFocus();
                      },
                    ),
                  ),
                ],
              )
            // Its place is kept, or what is below would forget what was in sight.
            else
              const SizedBox.shrink(),
            const SizedBox(height: 10),
            Panel.rows([
              ChoiceField(
                icon: LucideIcons.calendar,
                label: friendlyDay(_date),
                said: 'Date',
                value: null,
                onTap: () async {
                  final d = await pickDate(context, _date, last: today());
                  if (d != null) _turn(() => _date = d);
                },
              ),
              if (_kind.isLoan && !_open)
                ChoiceField(
                  icon: LucideIcons.bellRing,
                  label: due == null ? 'Due date' : 'Due',
                  value: due == null ? null : friendlyDay(due),
                  clearLabel: 'Remove the due date',
                  onClear: () => _change(() => _due = null),
                  onTap: _pickDue,
                ),
              if (!_kind.isLoan && !special) NoteField(controller: _note, onChanged: () => _change(() {})),
              MoreRows(
                key: const ValueKey('more'),
                hint: [_kind.isLoan ? 'Interest, photo' : 'Photo', if (canShow) 'show $first too'].join(', '),
                rows: [
                  if (_kind.isLoan)
                    (
                      _terms != null,
                      ChoiceField(
                        icon: LucideIcons.percent,
                        label: 'Interest',
                        long: true,
                        // What they will really get, once they see it.
                        value: (_open ? publicTerms(_terms) : _terms)?.text(start: _date),
                        clearLabel: 'No interest',
                        onClear: _terms == null ? null : () => _change(() => _terms = null),
                        onTap: _pickTerms,
                      ),
                    ),
                  (
                    _photo != null || _photoId != null,
                    _photo != null || _photoId != null
                        ? PhotoStrip(
                            bytes: _photo?.bytes,
                            owner: 'users/${ref.read(meProvider).uid}',
                            photoId: _photoId,
                            label: 'Proof',
                            onRemove: () => _change(() {
                              _photo = null;
                              _photoId = null;
                            }),
                          )
                        : ChoiceField(
                            icon: LucideIcons.camera,
                            label: 'Photo or screenshot',
                            value: null,
                            onTap: () async {
                              final pic = await choosePicture(context, title: 'Add proof');
                              if (pic != null) _change(() => _photo = pic);
                            },
                          ),
                  ),
                  if (canShow)
                    (
                      _open,
                      SwitchRow(
                        key: const ValueKey('show'),
                        icon: _open ? LucideIcons.eye : LucideIcons.lock,
                        title: 'Show $first too',
                        value: _open,
                        // Something else is open there.
                        onChanged: (v) => _turn(() => _show = v),
                      ),
                    ),
                ],
              ),
            ]),
            if (_kind.isLoan && !_open && due != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
                child: Text(
                  kIsWeb
                      ? 'The Android app reminds you'
                      : ref.watch(settingsProvider.select((s) => s.reminders))
                      ? 'Only you get the reminder'
                      : 'Reminders are off in Settings',
                  style: Type.small.copyWith(color: c.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// For a link to an entry that isn't in the private record any more.
class _Gone extends ConsumerWidget {
  const _Gone(this.loan);
  final Loan loan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final public = loan.shownIn != null;
    return AppPage(
      title: 'Personal debt',
      close: true,
      fallback: '/private/${loan.personId}',
      children: [
        EmptyNote(
          title: public ? 'Public now' : 'Deleted',
          action: OutlinedButton(
            onPressed: () {
              if (public) return context.pushReplacement('/people/p-${loan.personId}');
              attempt(() => ref.read(ledgerProvider).setLoanDeleted(loan, false));
              goBack(context, '/private/${loan.personId}');
              toast('Restored');
            },
            child: Text(public ? 'Shared bills' : 'Restore'),
          ),
        ),
      ],
    );
  }
}

/// The eye that takes the place of [OnlyYou] when a friend will see it too.
class _FriendToo extends StatelessWidget {
  const _FriendToo(this.name);

  /// Null while nobody has been chosen.
  final String? name;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${name ?? 'They'} will see this too',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(LucideIcons.eye, size: 15),
        const SizedBox(width: 6),
        Flexible(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.34,
            child: Text(
              name == null ? 'Both of you' : '$name too',
              style: Type.small,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    ),
  );
}
