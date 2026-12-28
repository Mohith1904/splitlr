import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../app/state.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/quick_add.dart';
import '../core/split.dart';
import 'kit.dart';
import 'opening.dart';
import 'prefill.dart';
import 'private_actions.dart' show OnlyYou;

/// Opens it for a new bill anywhere, in a group, or [withName]: the person in [start].
Future<void> showQuickAdd(BuildContext context, {Prefill start = const Prefill(), String? withName}) =>
    showSheet<void>(context, (_) => _QuickAddSheet(start, withName));

/// The form for a sentence. A group or people in it count more than where it was typed.
Prefill _read(QuickAdd q, Prefill start) {
  final named = q.group != null || q.people.isNotEmpty;
  return Prefill(
    quick: q,
    groupId: q.group?.id ?? start.groupId,
    personKey: named ? null : start.personKey,
    personId: named ? null : start.personId,
  );
}

/// What someone could type. Another one stands in the box each time the sheet
/// opens, and the first one is not the same every day.
const _examples = ['dinner 1200 with Ravi and Priya', 'lent 500 to Ravi', 'petrol 2000 in Goa', 'auto 120 yesterday'];
int _turn = today().day;

/// Type a sentence, or pick what to add.
class _QuickAddSheet extends ConsumerStatefulWidget {
  const _QuickAddSheet(this.start, this.withName);
  final Prefill start;
  final String? withName;

  @override
  ConsumerState<_QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<_QuickAddSheet> {
  final _text = TextEditingController();
  final _box = FocusNode();
  late final _example = widget.start.groupId == null && widget.withName == null
      ? _examples[_turn++ % _examples.length]
      : 'dinner 1200';
  bool _opened = false;

  @override
  void dispose() {
    _text.dispose();
    _box.dispose();
    super.dispose();
  }

  /// The page opens first, under the sheet, so its own box can take over the
  /// keyboard. If the sheet closed first, Android would be hiding the keyboard
  /// just as the page asks for it, and hiding can win.
  Future<void> _open(String path, [Prefill? fill]) async {
    if (_opened) return;
    _opened = true;
    final sheet = ModalRoute.of(context)!;
    ModalWatcher.closesItself(sheet);
    unawaited(context.push(path, extra: fill));
    // A page with nothing to type in never takes it, so don't wait for long.
    for (var frame = 0; frame < 4 && _box.hasFocus; frame++) {
      await WidgetsBinding.instance.endOfFrame;
    }
    if (sheet.isCurrent) sheet.navigator!.pop();
  }

  void _submit() {
    final q = readQuickAdd(ref.read, _text.text);
    if (q == null) return;
    _open(q.isPrivate ? '/private/add' : '/add', _read(q, widget.start));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final q = readQuickAdd(ref.watch, _text.text);
    return SheetBody(
      title: ['Add a bill', if (widget.withName case final name?) 'with $name'].join(' '),
      padded: false,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _text,
                focusNode: _box,
                autofocus: true,
                textInputAction: TextInputAction.go,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: _example,
                  suffixIcon: q == null
                      ? null
                      : IconButton(icon: const Icon(LucideIcons.arrowRight), tooltip: 'Continue', onPressed: _submit),
                ),
              ),
              if (q != null) ...[
                const SizedBox(height: 12),
                _Understood(q),
                const SizedBox(height: 12),
                FilledButton(onPressed: _submit, child: const Text('Next')),
              ],
            ],
          ),
        ),
        if (q == null) ...[
          RowTile(
            leading: const IconBadge(LucideIcons.receipt),
            title: 'Shared bill',
            onTap: () => _open('/add', widget.start),
          ),
          RowTile(
            leading: IconBadge(LucideIcons.banknote, color: c.own, background: c.ownSoft),
            title: 'Personal debt',
            trailing: const OnlyYou(),
            onTap: () => _open('/private/add', Prefill(personId: widget.start.personId)),
          ),
          RowTile(
            leading: const IconBadge(LucideIcons.wallet),
            title: 'My spending',
            trailing: const OnlyYou(),
            onTap: () => _open('/add', const Prefill(justMe: true)),
          ),
        ],
      ],
    );
  }
}

/// A box on the website that takes a whole bill in one go. Pressing Enter opens
/// it filled in, ready to check and save.
class AddField extends ConsumerStatefulWidget {
  const AddField({super.key, this.groupId});
  final String? groupId;

  @override
  ConsumerState<AddField> createState() => _AddFieldState();
}

class _AddFieldState extends ConsumerState<AddField> {
  final _text = TextEditingController();
  final _box = FocusNode();

  @override
  void initState() {
    super.initState();
    _box.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _box.dispose();
    super.dispose();
  }

  void _go() {
    final q = readQuickAdd(ref.read, _text.text), start = Prefill(groupId: widget.groupId);
    if (q == null) {
      unawaited(showQuickAdd(context, start: start));
      return;
    }
    _text.clear();
    unawaited(context.push(q.isPrivate ? '/private/add' : '/add', extra: _read(q, start)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final q = readQuickAdd(ref.watch, _text.text);
    final example = widget.groupId == null ? 'Dinner 1200 with Ravi and Priya' : 'Dinner 1200';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 58,
          padding: const EdgeInsets.fromLTRB(24, 0, 7, 0),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(29),
            border: _box.hasFocus ? Border.all(color: c.ink, width: 1.8) : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: AtTime<int>(
                  // Typed out, letter by letter, during the opening.
                  pick: (t) => ((t - 2600) / 38).floor().clamp(0, example.length),
                  builder: (_, typed) => TextField(
                    controller: _text,
                    focusNode: _box,
                    textCapitalization: TextCapitalization.sentences,
                    style: Type.body.copyWith(fontSize: 17),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _go(),
                    decoration: InputDecoration(
                      hintText: typed < example.length ? '${example.substring(0, typed)}|' : example,
                      hintStyle: Type.body.copyWith(fontSize: 17, color: c.faint),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(64, 44),
                  padding: CutPill.room(44, before: 20),
                  textStyle: Type.button,
                ),
                onPressed: _go,
                child: const Text('Add a bill'),
              ),
            ],
          ),
        ),
        if (q != null) Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 0), child: _Understood(q)),
      ],
    );
  }
}

/// Shows what was understood, so nothing is a surprise on the next screen.
class _Understood extends StatelessWidget {
  const _Understood(this.q);
  final QuickAdd q;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final names = q.people.map((p) => p.isNew ? '${p.name} (new)' : p.name).join(', ');
    final who = switch (q.kind) {
      QuickKind.personal => 'Just you',
      QuickKind.expense => q.group != null && q.people.isEmpty ? q.group!.name : names,
      QuickKind.lent => 'Lent to $names',
      QuickKind.borrowed => 'Borrowed from $names',
      QuickKind.gotBack => '$names paid you back',
      QuickKind.paidBack => 'You paid $names back',
    };
    // What goes without saying is left out: that you paid, and equal shares.
    final bits = [
      if (q.amount != null) formatMoney(q.amount!, q.currency),
      if (q.title.isNotEmpty) q.title,
      who,
      if (q.payer != null) '${q.payer!.name.split(' ').first} paid',
      if (q.kind == QuickKind.expense)
        if (!q.includeMe) 'They owe all of it' else if (q.mode != SplitMode.equal) q.mode.label,
      if (q.date != null) friendlyDay(q.date!),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final b in bits)
          if (q.isPrivate && b == who)
            _chip(b, c.own, c.ownSoft, lock: true)
          else
            _chip(b, c.ink, Theme.of(context).chipTheme.backgroundColor ?? c.sunken),
      ],
    );
  }

  Widget _chip(String text, Color fg, Color bg, {bool lock = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lock)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: Icon(LucideIcons.lock, size: 14, color: fg, semanticLabel: 'Personal'),
          ),
        Flexible(
          child: Text(text, style: Type.smallStrong.copyWith(color: fg)),
        ),
      ],
    ),
  );
}

/// Reads a sentence using the people and groups in the app.
QuickAdd? readQuickAdd(T Function<T>(ProviderListenable<T>) read, String text) {
  if (text.trim().length < 2) return null;
  final friends = read(friendsProvider);
  final books = read(privateBooksProvider);
  final currency = read(currencyProvider);
  final people = <QuickPerson>[
    for (final p in read(peopleProvider)) QuickPerson(p.id, p.name),
    // Friends other people added, who aren't in your own list yet.
    for (final f in friends)
      if (f.person == null) QuickPerson(f.key, f.name),
  ];
  final keyOf = {for (final f in friends) f.key: f.person?.id ?? f.key};
  return parseQuickAdd(
    text,
    people: people,
    groups: [
      for (final g in read(groupsProvider))
        if (!g.isDirect)
          QuickGroup(g.id, g.name, {
            for (final f in friends)
              if (f.books.any((b) => b.$1.group.id == g.id)) keyOf[f.key]!,
          }),
    ],
    currency: currency,
    balances: {for (final b in books) b.person.id: b.balances[currency] ?? 0},
  );
}
