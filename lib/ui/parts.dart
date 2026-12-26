/// What the pages about money are made of: round buttons with one word, tabs with a
/// line under them, small options, and money that goes from one face to another.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../core/money.dart';
import 'kit.dart';

/// A round button with one word under it.
class RoundTool extends StatefulWidget {
  const RoundTool(this.icon, this.word, this.onTap, {super.key, this.on, this.said, this.fill});
  final IconData icon;
  final String word;
  final VoidCallback? onTap;

  /// Whether it's chosen, for one of several. Null for a button that does something.
  final bool? on;

  /// What it does, for a screen reader, when one word is too short for that.
  final String? said;

  /// Behind the sign. On a white tile it needs another colour than usual.
  final Color? fill;

  /// Wide enough for its word.
  static double widthOf(BuildContext context) => MediaQuery.textScalerOf(context).scale(62).clamp(72, 116);

  @override
  State<RoundTool> createState() => _RoundToolState();
}

class _RoundToolState extends State<RoundTool> {
  bool _near = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final RoundTool(:icon, :word, :onTap, :on, :said, :fill) = widget;
    final chosen = on ?? false;
    return Said(
      selected: on,
      inMutuallyExclusiveGroup: on != null,
      label: said ?? word,
      onTap: onTap,
      // The word counts too, not only the circle.
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _near = onTap != null),
        onExit: (_) => setState(() => _near = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: RoundTool.widthOf(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  animationDuration: Motion.of(context),
                  color: fill ?? c.surface,
                  shape: CircleBorder(
                    side: BorderSide(
                      // A darker circle would be as grey as the page.
                      color: c.ink.withValues(
                        alpha: chosen
                            ? 1
                            : _near
                            ? 0.3
                            : 0,
                      ),
                      width: 1.7,
                      strokeAlign: BorderSide.strokeAlignInside,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    hoverColor: Colors.transparent,
                    child: SizedBox.square(
                      dimension: 52,
                      child: Icon(icon, size: 21, color: chosen || on == null ? c.ink : c.muted),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                OneLine(
                  word,
                  style: Type.tiny.copyWith(
                    color: chosen || _near ? c.ink : c.muted,
                    fontWeight: chosen ? FontWeight.w600 : null,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Several of them next to each other. They move sideways when there are too many.
class RoundTools extends StatelessWidget {
  const RoundTools(this.tools, {super.key});
  final List<Widget> tools;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = RoundTool.widthOf(context);
      if (tools.length * width <= box.maxWidth + 24) {
        return Row(
          mainAxisAlignment: tools.length < 4 ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final t in tools) Flexible(child: t)],
        );
      }
      // Half of the next one shows, so it's clear that there are more.
      final each = box.maxWidth / ((box.maxWidth / width - 0.5).floorToDouble() + 0.5);
      return SideScroll(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final t in tools)
              SizedBox(
                width: each,
                child: Center(child: t),
              ),
          ],
        ),
      );
    },
  );
}

/// Tabs along the bottom edge of a tile, with a line that slides under the open one.
class UnderTabs<T> extends StatefulWidget {
  const UnderTabs({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  State<UnderTabs<T>> createState() => _UnderTabsState<T>();
}

class _UnderTabsState<T> extends State<UnderTabs<T>> {
  T? _near;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final UnderTabs(:options, :value, :onChanged) = widget;
    final at = options.indexWhere((o) => o.$1 == value);
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(48).clamp(48, 72),
      child: Stack(
        children: [
          Row(
            children: [
              for (final (v, word) in options)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: v == value,
                    inMutuallyExclusiveGroup: true,
                    child: InkWell(
                      onTap: () => onChanged(v),
                      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                      splashFactory: NoSplash.splashFactory,
                      onHover: (on) => setState(() => _near = on ? v : null),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: OneLine(
                            word,
                            style: (v == value ? Type.smallStrong : Type.small).copyWith(
                              color: v == value || v == _near ? c.ink : c.muted,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Positioned.fill(
            top: null,
            child: IgnorePointer(
              child: AnimatedAlign(
                duration: Motion.of(context),
                curve: Motion.curve,
                alignment: Alignment(options.length < 2 ? 0 : -1 + 2 * at / (options.length - 1), 1),
                child: FractionallySizedBox(
                  widthFactor: 1 / options.length,
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 2.5,
                      decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small option with a sign in front: `Paid today`, `Note`.
class OptionPill extends StatelessWidget {
  const OptionPill(this.icon, this.word, this.onTap, {super.key, this.set = false, this.said, this.onClear});
  final IconData icon;
  final String word;
  final VoidCallback onTap;

  /// Something was chosen here, so it's dark instead of grey.
  final bool set;
  final String? said;

  /// Takes the choice away again.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.surface,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 3, onClear == null ? 17 : 4, 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: set ? c.ink : c.muted),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      word,
                      semanticsLabel: said == null ? null : '$said, $word',
                      style: Type.smallStrong.copyWith(color: set ? c.ink : c.muted, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onClear != null)
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 16),
                      tooltip: 'Remove',
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: const Size(40, 40),
                        maximumSize: const Size(40, 40),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: onClear,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of two or three amounts to choose from, with what it is under it.
class AmountTile extends StatelessWidget {
  const AmountTile(this.amount, this.word, {super.key, required this.on, required this.onTap, this.said});
  final String amount, word;
  final bool on;
  final VoidCallback onTap;
  final String? said;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Said(
      selected: on,
      inMutuallyExclusiveGroup: true,
      label: said ?? '$amount $word',
      onTap: onTap,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(
            color: on ? c.ink : Colors.transparent,
            width: 1.8,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(amount, style: Type.amount.copyWith(color: c.ink)),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(word, style: Type.small.copyWith(color: c.muted)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---- money on its way --------------------------------------------------------

/// What the coin shows: money, money coming back, or that it's done.
enum CoinSign { money, back, done }

class Coin extends StatelessWidget {
  const Coin({super.key, this.sign = CoinSign.money, this.symbol = '₹', this.size = 38});
  final CoinSign sign;
  final String symbol;
  final double size;

  static const _brown = Color(0xFF54453A), _cream = Color(0xFFF5F1ED);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: _brown,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Color(0x4D281C12), blurRadius: 8, offset: Offset(0, 3))],
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _cream.withValues(alpha: 0.5), width: 1.2, strokeAlign: -3.4),
      ),
      child: switch (sign) {
        CoinSign.money => Padding(
          padding: EdgeInsets.all(size * 0.2),
          child: FittedBox(
            child: Text(
              symbol,
              style: Type.amount.copyWith(color: _cream, height: 1.1),
              textScaler: TextScaler.noScaling,
            ),
          ),
        ),
        CoinSign.back => Icon(LucideIcons.undo2, size: size * 0.47, color: _cream),
        CoinSign.done => Icon(LucideIcons.check, size: size * 0.5, color: _cream),
      },
    ),
  );
}

/// Someone at one end of a [MoneyPass].
class PassFace {
  const PassFace(this.name, {this.label, this.photoUrl, this.icon, this.onTap, this.said});

  /// Null while nobody is chosen.
  final String? name;

  /// Instead of a face, for the trip pool.
  final IconData? icon;

  /// `You`, or a first name.
  final String? label;
  final String? photoUrl;
  final VoidCallback? onTap;

  /// What tapping does, for a screen reader.
  final String? said;
}

/// Two people and the money between them. The coin lies with whoever has it, and
/// flies over when that changes. Small arrows show the way.
class MoneyPass extends StatefulWidget {
  const MoneyPass({
    super.key,
    required this.left,
    required this.right,
    required this.toRight,
    required this.child,
    bool? coinRight,
    this.sign = CoinSign.money,
    this.symbol = '₹',
  }) : coinRight = coinRight ?? toRight;

  final PassFace left, right;

  /// Which way the money goes.
  final bool toRight;

  /// Where the coin lies now. With whoever gets the money, unless it still has to
  /// be paid.
  final bool coinRight;

  /// The amount, and whatever belongs under it.
  final Widget child;
  final CoinSign sign;
  final String symbol;

  /// How long the coin is in the air.
  static const flight = Duration(milliseconds: 560);

  @override
  State<MoneyPass> createState() => _MoneyPassState();
}

class _MoneyPassState extends State<MoneyPass> with SingleTickerProviderStateMixin {
  late final _fly = AnimationController(
    vsync: this,
    duration: MoneyPass.flight + const Duration(milliseconds: 220),
    value: 1,
  );

  @override
  void didUpdateWidget(MoneyPass old) {
    super.didUpdateWidget(old);
    if (old.coinRight == widget.coinRight) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _fly.value = 1;
    } else {
      _fly.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  static const _top = 54.0, _coin = 38.0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Panel(
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: _fly,
          builder: (context, child) {
            // The first part is the flight, the rest is whoever catches it.
            final whole = _fly.duration!.inMilliseconds, air = MoneyPass.flight.inMilliseconds / whole;
            final t = Curves.easeInOutSine.transform((_fly.value / air).clamp(0, 1).toDouble());
            final caught = ((_fly.value - air + 0.06) / (1 - air)).clamp(0.0, 1.0);
            final x = widget.coinRight ? t : 1 - t;
            final nod = 4 * math.sin(math.pi * caught) * (_fly.isAnimating ? 1 : 0);
            final face = box.maxWidth < 330 ? 54.0 : 64.0;
            return Stack(
              children: [
                Positioned.fill(
                  bottom: null,
                  child: CustomPaint(size: Size(box.maxWidth, 62), painter: _Way(c.ink, widget.toRight, t)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, _top, 12, 15),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _person(widget.left, face, widget.coinRight ? 0 : nod),
                      // One after the other for the Tab key: the amount, then the word below.
                      Expanded(child: FocusTraversalGroup(child: child!)),
                      _person(widget.right, face, widget.coinRight ? nod : 0),
                    ],
                  ),
                ),
                Positioned(
                  left: 72 + (box.maxWidth - 144 - _coin) * x,
                  top: 27 - 100 * t * (1 - t),
                  child: IgnorePointer(
                    child: Transform.scale(
                      scaleX: math.cos(t * 2 * math.pi).abs().clamp(0.08, 1),
                      child: Coin(sign: widget.sign, symbol: widget.symbol),
                    ),
                  ),
                ),
              ],
            );
          },
          child: widget.child,
        ),
      ),
    );
  }

  Widget _person(PassFace p, double size, double nod) {
    final c = context.c;
    final face = p.name == null || p.icon != null
        ? Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: c.sunken, shape: BoxShape.circle),
            child: Icon(p.icon ?? LucideIcons.userPlus, size: 24, color: p.name == null ? c.muted : c.ink),
          )
        : Avatar(p.name!, photoUrl: p.photoUrl, size: size);
    final word = p.label ?? p.name ?? 'Who?';
    return Said(
      button: p.onTap != null,
      label: p.said ?? word,
      onTap: p.onTap,
      child: SizedBox(
        width: size + 20,
        child: RingTap(
          onTap: p.onTap,
          circle: Transform.translate(offset: Offset(0, nod), child: face),
          below: Padding(
            padding: const EdgeInsets.only(top: 7),
            child: OneLine(word, style: Type.strong.copyWith(color: p.name == null ? c.muted : c.ink)),
          ),
        ),
      ),
    );
  }
}

/// A round thing to tap, with its word below. A ring around it answers the pointer, and
/// stays when it's the one that's chosen.
class RingTap extends StatefulWidget {
  const RingTap({super.key, required this.onTap, required this.circle, required this.below, this.on = false});
  final VoidCallback? onTap;
  final Widget circle, below;
  final bool on;

  @override
  State<RingTap> createState() => _RingTapState();
}

class _RingTapState extends State<RingTap> {
  bool _near = false, _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ring = widget.on
        ? c.ink
        : _near
        ? c.faint.withValues(alpha: 0.55)
        : Colors.transparent;
    return InkResponse(
      onTap: widget.onTap,
      excludeFromSemantics: true,
      // The ring instead of a glow, which would lie behind the neighbours.
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      onHover: (v) => setState(() => _near = v),
      onHighlightChanged: (v) => setState(() => _down = v),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedScale(
            scale: _down ? 0.94 : 1,
            duration: Motion.of(context),
            curve: Motion.curve,
            child: AnimatedContainer(
              duration: Motion.of(context),
              foregroundDecoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ring, width: 1.8, strokeAlign: 4.6),
              ),
              child: widget.circle,
            ),
          ),
          widget.below,
        ],
      ),
    );
  }
}

/// The amount in the middle of a [MoneyPass], typed right there. A sum such as
/// `120+80` works too.
class PassAmount extends StatelessWidget {
  const PassAmount({
    super.key,
    required this.controller,
    required this.currency,
    required this.onChanged,
    this.onCurrency,
    this.focus,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String currency;
  final ValueChanged<String> onChanged;

  /// Null when the currency can't be changed.
  final ValueChanged<String>? onCurrency;
  final FocusNode? focus;
  final bool autofocus;

  /// What a sum comes to, in words, or null for a plain amount.
  static String? result(String text, String currency) => RegExp(r'\d\s*[+\-*/×÷]\s*\d').hasMatch(text)
      ? '= ${formatMoney(parseAmount(text, currency) ?? 0, currency)}'
      : null;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final style = Type.title.copyWith(fontSize: Type.wide ? 27 : 30, height: 1.1);
    final cur = Currency.of(currency);
    final change = onCurrency == null
        ? null
        : () async {
            final picked = await pickCurrency(context, currency);
            if (picked == null) return;
            controller.text = groupTyped(controller.text, picked);
            onCurrency!(picked);
          };
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Said(
            button: onCurrency != null,
            label: 'Currency: ${cur.name}',
            onTap: change,
            child: PressWords(
              onTap: change,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 2, 6),
                child: Text(cur.symbol, style: style.copyWith(color: c.muted)),
              ),
            ),
          ),
          IntrinsicWidth(
            child: Semantics(
              label: 'Amount',
              child: TextField(
                controller: controller,
                focusNode: focus,
                autofocus: autofocus,
                onChanged: onChanged,
                style: style.copyWith(color: c.ink),
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                inputFormatters: [amountInput, GroupedInput(currency)],
                onEditingComplete: afterTyping,
                decoration: InputDecoration(
                  hintText: '0',
                  hintStyle: style.copyWith(color: c.faint.withValues(alpha: 0.6)),
                  isCollapsed: true,
                  filled: false,
                  constraints: const BoxConstraints(minWidth: 26),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.fromLTRB(0, 6, 4, 6),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A word with the others behind it: `Lent`, and a tap shows all four.
class WordMenu<T> extends StatelessWidget {
  const WordMenu({super.key, required this.options, required this.value, required this.onChanged, required this.said});

  /// Each with its sign and its word.
  final List<(T, IconData, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// What is being chosen, for a screen reader.
  final String said;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final word = options.firstWhere((o) => o.$1 == value).$3;
    final style = Type.smallStrong.copyWith(color: c.ink, fontSize: 14.5);
    const wide = 196.0;
    // In the middle under the word: how wide that is decides where it starts.
    final words = TextPainter(
      text: TextSpan(text: word, style: style),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
    )..layout();
    final button = words.width + 46;
    words.dispose();
    return Theme(
      // On a pill that's grey already, the grey of rows wouldn't show.
      data: Theme.of(context).copyWith(hoverColor: c.ink.withValues(alpha: 0.06)),
      child: PopupMenuButton<T>(
        tooltip: said,
        position: PopupMenuPosition.under,
        offset: Offset((button - wide) / 2, 6),
        constraints: const BoxConstraints(minWidth: wide),
        borderRadius: BorderRadius.circular(20),
        onSelected: onChanged,
        itemBuilder: (context) => [
          for (final (v, icon, word) in options) MenuChoice(value: v, now: v == value, word: word, sign: icon),
        ],
        menuPadding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        // Drawn on the tile, so the light under the mouse isn't hidden behind it.
        child: Ink(
          decoration: BoxDecoration(color: c.sunken, borderRadius: BorderRadius.circular(20)),
          padding: const EdgeInsets.fromLTRB(15, 9, 10, 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: OneLine(word, style: style)),
              const SizedBox(width: 5),
              Icon(LucideIcons.chevronDown, size: 16, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// One thing to choose in a menu. The arrow keys go through them, starting with the one
/// it is now: browsers scroll with those keys unless somebody else takes them.
class MenuChoice<T> extends PopupMenuEntry<T> {
  const MenuChoice({super.key, required this.value, required this.now, required this.word, this.sign});
  final T value;
  final bool now;
  final String word;
  final IconData? sign;

  @override
  double get height => 48;

  @override
  bool represents(T? value) => value == this.value;

  @override
  State<MenuChoice<T>> createState() => _MenuChoiceState<T>();
}

class _MenuChoiceState<T> extends State<MenuChoice<T>> {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final MenuChoice(:value, :now, :word, :sign) = widget;
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
        SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
      },
      child: PopupMenuItem<T>(
        value: value,
        height: widget.height,
        child: Semantics(
          selected: now,
          child: _StartsHere(
            now,
            child: Row(
              children: [
                if (sign != null) ...[Icon(sign, size: 20, color: now ? c.ink : c.muted), const SizedBox(width: 12)],
                Expanded(child: Text(word, style: now ? Type.button : Type.body)),
                if (now) const Icon(LucideIcons.check, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gives the focus to the button it's in when that appears.
class _StartsHere extends StatefulWidget {
  const _StartsHere(this.on, {required this.child});
  final bool on;
  final Widget child;

  @override
  State<_StartsHere> createState() => _StartsHereState();
}

class _StartsHereState extends State<_StartsHere> {
  @override
  void initState() {
    super.initState();
    if (!widget.on) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Focus.maybeOf(context)?.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Six small arrows in an arc, darker towards whoever gets the money.
class _Way extends CustomPainter {
  const _Way(this.ink, this.right, this.shown);
  final Color ink;
  final bool right;

  /// They come back once the coin has flown past.
  final double shown;

  @override
  void paint(Canvas canvas, Size size) {
    if (!right) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final a = const Offset(82, 52), b = Offset(size.width / 2, -10), z = Offset(size.width - 82, 52);
    final head = Path()
      ..moveTo(-2.6, -4.4)
      ..lineTo(2.2, 0)
      ..lineTo(-2.6, 4.4);
    for (var i = 0; i < 6; i++) {
      final t = 0.13 + 0.12 * i;
      final at = a * ((1 - t) * (1 - t)) + b * (2 * t * (1 - t)) + z * (t * t);
      final way = (b - a) * (1 - t) + (z - b) * t;
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(way.direction)
        ..drawPath(
          head,
          Paint()
            ..color = ink.withValues(alpha: (0.28 + 0.12 * i) * ((shown - t) * 6 + 0.4).clamp(0, 1))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.3
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Way old) => old.ink != ink || old.right != right || old.shown != shown;
}
