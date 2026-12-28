/// Your mobile number, and what it's for: friends who have it find you by it.
library;

import 'package:flutter/services.dart';

import '../app/state.dart';
import '../core/numbers.dart';
import '../core/upi.dart';
import '../data/models.dart';
import 'kit.dart';
import 'welcome.dart' show FrontPage;

/// Asks for it right after signing in, together with where to pay you.
class NumberPage extends ConsumerStatefulWidget {
  const NumberPage({super.key, this.next});

  /// Where to go afterwards.
  final String? next;

  @override
  ConsumerState<NumberPage> createState() => _NumberPageState();
}

class _NumberPageState extends ConsumerState<NumberPage> {
  final _number = TextEditingController(), _upi = TextEditingController();
  final _numberBox = FocusNode(), _upiBox = FocusNode();
  String? _numberWrong, _upiWrong;
  bool _filled = false;

  @override
  void dispose() {
    for (final c in [_number, _upi]) {
      c.dispose();
    }
    for (final f in [_numberBox, _upiBox]) {
      f.dispose();
    }
    super.dispose();
  }

  void _go() {
    ref.read(sessionProvider.notifier).asksNumber = false;
    if (widget.next == null && context.canPop()) return context.pop();
    context.go(widget.next ?? '/');
  }

  Future<void> _save() async {
    setState(() {
      _numberWrong = numberProblem(_number.text);
      _upiWrong = upiProblem(_upi.text);
    });
    if (_numberWrong != null) return _numberBox.requestFocus();
    if (_upiWrong != null) return _upiBox.requestFocus();
    await ref.read(ledgerProvider).editProfile(phone: _number.text, upiId: _upi.text, groups: ref.read(groupsProvider));
    if (mounted) _go();
  }

  Future<void> _later() async {
    await ref.read(ledgerProvider).editProfile(phoneLater: true);
    if (mounted) _go();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final profile = ref.watch(profileProvider).value;
    if (!_filled && profile != null) {
      _filled = true;
      if (_number.text.isEmpty && profile.phone != null) _number.text = shownNumber(profile.phone!);
      if (_upi.text.isEmpty) _upi.text = profile.upiId ?? '';
    }
    return FrontPage(
      children: [
        Semantics(
          header: true,
          child: Text(
            "What's your number?",
            style: Type.headline.copyWith(fontSize: context.wide ? 42 : 34, height: 1.12),
          ),
        ),
        const SizedBox(height: 10),
        Text('So friends can find you', style: Type.body.copyWith(color: c.muted)),
        const SizedBox(height: 24),
        AutofillGroup(
          child: Column(
            children: [
              NumberField(
                controller: _number,
                focusNode: _numberBox,
                // On a phone the keyboard would hide what this is about.
                autofocus: context.wide,
                error: _numberWrong,
                helper: "It isn't shown to anyone",
                onChanged: () => _numberWrong == null ? null : setState(() => _numberWrong = null),
                onSubmitted: _upiBox.requestFocus,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _upi,
                focusNode: _upiBox,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'UPI ID',
                  helperText: 'Optional, so friends can pay you',
                  errorText: _upiWrong,
                ),
                onChanged: (_) => _upiWrong == null ? null : setState(() => _upiWrong = null),
                onSubmitted: (_) => attempt(_save),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        BusyButton(label: 'Continue', onPressed: _save),
        const SizedBox(height: 6),
        TextButton(onPressed: () => attempt(_later), child: const Text('Not now')),
      ],
    );
  }
}

/// A box for a mobile number. India's code stands there already, until someone starts with
/// their own.
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.controller,
    this.label = 'Mobile number',
    this.focusNode,
    this.autofocus = false,
    this.error,
    this.helper,
    this.onChanged,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String label;
  final FocusNode? focusNode;
  final bool autofocus;
  final String? error, helper;
  final VoidCallback? onChanged, onSubmitted;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: TextInputType.phone,
      textInputAction: onSubmitted == null ? TextInputAction.done : TextInputAction.next,
      autofillHints: const [AutofillHints.telephoneNumber],
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d+\s().-]'))],
      decoration: InputDecoration(
        labelText: label,
        prefixText: controller.text.trimLeft().startsWith('+') ? null : '+91 ',
        helperText: helper,
        errorText: error,
        errorMaxLines: 2,
      ),
      onChanged: (_) => onChanged?.call(),
      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    ),
  );
}

/// Someone signed in with a number from your list. Only you can say whether it's them.
class KnockCard extends ConsumerWidget {
  const KnockCard(this.person, this.hello, {super.key});
  final Person person;
  final Hello hello;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = person.name.split(' ').first;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(hello.name, photoUrl: hello.photoUrl, size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Is this your $first?', style: Type.strong),
                    Text('${hello.name} joined with that number', style: Type.small.copyWith(color: context.c.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => attempt(() => ref.read(ledgerProvider).notThem(hello)),
                  child: Text('No', semanticsLabel: "No, that isn't $first"),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: beside.copyWith(minimumSize: const WidgetStatePropertyAll(Size(64, 46))),
                  onPressed: () => attempt(() async {
                    await ref
                        .read(ledgerProvider)
                        .connect(person, hello, groups: ref.read(groupsProvider), people: ref.read(peopleProvider));
                    toast('$first sees your shared bills now');
                  }),
                  child: Text('Yes', semanticsLabel: 'Yes, that is $first'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What finding each other by number has to say on Home: who joined, that someone added you,
/// or that your own number is missing.
class NumberNews extends ConsumerWidget {
  const NumberNews({super.key, this.most = 9, this.gap = 10});

  /// How many questions there is room for.
  final int most;

  /// Above each of them.
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final knocks = ref.watch(knocksProvider).take(most).toList();
    final waited = ref.watch(waitedForProvider);
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (person, hello) in knocks)
          Padding(
            padding: EdgeInsets.only(top: gap),
            child: KnockCard(person, hello, key: ValueKey(hello.uid)),
          ),
        if (waited > 0)
          Padding(
            padding: EdgeInsets.only(top: gap),
            child: Panel(
              child: RowTile(
                leading: const FacePair(),
                title: waited == 1 ? 'A friend has added you' : '$waited friends have added you',
                subtitle: "They'll say if it's you",
              ),
            ),
          )
        else if (ref.watch(wantsNumberProvider))
          Padding(
            padding: EdgeInsets.only(top: gap),
            child: Panel(
              child: RowTile(
                leading: IconBadge(LucideIcons.smartphone, background: c.sunken),
                title: 'Add your number',
                subtitle: 'So friends can find you',
                chevron: true,
                onTap: () => context.push('/number'),
              ),
            ),
          ),
      ],
    );
  }
}

/// Two wooden friends next to each other, one a little in front.
class FacePair extends StatelessWidget {
  const FacePair({super.key, this.size = 40, this.figures = const [9, 2], this.rim});
  final double size;
  final List<int> figures;

  /// The colour behind them.
  final Color? rim;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * 1.7,
    height: size,
    child: Stack(
      children: [
        for (final (i, figure) in figures.indexed)
          Positioned(
            left: i * size * 0.7,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: rim ?? context.c.surface, width: 2),
              ),
              child: Avatar('', figure: figure, size: size),
            ),
          ),
      ],
    ),
  );
}
