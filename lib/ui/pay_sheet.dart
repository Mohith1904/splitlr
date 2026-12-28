import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../app/state.dart';
import '../core/money.dart';
import '../core/upi.dart';
import '../services/page.dart';
import '../services/pay.dart';
import 'contact_list.dart' show LetterFace;
import 'kit.dart';
import 'parts.dart';
import 'settle.dart' show UpiCard;

/// Pays somebody: on a phone in the payment app you choose, everywhere else with a code to
/// scan. True once you say that it went through.
///
/// The app opens where it starts, with their UPI ID on the clipboard, or their [phone] number
/// if there is no ID. A payment to a person that another app has filled in already is one
/// that UPI apps have to refuse: NPCI/UPI/CC/01 of 18 September 2026, 7.9.
Future<bool> paySheet(
  BuildContext context, {
  required String name,
  String? upiId,
  String? phone,
  int amount = 0,
}) async =>
    await showSheet<bool>(
      context,
      (_) => _PaySheet(name: name, upiId: upiId, number: upiNumber(phone), amount: math.max(0, amount)),
    ) ??
    false;

/// Which app was used last, so it comes first the next time.
const _lastApp = 'payApp';

class _PaySheet extends ConsumerStatefulWidget {
  const _PaySheet({required this.name, required this.upiId, required this.number, required this.amount});
  final String name;
  final String? upiId, number;

  /// In paise, or zero when it isn't clear how much.
  final int amount;

  @override
  ConsumerState<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends ConsumerState<_PaySheet> {
  late final _back = AppLifecycleListener(onResume: _returned);
  late final Future<List<PayApp>> _apps;

  /// The payment app has been opened, and now it's about how that went.
  bool _left = false, _asks = false;

  /// All the apps, not only as many as two lines hold.
  bool _all = false;

  String get _first => widget.name.split(' ').first;
  String? get _sum => widget.amount > 0 ? formatMoney(widget.amount, 'INR') : null;

  @override
  void initState() {
    super.initState();
    _back;
    _apps = hasPayApps
        ? payApps(last: ref.read(prefsProvider).getString(_lastApp)).catchError((Object _) => const <PayApp>[])
        : Future.value(const []);
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _returned() {
    if (_left && mounted) setState(() => _asks = true);
  }

  Future<void> _open(PayApp app) async {
    final sum = _sum, id = widget.upiId;
    await Clipboard.setData(ClipboardData(text: id ?? widget.number!));
    _left = true;
    var opened = false;
    try {
      opened = await openPayApp(
        app,
        words: '${sum == null ? 'Pay $_first' : '$sum to $_first'}. ${id == null ? 'Number' : 'UPI ID'} copied',
      );
    } on PlatformException {
      // Taken off the phone a moment ago.
    }
    if (!opened) {
      _left = false;
      return toast("${app.name} didn't open");
    }
    unawaited(ref.read(prefsProvider).setString(_lastApp, app.id));
    if (!inPhoneFrame) return;
    toast('On your phone, ${app.name} opens now');
    await Future<void>.delayed(const Duration(milliseconds: 900));
    _returned();
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: Motion.of(context),
    curve: Motion.curve,
    alignment: Alignment.topCenter,
    child: _asks ? _question(context) : _choice(context),
  );

  Widget _question(BuildContext context) => SheetBody(
    title: 'Paid $_first?',
    footer: Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => setState(() => _asks = _left = false),
            child: const OneLine('Not yet'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            style: beside,
            onPressed: () => Navigator.pop(context, true),
            child: const OneLine('Yes, paid'),
          ),
        ),
      ],
    ),
    children: [_who(context)],
  );

  /// Their face with the sum beside it.
  Widget _who(BuildContext context) {
    final c = context.c, number = widget.number, id = widget.upiId;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 0, 12),
      child: Row(
        children: [
          Avatar(widget.name, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_sum case final sum?) OneLine(sum, style: Type.amountBig),
                Text(
                  id ?? (number == null ? widget.name : spacedNumber(number)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.small.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
          if (!_asks && (id ?? number) != null) CopyWord(id ?? number!),
        ],
      ),
    );
  }

  Widget _choice(BuildContext context) => FutureBuilder(
    future: _apps,
    builder: (context, found) {
      final apps = found.data ?? const <PayApp>[], id = widget.upiId;
      final loading = found.connectionState != ConnectionState.done;
      // Nothing to open here, so another phone has to scan it.
      if (!loading && apps.isEmpty && id != null) {
        return SheetBody(
          title: ['Pay $_first', ?_sum].join(' '),
          footer: FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("I've paid")),
          children: [UpiCard(name: widget.name, upiId: id, amount: widget.amount, caption: 'Scan to pay')],
        );
      }
      return SheetBody(
        title: 'Pay $_first',
        footer: !loading && apps.isEmpty
            ? FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("I've paid"))
            : null,
        children: [
          _who(context),
          const SizedBox(height: 8),
          if (loading) const SizedBox(height: 96) else if (apps.isNotEmpty) _grid(apps),
          if (loading || apps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
              child: Text(
                'Opens with the ${id == null ? 'number' : 'UPI ID'} copied, ready to paste',
                textAlign: TextAlign.center,
                style: Type.small.copyWith(color: context.c.muted),
              ),
            ),
          if (id != null && !loading)
            ChoiceField(
              icon: LucideIcons.qrCode,
              label: 'QR code',
              value: null,
              onTap: () => showSheet<void>(
                context,
                (_) => SheetBody(
                  title: ['Pay $_first', ?_sum].join(' '),
                  children: [UpiCard(name: widget.name, upiId: id, amount: widget.amount, caption: 'Scan to pay')],
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _grid(List<PayApp> apps) => LayoutBuilder(
    builder: (context, box) {
      final line = largeText(context) ? 3 : 4, width = box.maxWidth / line - 0.01;
      final fits = _all || apps.length <= 2 * line;
      return Wrap(
        runSpacing: 12,
        children: [
          for (final app in fits ? apps : apps.take(2 * line - 1))
            _Spot(
              width: width,
              word: app.name,
              said: 'Pay with ${app.name}',
              onTap: () => _open(app),
              child: app.icon == null
                  ? LetterFace(app.name, size: 54)
                  : Image.memory(app.icon!, width: 54, height: 54, filterQuality: FilterQuality.medium),
            ),
          if (!fits)
            _Spot(
              width: width,
              word: 'More',
              said: '${apps.length - 2 * line + 1} more apps',
              onTap: () => setState(() => _all = true),
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(color: context.c.pick, shape: BoxShape.circle),
                child: const Icon(LucideIcons.chevronDown, size: 22),
              ),
            ),
        ],
      );
    },
  );
}

class _Spot extends StatelessWidget {
  const _Spot({required this.width, required this.word, required this.said, required this.onTap, required this.child});
  final double width;
  final String word, said;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Said(
    label: said,
    onTap: onTap,
    child: SizedBox(
      width: width,
      child: RingTap(
        onTap: onTap,
        circle: child,
        below: Padding(
          padding: const EdgeInsets.fromLTRB(3, 9, 3, 0),
          child: OneLine(word, style: Type.tiny.copyWith(color: context.c.ink)),
        ),
      ),
    ),
  );
}
