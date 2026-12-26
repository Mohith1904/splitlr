import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/state.dart';
import '../core/dates.dart';
import '../core/figures.dart';
import '../core/ids.dart';
import '../core/loans.dart';
import '../core/money.dart';
import '../core/remind.dart';
import '../core/upi.dart';
import '../data/books.dart';
import '../data/models.dart';
import '../services/contacts.dart';
import '../services/page.dart';
import '../services/pay.dart';
import 'figures.dart';
import 'kit.dart';
import 'mark_paid.dart';
import 'parts.dart';
import 'pay_sheet.dart';
import 'people_picker.dart';
import 'settle.dart';

/// The lock next to whatever nobody else sees.
class OnlyYou extends StatelessWidget {
  const OnlyYou({super.key});

  @override
  Widget build(BuildContext context) {
    final own = context.c.own;
    return Semantics(
      label: 'Only you see this. Nobody is told',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(LucideIcons.lock, size: 15, color: own),
          Text('Only you', style: Type.small.copyWith(color: own)),
        ],
      ),
    );
  }
}

/// Someone's face with a small pencil on it: press it for another picture.
class FaceToChange extends ConsumerWidget {
  const FaceToChange(this.name, {super.key, this.size = 44, this.title});
  final String name;
  final double size;

  /// Of the page to choose from.
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    return Tooltip(
      message: 'Change picture',
      child: Semantics(
        button: true,
        label: 'Change picture',
        child: PressPicture(
          onTap: () => chooseFigure(context, ref, name, title: title),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Avatar(name, size: size),
              Positioned(
                right: -4,
                bottom: -2,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: c.sunken,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.surface, width: 2),
                  ),
                  child: Icon(LucideIcons.pencil, size: 10, color: c.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Name, phone and UPI ID of someone in your own list.
Future<void> editPersonSheet(BuildContext context, Person p) => showSheet<void>(context, (_) => _PersonSheet(p));

class _PersonSheet extends ConsumerStatefulWidget {
  const _PersonSheet(this.person);
  final Person person;

  @override
  ConsumerState<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends ConsumerState<_PersonSheet> {
  late final _name = TextEditingController(text: widget.person.name);
  late final _phone = TextEditingController(text: widget.person.phone);
  late final _upi = TextEditingController(text: widget.person.upiId);
  String? _nameError, _upiError;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _upi.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Enter a name' : null;
      _upiError = upiProblem(_upi.text);
    });
    if (_nameError != null || _upiError != null) return;
    final ledger = ref.read(ledgerProvider);
    final figures = ref.read(figuresProvider);
    await ledger.editPerson(widget.person, name: _name.text, phone: _phone.text, upiId: _upi.text);
    if (figureKey(_name.text) != figureKey(widget.person.name)) {
      // Their picture goes by name, so it moves to the new one.
      await ledger.setFigures({...figures, figureKey(_name.text): figureFor(widget.person.name, figures)});
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    title: 'Contact details',
    footer: BusyButton(label: 'Save', onPressed: _save),
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [FaceToChange(widget.person.name, size: 64), const OnlyYou()],
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: 'Name', errorText: _nameError),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          labelText: 'Mobile number',
          suffixIcon: !canPickContacts
              ? null
              : ContactsButton(() async {
                  final number = (await pickContacts()).firstOrNull?.phone;
                  if (number != null && mounted) _phone.text = number;
                }),
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _upi,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(labelText: 'UPI ID', errorText: _upiError),
      ),
      if (widget.person.uid != null) ...[
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(LucideIcons.userCheck, size: 18, color: context.c.muted),
            const SizedBox(width: 10),
            Expanded(child: Text('On Splitlr', style: Type.body)),
            TextButton(onPressed: _disconnect, child: const Text('Disconnect')),
          ],
        ),
      ],
    ],
  );

  /// For when it was someone else after all.
  Future<void> _disconnect() async {
    final first = widget.person.name.split(' ').first;
    if (!await confirm(
      context,
      title: 'Disconnect $first?',
      text: 'They stop seeing what you share. Your bills stay as they are.',
      action: 'Disconnect',
      danger: true,
    )) {
      return;
    }
    attempt(() async {
      await ref.read(ledgerProvider).disconnect(widget.person, ref.read(groupsProvider));
      if (mounted) Navigator.pop(context);
      toast("$first doesn't see your bills any more");
    });
  }
}

/// A ready-written message for you to edit. Nothing is sent unless you do it.
Future<void> remindSheet(BuildContext context, WidgetRef ref, PrivateBook book) {
  final owed = {
    for (final e in book.balances.entries)
      if (e.value > 0) e.key: e.value,
  };
  final entry = owed.entries.first;
  final open = [
    for (final cur in owed.keys)
      for (final o in book.byCurrency[cur]!.open)
        if (o.event.kind == LoanKind.lent) o,
  ];
  final only = open.length == 1 ? book.loans.where((l) => l.id == open.single.event.id).firstOrNull : null;
  return messageSheet(
    context,
    phone: book.person.phone,
    text: reminderText(
      name: book.person.name,
      amount: entry.value,
      currency: entry.key,
      also: {...owed}..remove(entry.key),
      reason: only?.note,
      since: only?.date,
      upiId: ref.read(profileProvider).value?.upiId,
    ),
  );
}

Future<void> messageSheet(
  BuildContext context, {
  required String text,
  String? phone,
  String title = 'Reminder',

  /// Shows the same as a code to scan.
  VoidCallback? onCode,
}) => showSheet<void>(context, (_) => _MessageSheet(title: title, text: text, phone: phone, onCode: onCode));

class _MessageSheet extends StatefulWidget {
  const _MessageSheet({required this.title, required this.text, this.phone, this.onCode});
  final String title, text;
  final String? phone;
  final VoidCallback? onCode;

  @override
  State<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends State<_MessageSheet> {
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    title: widget.title,
    children: [
      Text('Not sent yet', style: Type.small.copyWith(color: context.c.muted)),
      const SizedBox(height: 12),
      Semantics(
        label: 'Message',
        child: TextField(controller: _text, minLines: 4, maxLines: 8, textCapitalization: TextCapitalization.sentences),
      ),
      const SizedBox(height: 14),
      BusyButton(
        label: 'Open WhatsApp',
        icon: LucideIcons.messageCircle,
        onPressed: () async {
          var ok = false;
          try {
            ok = await launchUrl(whatsAppLink(_text.text, phone: widget.phone), mode: LaunchMode.externalApplication);
          } on PlatformException {
            // No app on this phone opens the link.
          }
          if (!ok) toast("Couldn't open WhatsApp. Try ${canShare ? 'Share' : 'Copy'} instead.");
        },
      ),
      const SizedBox(height: 10),
      if (widget.onCode case final show?)
        // Three words don't fit next to each other in buttons.
        RoundTools([
          if (canShare) RoundTool(LucideIcons.share2, 'Share', _share, fill: context.c.sunken),
          RoundTool(LucideIcons.copy, 'Copy', _copy, fill: context.c.sunken),
          RoundTool(LucideIcons.qrCode, 'QR code', () {
            Navigator.pop(context);
            show();
          }, fill: context.c.sunken),
        ])
      else
        Row(
          children: [
            if (canShare) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _share,
                  icon: const Icon(LucideIcons.share2, size: 18),
                  label: const Text('Share'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _copy,
                icon: const Icon(LucideIcons.copy, size: 18),
                label: const Text('Copy'),
              ),
            ),
          ],
        ),
    ],
  );

  void _share() => attempt(() => SharePlus.instance.share(ShareParams(text: _text.text)));

  void _copy() {
    Clipboard.setData(ClipboardData(text: _text.text));
    toast('Message copied');
  }
}

/// Asks for your own UPI ID if it isn't saved yet. Null if you back out.
Future<String?> needMyUpi(BuildContext context, WidgetRef ref) async {
  final saved = ref.read(profileProvider).value?.upiId;
  if (saved != null) return saved;
  final id = await askText(
    context,
    title: 'Your UPI ID',
    helper: 'Friends in your groups can see it',
    action: 'Save',
    keyboard: TextInputType.emailAddress,
    caps: TextCapitalization.none,
    check: upiProblem,
  );
  if (id == null || id.isEmpty) return null;
  await ref.read(ledgerProvider).editProfile(upiId: id, groups: ref.read(groupsProvider));
  return id;
}

Future<void> myUpiSheet(BuildContext context, WidgetRef ref, {int amount = 0}) async {
  final id = await needMyUpi(context, ref);
  if (id == null || !context.mounted) return;
  final name = ref.read(profileProvider).value?.name ?? ref.read(meProvider).name;
  await showSheet<void>(
    context,
    (_) => SheetBody(
      title: ['Pay me', if (amount > 0) formatMoney(amount, 'INR')].join(' '),
      children: [UpiCard(name: name, upiId: id, amount: amount > 0 ? amount : 0, caption: 'Scan to pay')],
    ),
  );
}

/// Pays back what only you know of, in paise.
Future<void> payPerson(BuildContext context, WidgetRef ref, PrivateBook book, {required int amount}) async {
  var p = book.person;
  if (p.upiId == null && !(hasPayApps && upiNumber(p.phone) != null)) {
    await editPersonSheet(context, p);
    if (!context.mounted) return;
    p = ref.read(personProvider(p.id)) ?? p;
    if (p.upiId == null && !(hasPayApps && upiNumber(p.phone) != null)) return;
  }
  final paid = await paySheet(context, name: p.name, upiId: p.upiId, phone: p.phone, amount: amount);
  if (!paid || !context.mounted) return;
  final loan = Loan(
    id: newId(),
    personId: p.id,
    kind: LoanKind.paidBack,
    amount: amount,
    currency: 'INR',
    date: today(),
  );
  final page = Overlay.of(context, rootOverlay: true);
  final settles = whatSettles(ProviderScope.containerOf(context, listen: false), const [], notes: [loan]);
  final ledger = ref.read(ledgerProvider), said = 'Paid ${p.name.split(' ').first} ${formatMoney(amount, 'INR')}';
  attempt(() async {
    await ledger.saveLoan(loan);
    toast(
      settles == null ? said : '$said. $settles',
      action: 'Undo',
      onAction: () => attempt(() => ledger.setLoanDeleted(loan, true)),
      done: true,
    );
    if (settles != null) celebrate(page, landing: toastRect);
  });
}

Future<void> writeOff(BuildContext context, WidgetRef ref, Person p, int balance, String currency) async {
  final money = formatMoney(balance.abs(), currency);
  final first = p.name.split(' ').first;
  final ok = await confirm(
    context,
    title: 'Write off $money?',
    text: balance > 0 ? "$first won't owe you this any more" : "You won't owe $first this any more",
    action: 'Write off',
  );
  if (!ok) return;
  final ledger = ref.read(ledgerProvider);
  final loan = Loan(
    id: newId(),
    personId: p.id,
    kind: LoanKind.forgiven,
    side: balance.sign,
    amount: balance.abs(),
    currency: currency,
    date: today(),
  );
  attempt(() async {
    await ledger.saveLoan(loan);
    toast('$money written off', action: 'Undo', onAction: () => attempt(() => ledger.setLoanDeleted(loan, true)));
  });
}

/// The one step that makes a private debt visible, so it spells that out.
Future<void> moveToShared(
  BuildContext context,
  WidgetRef ref,
  Person p,
  int balance,
  String currency,
  String? reason,
) async {
  final uid = ref.read(meProvider).uid;
  final all = ref.read(recentGroupsProvider);
  final ledger = ref.read(ledgerProvider);
  final direct = ledger.existingDirect(p, all);
  final shared = all
      .where((g) => !g.isDirect && g.active.any((m) => m.contactFor(uid) == p.id || (p.uid != null && m.uid == p.uid)))
      .toList();
  final where = shared.isEmpty
      ? ''
      : await pickOne<String>(
          context,
          title: 'Where to?',
          options: [('', p.name), for (final g in shared) (g.id, g.name)],
          leading: (id) => IconBadge(id.isEmpty ? LucideIcons.user : LucideIcons.usersRound, size: 36),
        );
  if (where == null || !context.mounted) return;

  final target = where.isEmpty ? direct : shared.firstWhere((g) => g.id == where);
  final who = target == null || target.active.length < 3 ? p.name.split(' ').first : target.name;
  final ok = await confirm(
    context,
    title: 'Show ${formatMoney(balance.abs(), currency)} to $who?',
    text: 'Only the sum. Your history stays private.',
    action: 'Show it',
  );
  if (!ok) return;
  attempt(() async {
    final group = await ledger.withFriendIn(p, target ?? await ledger.loadGroup(await ledger.directWith(p, all)));
    final rate = group.currency == currency ? 1.0 : await ref.read(ratesProvider).rate(currency, group.currency);
    if (rate == null) {
      toast('Go online to get the exchange rate');
      return;
    }
    await ledger.shareLoan(person: p, group: group, balance: balance, currency: currency, rate: rate, note: reason);
    toast('Moved to shared bills');
  });
}
