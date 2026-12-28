import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../app/state.dart';
import '../core/balances.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/upi.dart';
import '../data/books.dart';
import '../data/ledger.dart';
import '../data/models.dart';
import '../services/page.dart';
import '../services/pay.dart';
import 'entry_row.dart';
import 'kit.dart';
import 'mark_paid.dart';
import 'parts.dart';
import 'pay_sheet.dart';
import 'qr.dart';

/// Records a payment between two people, with their UPI details to pay from.
class SettlePage extends ConsumerStatefulWidget {
  const SettlePage({super.key, required this.gid, this.from, this.to, this.editId});
  final String gid;
  final String? from, to;
  final String? editId;

  @override
  ConsumerState<SettlePage> createState() => _SettlePageState();
}

class _SettlePageState extends ConsumerState<SettlePage> with Unsaved {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _box = FocusNode();
  String? _from, _to;

  /// Null for one from before that doesn't say.
  String? _method = 'upi';
  DateTime _date = today();
  bool _ready = false;
  int _tries = 0;
  Entry? _before;

  /// The amount is a box to type in, in the place where it stands.
  bool _typing = false;

  /// Only the bills are paid, not the interest that was asked for.
  bool _bare = false;

  /// All of it was recorded by someone else in the meantime.
  bool _gone = false;

  /// Records it the way the page stands at that moment, see [_pay].
  Future<void> Function()? _save;

  /// The book as it was when this was marked as paid. The page stays like that
  /// until the coin has landed.
  GroupBook? _paid;

  @override
  void initState() {
    super.initState();
    _box.addListener(() {
      if (_typing && !_box.hasFocus) setState(() => _typing = false);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _box.dispose();
    super.dispose();
  }

  /// Fills in what is owed now, with the interest that comes on top.
  void _choose(GroupBook book, String from, String to) {
    _from = from;
    _to = to;
    final (owed, extra) = _owed(book);
    _amount.text = typedAmount(owed + extra, book.group.currency);
  }

  /// What the bills between the two come to, and the interest on top of that by
  /// the day it was paid. That is only for the two it is about. A payment that is being
  /// changed counts as if it wasn't there yet.
  (int, int) _owed(GroupBook book) {
    if (_foreign(book)) return (0, 0);
    final (owed, extra) = _without(book).between(_from!, _to!, paidOn: _date);
    return (owed, _isOurs(book) ? extra : 0);
  }

  /// Money of another kind can't be compared with what is owed.
  bool _foreign(GroupBook book) => (_before?.currency ?? book.group.currency) != book.group.currency;

  bool _isOurs(GroupBook book) =>
      _from == book.meId || _to == book.meId || (_before != null && _before!.interest + _before!.letGo > 0);

  GroupBook _without(GroupBook book) {
    if (_before case final e?) {
      if (_base?.$1 != book) _base = (book, book.without(e));
      return _base!.$2;
    }
    return book;
  }

  /// The group, and what it would be without the payment that is being changed.
  (GroupBook, GroupBook)? _base;

  /// Whether one of the sums owed now was chosen.
  bool _taken = false;

  /// Whether a change leaves the money as it was. Then it's still for the same things.
  bool _same(int amount) => switch (_before) {
    _ when _taken => false,
    null => false,
    final e =>
      amount == e.handed && _from == e.paid.keys.first && _to == e.owed.keys.first && dayKey(_date) == dayKey(e.date),
  };

  /// Someone else may record the same payment while this page is open.
  void _follow(GroupBook? was, GroupBook? now) {
    if (was == null || now == null || _from == null || _before != null || _paid != null) return;
    final (owed, extra) = _owed(was);
    final (left, more) = _owed(now);
    if ((owed, extra) == (left, more)) return;
    final amount = parseAmount(_amount.text, now.group.currency) ?? 0;
    if (amount == 0 || amount != (_bare ? owed : owed + extra)) return;
    setState(() {
      _gone = left + more == 0;
      _amount.text = _gone ? '' : typedAmount(_bare && left > 0 ? left : left + more, now.group.currency);
    });
  }

  /// Changes who or when. If it was all of it before, it's all of it after. What was
  /// written down already did change hands, so that stays.
  void _change(GroupBook book, VoidCallback f) => setState(() {
    if (_before != null) {
      touched = true;
      return f();
    }
    final cur = book.group.currency;
    final (was, more) = _owed(book);
    final all = _bare || (parseAmount(_amount.text, cur) ?? 0) == was + more;
    f();
    if (!all) return;
    final (owed, extra) = _owed(book);
    _amount.text = typedAmount(_bare && owed > 0 ? owed : owed + extra, cur);
  });

  void _take(int sum, String cur, {bool bare = false, bool asItWas = false}) => setState(() {
    if (_before != null) touched = true;
    _taken = !asItWas;
    _amount.text = typedAmount(sum, cur);
    _bare = bare;
    _typing = false;
  });

  /// Turns the amount into a box, ready to be typed over.
  void _type() {
    setState(() {
      _typing = true;
      _bare = false;
      _amount.selection = TextSelection(baseOffset: 0, extentOffset: _amount.text.length);
    });
    _box.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    ref.listen(bookProvider(widget.gid), (was, now) => _follow(was, now));
    final live = ref.watch(bookProvider(widget.gid)), book = _paid ?? live;
    final g = book?.group;
    if (book == null || g == null) {
      return AppPage(title: 'Settle up', fallback: '/groups/${widget.gid}', children: const [Loading()]);
    }
    if (!_ready) {
      _ready = true;
      if (widget.editId != null) {
        final e = book.entries.where((e) => e.id == widget.editId).firstOrNull;
        if (e != null) {
          _before = e;
          _from = e.paid.keys.first;
          _to = e.owed.keys.first;
          _amount.text = typedAmount(e.handed, e.currency);
          _bare = e.letGo > 0 && e.interest == 0;
          _date = e.date;
          _method = e.method;
          _note.text = e.note ?? '';
        }
      } else if (widget.from != null && widget.to != null) {
        _choose(book, widget.from!, widget.to!);
      } else {
        final mine = [...book.myDebts, ...book.myInterest];
        if (mine.length == 1 || mine.isEmpty && book.debts.length == 1) {
          final d = mine.firstOrNull ?? book.debts.first;
          _choose(book, d.from, d.to);
        }
      }
    }

    // More than one possibility: choose which payment first.
    if (_from == null) {
      final others = book.debts.where((d) => !book.myDebts.contains(d)).toList();
      Widget row(Debt d) =>
          DebtRow(book, d, note: _interest(book, d), onTap: () => setState(() => _choose(book, d.from, d.to)));
      return AppPage(
        title: 'Settle up',
        close: true,
        fallback: '/groups/${g.id}',
        children: [
          if (book.debts.isEmpty && book.myInterest.isEmpty)
            const Panel(padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16), child: SettledWords()),
          if (book.myDebts.isNotEmpty || book.myInterest.isNotEmpty) ...[
            Panel.rows([for (final d in book.myDebts) row(d), for (final d in book.myInterest) row(d)]),
            if (others.isNotEmpty) const SectionTitle('Others'),
          ],
          if (others.isNotEmpty) Panel.rows([for (final d in others) row(d)]),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => setState(() {
              _from = book.meId ?? g.active.first.id;
              _to = g.active.firstWhere((m) => m.id != _from, orElse: () => g.active.first).id;
            }),
            child: const Text('Other payment'),
          ),
        ],
      );
    }

    final cur = _before?.currency ?? g.currency;
    final amount = parseAmount(_amount.text, cur) ?? 0;
    // Paying into the pool means paying whoever holds it.
    final payee = g.members[_to == poolId ? g.poolHolder : _to];
    final contact = payee == null ? null : contactOf(payee, ref.watch(peopleProvider), ref.watch(meProvider).uid);
    final upi = payee?.upiId ?? contact?.upiId;
    final payingThem = _from == book.meId && payee != null && payee.id != book.meId;
    final byUpi = _method == 'upi' && payingThem;
    // On a phone it can be paid right here.
    final here = hasPayApps && byUpi && cur == 'INR' && _before == null;
    final number = here ? upiNumber(contact?.phone) : null;
    final (owed, extra) = _owed(book);
    final full = owed + extra, both = owed > 0 && extra > 0;
    final typing = _typing || amount <= 0;
    final before = _before, wasLetGo = (before?.letGo ?? 0) > 0;
    final bare = both && (_bare || wasLetGo) && amount == owed, all = !typing && !bare && amount == full;
    // Only whoever gets the interest can do without it.
    final canLetGo = _to == book.meId || wasLetGo;
    // What is typed covers the bills first, and the rest of it is interest.
    final (interest, letGo) = _same(amount)
        ? (before!.interest, before.letGo)
        : (
            _isOurs(book) && !_foreign(book) ? _without(book).interestIn(amount, _from!, _to!, paidOn: _date) : 0,
            bare && canLetGo ? extra : 0,
          );
    final pool = _from == poolId || _to == poolId;
    // What a sum comes to, or what is in an amount that isn't on one of the tiles.
    final under =
        (typing ? PassAmount.result(_amount.text, cur) : null) ??
        switch (interest) {
          // That it's gone then, or still there, isn't something to find out later.
          _ when letGo > 0 => '${formatMoney(letGo, cur)} interest waived',
          _ when bare => '${formatMoney(extra, cur)} interest stays open',
          _ when amount <= 0 && _gone => 'Paid already',
          _ when amount <= 0 || extra == 0 && interest == 0 || all => null,
          0 => 'without interest',
          _ when interest == amount => 'interest',
          _ => 'with ${formatMoney(interest, cur)} interest',
        };

    final problem = amount <= 0
        ? 'Enter an amount'
        : _from == _to
        ? 'Choose two different people'
        : null;

    Future<void> save() async {
      // A second press before the page has changed.
      if (_paid != null) return;
      if (problem != null) return setState(() => _tries++);
      final ledger = ref.read(ledgerProvider);
      final note = _note.text.trim().isEmpty ? null : _note.text.trim();
      if (_before case final before?) {
        await ledger.saveEntry(
          g,
          Entry(
            id: before.id,
            groupId: g.id,
            kind: _from == poolId
                ? EntryKind.poolOut
                : _to == poolId
                ? EntryKind.poolIn
                : EntryKind.payment,
            title: before.title,
            amount: amount - interest,
            currency: before.currency,
            rate: before.rate,
            date: _date,
            paid: {_from!: amount - interest},
            owed: {_to!: amount - interest},
            method: _method,
            interest: interest,
            letGo: letGo,
            note: note,
            photoId: before.photoId,
          ),
          before: before,
        );
        if (!context.mounted) return;
        close('/groups/${g.id}');
        return toast('Saved');
      }
      final page = Overlay.of(context, rootOverlay: true);
      final payment = paymentEntry(
        g,
        from: _from!,
        to: _to!,
        amount: amount - interest,
        date: _date,
        method: _method ?? 'other',
        note: note,
        interest: interest,
        letGo: letGo,
      );
      final settles = whatSettles(ProviderScope.containerOf(context, listen: false), [(book, payment)]);
      setState(() {
        _paid = book;
        _typing = false;
      });
      try {
        // The coin flies while it's being saved, and the page waits for both.
        await Future.wait<void>([
          ledger.saveEntry(g, payment),
          Future.delayed(MediaQuery.disableAnimationsOf(context) ? Duration.zero : MoneyPass.flight),
        ]);
      } on Object {
        if (mounted) setState(() => _paid = null);
        rethrow;
      }
      // Unless it was closed in the meantime.
      if (context.mounted && (ModalRoute.isCurrentOf(context) ?? true)) close('/groups/${g.id}');
      toast(settles ?? 'Payment recorded', done: true);
      if (settles != null) celebrate(page, landing: toastRect);
    }

    _save = save;
    Future<String?> addUpi() async {
      final id = await askText(
        context,
        title: "${payee!.name}'s UPI ID",
        action: 'Save',
        label: 'UPI ID',
        helper: payee.joined ? 'Only you see this' : null,
        keyboard: TextInputType.emailAddress,
        caps: TextCapitalization.none,
        check: upiProblem,
      );
      if (id == null || id.isEmpty) return null;
      attempt(() => ref.read(ledgerProvider).setUpiFor(g, payee, id, contact: contact));
      return id;
    }

    Future<void> pay() async {
      if (problem != null) return setState(() => _tries++);
      // Without an ID or a number there is nothing to pay to.
      final id = upi ?? (number == null ? await addUpi() : null);
      if (id == null && number == null || !context.mounted) return;
      final paid = await paySheet(context, name: payee!.name, upiId: id, phone: number, amount: amount);
      // Somebody may have written it down in the meantime, so it's the page of now that counts.
      if (paid && mounted) attempt(() async => _save?.call());
    }

    // Nothing changes any more while the coin is in the air.
    return guarded(
      fallback: '/groups/${g.id}',
      AbsorbPointer(
        absorbing: _paid != null,
        child: AppPage(
          title: _before != null
              ? 'Edit payment'
              : _to == poolId
              ? 'Add to the pool'
              : _from == poolId
              ? 'Take from the pool'
              : 'Payment',
          close: true,
          fallback: '/groups/${g.id}',
          bottom: _before != null
              ? BusyButton(label: 'Save', onPressed: save)
              : here && _paid == null
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: OutlinedButton(onPressed: () => attempt(save), child: const OneLine('Already paid')),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(style: beside, onPressed: pay, child: const OneLine('Pay')),
                      ),
                    ],
                  ),
                )
              : _PayButton(
                  label: pool ? 'Save' : 'Mark as paid',
                  done: pool ? 'Saved' : 'Paid',
                  tone: _to == book.meId ? c.jade : c.ink,
                  paid: _paid != null,
                  onPressed: () => attempt(save),
                ),
          problem: _tries > 0 ? problem : null,
          tries: _tries,
          children: [
            MoneyPass(
              left: _face(book, _from!, pays: true),
              right: _face(book, _to!, pays: false),
              toRight: true,
              coinRight: _before != null || _paid != null,
              sign: _before != null || _paid != null ? CoinSign.done : CoinSign.money,
              symbol: Currency.of(cur).symbol,
              child: Column(
                children: [
                  const SizedBox(height: 2),
                  // A long one gets smaller. It stays in the middle of its line then,
                  // out of the way of the coin.
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 45),
                    child: Center(
                      heightFactor: 1,
                      child: typing
                          ? Semantics(
                              container: true,
                              child: PassAmount(
                                controller: _amount,
                                currency: cur,
                                focus: _box,
                                autofocus: amount == 0,
                                onChanged: (_) => setState(() {
                                  touched = true;
                                  _typing = true;
                                  _bare = false;
                                }),
                              ),
                            )
                          : _Sum(formatMoney(amount, cur), onTap: _type),
                    ),
                  ),
                  if (under != null)
                    Semantics(
                      container: true,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          under,
                          textAlign: TextAlign.center,
                          style: Type.small.copyWith(color: c.muted),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Nothing owed without this one, so there's only the sum it had.
            if (full == 0 && before != null) ...[
              const SizedBox(height: 10),
              _Tiles(
                [
                  AmountTile(
                    formatMoney(before.handed, cur),
                    'as it was',
                    on: !typing && amount == before.handed,
                    onTap: () => _take(before.handed, cur, asItWas: true),
                  ),
                ],
                other: typing || amount != before.handed,
                onOther: _type,
              ),
            ],
            if (full > 0) ...[
              const SizedBox(height: 10),
              _Tiles(
                [
                  AmountTile(
                    formatMoney(full, cur),
                    both
                        ? 'with interest'
                        : extra > 0
                        ? 'interest'
                        : 'all of it',
                    on: all,
                    onTap: () => _take(full, cur),
                  ),
                  if (both)
                    AmountTile(
                      formatMoney(owed, cur),
                      'without',
                      on: bare,
                      said:
                          '${formatMoney(owed, cur)} without interest, '
                          '${formatMoney(extra, cur)} interest ${canLetGo ? 'is waived' : "isn't paid yet"}',
                      onTap: () => _take(owed, cur, bare: true),
                    ),
                ],
                other: !all && !bare,
                onOther: _type,
              ),
            ],
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: RoundTools([
                for (final (id, icon, word) in const [
                  ('upi', LucideIcons.qrCode, 'UPI'),
                  ('cash', LucideIcons.banknote, 'Cash'),
                  ('bank', LucideIcons.landmark, 'Bank'),
                  ('other', LucideIcons.wallet, 'Other'),
                ])
                  RoundTool(
                    icon,
                    word,
                    () => setState(() {
                      if (_before != null && _method != id) touched = true;
                      _method = id;
                    }),
                    on: _method == id,
                  ),
              ]),
            ),
            if (byUpi) ...[
              const SizedBox(height: 16),
              if (upi == null && number == null)
                Panel(
                  child: ChoiceField(icon: LucideIcons.qrCode, label: 'Add UPI ID', value: null, onTap: addUpi),
                )
              else if (here)
                Panel(
                  child: RowTile(
                    leading: Icon(upi == null ? LucideIcons.contact : LucideIcons.landmark, size: 20, color: c.muted),
                    title: upi ?? spacedNumber(number!),
                    titleStyle: Type.body,
                    dense: true,
                    trailing: CopyWord(upi ?? number!),
                  ),
                )
              else
                UpiCard(
                  name: payee.name,
                  upiId: upi!,
                  amount: cur == 'INR' ? amount : 0,
                  note: g.isDirect ? '' : g.name,
                ),
            ],
            const SizedBox(height: 20),
            _pills(book),
            const SizedBox(height: 16),
            Text(
              'Splitlr never moves money',
              textAlign: TextAlign.center,
              style: Type.small.copyWith(color: c.muted),
            ),
          ],
        ),
      ),
    );
  }

  /// Only for the two it is about.
  static String? _interest(GroupBook book, Debt d) {
    if (book.justInterest.contains(d)) return 'Interest';
    final extra = d.from == book.meId || d.to == book.meId ? book.extraOn(d) : 0;
    return extra == 0 ? null : '+ ${formatMoney(extra, book.group.currency)} interest';
  }

  /// When it was paid, and what there is to say about it.
  Widget _pills(GroupBook book) {
    final now = today(), note = _note.text.trim();
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        OptionPill(
          LucideIcons.calendar,
          'Paid ${onDay(_date).replaceFirst('on ', '')}',
          () async {
            final d = await pickDate(context, _date, last: _date.isAfter(now) ? _date : now);
            if (d != null && mounted) _change(book, () => _date = d);
          },
          set: _date != now,
          said: 'Date',
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.textScalerOf(context).scale(200)),
          child: OptionPill(
            LucideIcons.pencilLine,
            note.isEmpty ? 'Note' : note.split('\n').first,
            _write,
            set: note.isNotEmpty,
            said: note.isEmpty ? null : 'Note',
            onClear: note.isEmpty ? null : () => setState(_note.clear),
          ),
        ),
      ],
    );
  }

  /// Asks for the note. What's typed stays, however the sheet is closed.
  Future<void> _write() async {
    final was = _note.text;
    await showSheet<void>(
      context,
      (ctx) => SheetBody(
        title: 'Note',
        footer: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
        children: [
          const SizedBox(height: 6),
          Semantics(
            label: 'Note',
            child: TextField(
              controller: _note,
              autofocus: true,
              onChanged: (_) => touched = true,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
        ],
      ),
    );
    if (mounted) setState(() => touched = touched || _note.text != was);
  }

  /// Short enough to read under a face. With two of them it's `Ravi K.`, or the
  /// whole name if that could be both again.
  static String _short(Group g, String id) {
    String brief(String name) {
      final words = name.trim().split(' ');
      return words.length < 2 ? name : '${words.first} ${words.last.characters.first}.';
    }

    final name = firstName(g, id), short = brief(name);
    return id == poolId || g.members.values.where((m) => brief(m.name) == short).length > 1 ? name : short;
  }

  PassFace _face(GroupBook book, String id, {required bool pays}) {
    final g = book.group, me = id == book.meId;
    return PassFace(
      g.nameOf(id),
      icon: id == poolId ? LucideIcons.piggyBank : null,
      label: me ? 'You' : _short(g, id),
      photoUrl: g.members[id]?.photoUrl,
      said: '${me ? 'You' : g.nameOf(id)} ${pays ? 'pay' : 'receive'}${me ? '' : 's'}, Change',
      onTap: () async {
        final picked = await pickOne<String>(
          context,
          title: pays ? 'Who pays?' : 'Who gets it?',
          selected: id,
          options: [
            for (final m in g.active) (m.id, m.id == book.meId ? 'You' : m.name),
            if (g.poolOn) (poolId, 'Trip pool'),
          ],
          leading: (x) =>
              x == poolId ? const IconBadge(LucideIcons.piggyBank, size: 36) : Avatar(g.nameOf(x), size: 36),
        );
        if (picked == null || !mounted) return;
        _change(book, () {
          // Nobody pays themselves, so choosing the other one turns it around.
          if (pays) {
            if (picked == _to) _to = _from;
            _from = picked;
          } else {
            if (picked == _from) _from = _to;
            _to = picked;
          }
        });
      },
    );
  }
}

/// The amount as it will be saved. A tap turns it into a box.
class _Sum extends StatelessWidget {
  const _Sum(this.amount, {required this.onTap});
  final String amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Said(
      label: '$amount, Change',
      onTap: onTap,
      child: PressWords(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: ChangingText(
            amount,
            style: Type.title.copyWith(fontSize: Type.wide ? 27 : 30, height: 1.1, color: context.c.ink),
          ),
        ),
      ),
    ),
  );
}

/// One or two sums to choose from, and a pencil for another one.
class _Tiles extends StatelessWidget {
  const _Tiles(this.sums, {required this.other, required this.onOther});
  final List<Widget> sums;

  /// Whether it's another one.
  final bool other;
  final VoidCallback onOther;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final stacked = largeText(context);
    // Next to two sums there's only room for the pencil.
    final words = stacked || sums.length < 2;
    final pencil = Icon(LucideIcons.pencil, size: 19, color: other ? c.ink : c.muted);
    final another = Said(
      selected: other,
      inMutuallyExclusiveGroup: true,
      label: 'Another amount',
      onTap: onOther,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(
            color: other ? c.ink : Colors.transparent,
            width: 1.8,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOther,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Center(
              child: !words
                  ? pencil
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        spacing: 9,
                        children: [
                          pencil,
                          Text('Another amount', style: Type.strong.copyWith(color: c.ink)),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    if (stacked) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [...sums, another]);
    }
    return LayoutBuilder(
      builder: (context, box) {
        final width = words ? (box.maxWidth - 10) / 2 : 64.0;
        return Stack(
          children: [
            Row(
              spacing: 10,
              children: [
                for (final s in sums) Expanded(child: s),
                SizedBox(width: width),
              ],
            ),
            // As tall as the ones beside it.
            Positioned(top: 0, bottom: 0, right: 0, width: width, child: another),
          ],
        );
      },
    );
  }
}

/// Says that it's paid while the coin is in the air. Green when it comes to you.
class _PayButton extends StatelessWidget {
  const _PayButton({
    required this.label,
    required this.done,
    required this.tone,
    required this.paid,
    required this.onPressed,
  });
  final String label, done;
  final Color tone;
  final bool paid;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: ColorTween(end: paid ? tone : context.c.ink),
    duration: Motion.of(context),
    builder: (context, color, _) => FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        disabledBackgroundColor: color,
        disabledForegroundColor: context.c.onInk,
      ),
      onPressed: paid ? null : onPressed,
      child: Swap(child: Text(paid ? done : label, key: ValueKey(paid))),
    ),
  );
}

/// Someone's UPI QR code with the amount filled in, and their ID to copy. On a phone it can
/// be sent, or saved for the scanner of a payment app.
class UpiCard extends StatelessWidget {
  const UpiCard({super.key, required this.name, required this.upiId, this.amount = 0, this.note = '', this.caption});
  final String name, upiId, note;
  final int amount;
  final String? caption;

  String get _link => upiLink(id: upiId, name: name, amount: amount, note: note);

  Future<Uint8List> _picture() => qrPicture(
    _link,
    title: [name.split(' ').first, if (amount > 0) formatMoney(amount, 'INR')].join('  '),
    below: upiId,
  );

  Future<void> _share() async {
    final file = XFile.fromData(await _picture(), mimeType: 'image/png', name: 'upi.png');
    await SharePlus.instance.share(ShareParams(files: [file], fileNameOverrides: const ['upi.png']));
  }

  Future<void> _keep() async {
    final saved = await savePicture('upi-${name.split(' ').first.toLowerCase()}.png', await _picture());
    // Between people a code from a picture is good for 2,000 at most: NPCI/UPI/2019-20/OC/76.
    toast(
      !saved
          ? "Couldn't save it. Try Share"
          : amount > 200000
          ? 'Saved. Payment apps take saved codes up to ₹2,000'
          : 'Saved. Scan it from your photos in a payment app',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          QrCode(_link, size: 176),
          const SizedBox(height: 10),
          Text(
            caption ?? (amount > 0 ? 'Scan to pay ${formatMoney(amount, 'INR')}' : 'Scan to pay'),
            textAlign: TextAlign.center,
            style: Type.small.copyWith(color: c.muted),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: upiId));
              toast('UPI ID copied');
            },
            icon: const Icon(LucideIcons.copy, size: 17),
            label: Text(upiId, overflow: TextOverflow.ellipsis),
          ),
          if (hasPayApps && !inPhoneFrame) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 18,
              children: [
                RoundTool(LucideIcons.share2, 'Share', () => attempt(_share), said: 'Share the code', fill: c.pick),
                RoundTool(
                  LucideIcons.download,
                  'Save',
                  () => attempt(_keep),
                  said: 'Save the code as a picture',
                  fill: c.pick,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
