import '../core/money.dart';
import '../core/split.dart';
import 'kit.dart';

/// Someone who can pay for or share an expense.
class Slot {
  const Slot(this.id, this.name, {this.photoUrl, this.isMe = false});
  final String id;
  final String name;
  final String? photoUrl;
  final bool isMe;

  String get label => isMe ? 'You' : name;
}

/// Chooses how an expense is divided, showing everyone's share as you go.
class SplitEditor extends StatelessWidget {
  const SplitEditor({
    super.key,
    required this.total,
    required this.currency,
    required this.slots,
    required this.spec,
    required this.result,
    required this.onChanged,
    this.onUseTotal,
    this.each,
    this.modes = SplitMode.values,
  });

  final List<SplitMode> modes;
  final int total;
  final String currency;
  final List<Slot> slots;
  final SplitSpec spec;
  final SplitResult result;
  final ValueChanged<SplitSpec> onChanged;

  /// Sets the expense amount to what the items add up to.
  final ValueChanged<int>? onUseTotal;

  /// What everyone pays, when the page says it once above this. The names are
  /// enough then.
  final int? each;

  /// What everyone who's in pays, if that's the same for all of them.
  static int? sameForAll(SplitSpec spec, SplitResult result) {
    final shares = result.owed.values;
    final same = spec.mode == SplitMode.equal && shares.length > 1 && shares.toSet().length == 1;
    return same && shares.first > 0 ? shares.first : null;
  }

  /// Carries over as much as makes sense when the kind of split changes.
  static SplitSpec convert(SplitSpec from, SplitMode to, SplitResult now, List<Slot> slots) {
    final people = from.people.isEmpty ? slots.map((s) => s.id).toSet() : from.people;
    final ids = [
      for (final s in slots)
        if (people.contains(s.id)) s.id,
    ];
    return switch (to) {
      SplitMode.equal => SplitSpec.equally(ids),
      SplitMode.shares => SplitSpec(mode: to, values: {for (final id in ids) id: 1}),
      SplitMode.adjust => SplitSpec(mode: to, values: {for (final id in ids) id: 0}),
      SplitMode.exact => SplitSpec(mode: to, values: now.ok ? {...now.owed} : const {}),
      SplitMode.percent => SplitSpec(mode: to, values: _evenPercents(ids)),
      SplitMode.items => SplitSpec(mode: to, items: from.items, extras: from.extras),
    };
  }

  static Map<String, num> _evenPercents(List<String> ids) {
    final parts = allocate(10000, {for (final id in ids) id: 1});
    return {for (final e in parts.entries) e.key: e.value / 100};
  }

  void _set(String id, num? v) {
    final values = {...spec.values};
    if (v == null) {
      values.remove(id);
    } else {
      values[id] = v;
    }
    onChanged(SplitSpec(mode: spec.mode, values: values));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Ways(modes: modes, value: spec.mode, onChanged: (m) => onChanged(convert(spec, m, result, slots))),
        const SizedBox(height: 10),
        if (spec.mode == SplitMode.adjust)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text('Who had more? Type 200. Who had less? Type -200.', style: Type.small.copyWith(color: c.muted)),
          ),
        if (spec.mode == SplitMode.items)
          ItemsEditor(currency: currency, slots: slots, spec: spec, result: result, onChanged: onChanged)
        else
          Panel.rows([for (final s in slots) _row(context, s)]),
        if (result.problem != null && total > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(result.problem!, style: Type.smallStrong.copyWith(color: c.orange)),
                ),
                if (spec.mode == SplitMode.exact && result.left > 0 && _blank.isNotEmpty)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(48, 40)),
                    onPressed: () {
                      final rest = allocate(result.left, {for (final id in _blank) id: 1});
                      onChanged(SplitSpec(mode: spec.mode, values: {...spec.values, ...rest}));
                    },
                    child: Text(_blank.length == 1 ? 'Give it to ${_nameOf(_blank.first)}' : 'Share the rest'),
                  ),
                if (spec.mode == SplitMode.items && result.left != 0 && onUseTotal != null && spec.itemsTotal > 0)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(48, 40)),
                    onPressed: () => onUseTotal!(spec.itemsTotal),
                    child: Text('Use ${formatMoney(spec.itemsTotal, currency)}'),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  List<String> get _blank => [
    for (final s in slots)
      if ((spec.values[s.id] ?? 0) == 0) s.id,
  ];

  String _nameOf(String id) => slots.firstWhere((s) => s.id == id).label;

  Widget _row(BuildContext context, Slot s) {
    final c = context.c;
    final v = spec.values[s.id];
    final share = Text(
      total > 0 ? formatMoney(result.owed[s.id] ?? 0, currency) : '',
      style: Type.amount.copyWith(color: (result.owed[s.id] ?? 0) == 0 ? c.muted : c.ink),
    );
    final out = spec.mode == SplitMode.equal && (v ?? 0) <= 0;
    final name = Text(
      s.label,
      semanticsLabel: each == null || out ? null : '${s.label}, ${formatMoney(each!, currency)}',
      style: Type.strong.copyWith(color: out ? c.muted : c.ink),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final face = Avatar(s.name, photoUrl: s.photoUrl, size: 34);

    switch (spec.mode) {
      case SplitMode.equal:
        void toggle() => _set(s.id, out ? 1 : null);
        return MergeSemantics(
          child: RowInk(
            onTap: toggle,
            child: _line([
              Checkbox(value: !out, onChanged: (_) => toggle()),
              face,
              Expanded(child: name),
              if (each == null) share,
            ], left: 4),
          ),
        );

      case SplitMode.exact:
        return _line([
          face,
          Expanded(child: name),
          MoneyField(
            label: "${s.label}'s amount",
            value: v?.toInt(),
            currency: currency,
            onChanged: (x) => _set(s.id, x),
          ),
        ]);

      case SplitMode.percent:
        return _line([
          face,
          Expanded(child: name),
          share,
          NumberField(label: "${s.label}'s percent", value: v, suffix: '%', onChanged: (x) => _set(s.id, x)),
        ]);

      case SplitMode.shares:
        final n = (v ?? 0).toDouble();
        return _line([
          face,
          Expanded(child: name),
          share,
          Stepper1(value: n, label: s.label, onChanged: (x) => _set(s.id, x <= 0 ? null : x)),
        ], right: 4);

      case SplitMode.adjust:
        final on = v != null;
        return _line([
          Checkbox(value: on, semanticLabel: s.label, onChanged: (_) => _set(s.id, on ? null : 0)),
          face,
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                name,
                if (total > 0)
                  Text(formatMoney(result.owed[s.id] ?? 0, currency), style: Type.small.copyWith(color: c.muted)),
              ],
            ),
          ),
          if (on)
            MoneyField(
              label: s.label == 'You' ? 'Your extra' : "${s.label}'s extra",
              value: v == 0 ? null : v.toInt(),
              currency: currency,
              prefix: '',
              onChanged: (x) => _set(s.id, x ?? 0),
            ),
        ], left: 4);

      case SplitMode.items:
        return const SizedBox.shrink();
    }
  }

  Widget _line(List<Widget> children, {double left = 14, double right = 14}) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 58),
    child: Padding(
      padding: EdgeInsets.fromLTRB(left, 6, right, 6),
      child: Row(
        children: [
          for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(width: 10), w],
        ],
      ),
    ),
  );
}

/// Minus, a number, plus.
class Stepper1 extends StatelessWidget {
  const Stepper1({super.key, required this.value, required this.onChanged, required this.label});
  final double value;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        icon: const Icon(LucideIcons.minus, size: 18),
        tooltip: 'Fewer shares for $label',
        onPressed: value <= 0 ? null : () => onChanged(value <= 1 ? value - 0.5 : value - 1),
      ),
      SizedBox(
        width: 30,
        child: Text(
          value == value.roundToDouble() ? '${value.toInt()}' : '$value',
          textAlign: TextAlign.center,
          style: Type.amount,
        ),
      ),
      IconButton(
        icon: const Icon(LucideIcons.plus, size: 18),
        tooltip: 'More shares for $label',
        onPressed: () => onChanged(value < 1 ? value + 0.5 : value + 1),
      ),
    ],
  );
}

/// A small right-aligned number box that keeps its own text while you type.
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.suffix,
    this.prefix,
    this.width = 92,
    this.format,
    this.parse,
    this.hint = '0',
  });

  final num? value;
  final ValueChanged<num?> onChanged;
  final String label;
  final String? suffix;
  final String? prefix;
  final double width;
  final String Function(num)? format;
  final num? Function(String)? parse;
  final String hint;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _text = TextEditingController(text: _show(widget.value));
  final _focus = FocusNode();

  String _show(num? v) {
    if (v == null) return '';
    if (widget.format != null) return widget.format!(v);
    return v == v.roundToDouble() ? '${v.toInt()}' : '$v';
  }

  num? _read(String s) => widget.parse != null ? widget.parse!(s) : num.tryParse(s.replaceAll(',', '.').trim());

  @override
  void didUpdateWidget(NumberField old) {
    super.didUpdateWidget(old);
    // Changed from outside, not by typing here.
    if (widget.value != _read(_text.text) && !(widget.value == null && _text.text.isEmpty)) {
      if (!_focus.hasFocus || widget.value != old.value) _text.text = _show(widget.value);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    child: Semantics(
      label: widget.label,
      child: TextField(
        controller: _text,
        focusNode: _focus,
        textAlign: TextAlign.right,
        style: Type.amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        inputFormatters: [amountInput],
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.hint,
          hintStyle: Type.amount.copyWith(color: context.c.faint),
          prefixText: widget.prefix,
          suffixText: widget.suffix,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        ),
        onChanged: (s) => widget.onChanged(s.trim().isEmpty ? null : _read(s)),
      ),
    ),
  );
}

class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.label,
    required this.value,
    required this.currency,
    required this.onChanged,
    this.prefix,
    this.width = 118,
  });

  final String label;
  final int? value;
  final String currency;
  final String? prefix;
  final double width;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => NumberField(
    label: label,
    value: value,
    width: width,
    prefix: prefix ?? '${Currency.of(currency).symbol} ',
    format: (v) => editableAmount(v.toInt(), currency),
    parse: (s) => parseAmount(s, currency),
    onChanged: (v) => onChanged(v?.toInt()),
  );
}

/// The ways to split. Most bills are split equally or by exact amounts, so the
/// others wait behind "More".
class _Ways extends StatefulWidget {
  const _Ways({required this.modes, required this.value, required this.onChanged});
  final List<SplitMode> modes;
  final SplitMode value;
  final ValueChanged<SplitMode> onChanged;

  @override
  State<_Ways> createState() => _WaysState();
}

class _WaysState extends State<_Ways> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final shown = _all
        ? widget.modes
        : widget.modes.where((m) => m == SplitMode.equal || m == SplitMode.exact || m == widget.value).toList();
    return AnimatedSize(
      duration: Motion.of(context),
      curve: Motion.curve,
      alignment: Alignment.topLeft,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final m in shown)
            ChoiceChip(
              label: Text(m.label),
              selected: m == widget.value,
              labelStyle: Type.smallStrong.copyWith(color: context.c.ink),
              onSelected: (_) => widget.onChanged(m),
            ),
          if (shown.length < widget.modes.length)
            ActionChip(
              label: const Text('More'),
              tooltip: 'More ways to split',
              labelStyle: Type.smallStrong.copyWith(color: context.c.muted),
              onPressed: () => setState(() => _all = true),
            ),
        ],
      ),
    );
  }
}

/// The lines of a bill and who had what.
class ItemsEditor extends StatelessWidget {
  const ItemsEditor({
    super.key,
    required this.currency,
    required this.slots,
    required this.spec,
    required this.result,
    required this.onChanged,
  });

  final String currency;
  final List<Slot> slots;
  final SplitSpec spec;
  final SplitResult result;
  final ValueChanged<SplitSpec> onChanged;

  void _items(List<BillItem> items) => onChanged(SplitSpec(mode: SplitMode.items, items: items, extras: spec.extras));

  void _extras(BillExtras e) => onChanged(SplitSpec(mode: SplitMode.items, items: spec.items, extras: e));

  Future<void> _edit(BuildContext context, [int? index]) async {
    final done = await showSheet<(BillItem?,)>(
      context,
      (_) => _ItemSheet(item: index == null ? null : spec.items[index], currency: currency),
    );
    if (done == null) return;
    final items = [...spec.items];
    final (item,) = done;
    if (item == null) {
      items.removeAt(index!);
    } else if (index == null) {
      items.add(item);
    } else {
      items[index] = item;
    }
    _items(items);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // Until someone has two of something, and so knows how it works.
    final hint = spec.items.any((i) => i.qty > 1) && !spec.items.any((i) => i.shares.values.any((count) => count > 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (spec.items.isNotEmpty) ...[
          Panel.rows([for (final (n, item) in spec.items.indexed) _item(context, n, item)]),
          if (hint)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Tap a name again for one more', style: Type.small.copyWith(color: c.muted)),
            ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          onPressed: () => _edit(context),
          icon: const Icon(LucideIcons.plus, size: 18),
          label: const Text('Add an item'),
        ),
        const SizedBox(height: 14),
        Panel.rows([
          _extra('Tax', spec.extras.tax, (v) => _extras(spec.extras.copyWith(tax: v))),
          _extra(
            'Charges',
            said: 'Service and other charges',
            spec.extras.service,
            (v) => _extras(spec.extras.copyWith(service: v)),
          ),
          _extra('Tip', spec.extras.tip, (v) => _extras(spec.extras.copyWith(tip: v))),
          _extra('Discount', spec.extras.discount, (v) => _extras(spec.extras.copyWith(discount: v)), minus: true),
        ]),
        if (result.owed.isNotEmpty) ...[
          Semantics(header: true, label: 'Each person pays', child: const SizedBox(height: 14)),
          Panel.rows([
            for (final s in slots)
              if ((result.owed[s.id] ?? 0) != 0)
                RowTile(
                  dense: true,
                  leading: Avatar(s.name, photoUrl: s.photoUrl, size: 32),
                  title: s.label,
                  trailing: Text(formatMoney(result.owed[s.id]!, currency), style: Type.amount),
                ),
          ]),
        ],
      ],
    );
  }

  Widget _extra(String label, int value, ValueChanged<int> onChanged, {String? said, bool minus = false}) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
    child: Row(
      children: [
        Expanded(child: Text(label, style: Type.body)),
        MoneyField(
          label: said ?? label,
          value: value == 0 ? null : value,
          currency: currency,
          prefix: minus ? '− ${Currency.of(currency).symbol} ' : null,
          onChanged: (v) => onChanged(v ?? 0),
        ),
      ],
    ),
  );

  Widget _item(BuildContext context, int n, BillItem item) {
    final c = context.c;
    final everyone = slots.every((s) => (item.shares[s.id] ?? 0) == 1);
    void shares(Map<String, num> next) => _items([...spec.items]..[n] = item.copyWith(shares: next));

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RowInk(
            // The space around it in this tile.
            reach: EdgeInsets.fromLTRB(14, n == 0 ? 11 : 6, 10, 0),
            onTap: () => _edit(context, n),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.qty > 1 ? '${item.qty} × ${item.name}' : item.name,
                      style: Type.strong,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(formatMoney(item.amount, currency), style: Type.amount),
                  const SizedBox(width: 4),
                  Icon(LucideIcons.pencil, size: 15, color: c.faint, semanticLabel: 'Edit'),
                ],
              ),
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              FilterChip(
                label: const Text('Everyone'),

                selected: everyone,
                onSelected: (_) => shares(everyone ? {} : {for (final s in slots) s.id: 1}),
              ),
              for (final s in slots)
                () {
                  final count = item.shares[s.id] ?? 0;
                  final on = count > 0;
                  return FilterChip(
                    label: Text(count > 1 ? '${s.label.split(' ').first} ×$count' : s.label.split(' ').first),

                    selected: on && !everyone,
                    onSelected: (_) => shares(tapShare(item, s.id, slots.map((s) => s.id))),
                  );
                }(),
            ],
          ),
        ],
      ),
    );
  }
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({required this.item, required this.currency});
  final BillItem? item;
  final String currency;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late final _name = TextEditingController(text: widget.item?.name);
  late final _amount = TextEditingController(
    text: widget.item == null ? '' : editableAmount(widget.item!.amount, widget.currency),
  );
  late int _qty = widget.item?.qty ?? 1;
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final amount = parseAmount(_amount.text, widget.currency);
    if (amount == null || amount <= 0) {
      setState(() => _tried = true);
      return;
    }
    final name = _name.text.trim().isEmpty ? 'Item' : _name.text.trim();
    // A smaller quantity can't leave someone with more than there are.
    final shares = {
      for (final e in (widget.item?.shares ?? const <String, num>{}).entries) e.key: e.value > _qty ? _qty : e.value,
    };
    Navigator.pop(context, (BillItem(name: name, amount: amount, qty: _qty, shares: shares),));
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    title: widget.item == null ? 'Add an item' : 'Edit item',
    footer: Row(
      children: [
        if (widget.item != null) ...[
          OutlinedButton(onPressed: () => Navigator.pop(context, (null,)), child: const Text('Remove')),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: FilledButton(onPressed: _save, child: Text(widget.item == null ? 'Add' : 'Save')),
        ),
      ],
    ),
    children: [
      const SizedBox(height: 6),
      TextField(
        controller: _name,
        autofocus: widget.item == null,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.next,
        decoration: const InputDecoration(labelText: 'Item', hintText: 'Butter naan'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        inputFormatters: [amountInput],
        decoration: InputDecoration(
          labelText: _qty > 1 ? 'Price for all $_qty' : 'Price',
          prefixText: '${Currency.of(widget.currency).symbol} ',
          errorText: _tried ? 'Enter the price' : null,
        ),
        onSubmitted: (_) => _save(),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: Text('How many', style: Type.body)),
          IconButton(
            icon: const Icon(LucideIcons.minus, size: 18),
            tooltip: 'One less',
            onPressed: _qty <= 1 ? null : () => setState(() => _qty--),
          ),
          SizedBox(
            width: 30,
            child: Text('$_qty', style: Type.amount, textAlign: TextAlign.center),
          ),
          IconButton(
            icon: const Icon(LucideIcons.plus, size: 18),
            tooltip: 'One more',
            onPressed: _qty >= 99 ? null : () => setState(() => _qty++),
          ),
        ],
      ),
    ],
  );
}
