/// Small building blocks shared by every screen.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/state.dart' show figuresProvider, typedFiguresProvider;
import '../core/categories.dart';
import '../core/dates.dart';
import '../core/figures.dart';
import '../core/money.dart';
import '../core/problem.dart';
import '../services/letter_picture.dart';
import 'art.dart';
import 'cut.dart';
import 'highlight.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';
import 'touches.dart';

export 'package:flutter_riverpod/flutter_riverpod.dart';
export 'package:go_router/go_router.dart';
export 'package:material_ui/material_ui.dart';

export '../services/letter_picture.dart' show hasPhoto;
export 'art.dart';
export 'cut.dart';
export 'highlight.dart';
export 'icons.dart';
export 'motion.dart';
export 'theme.dart';
export 'touches.dart';

// ---- layout ----------------------------------------------------------------

/// A page with a back button, a title and centred content.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
    this.bottom,
    this.problem,
    this.tries = 0,
    this.titleWidget,
    this.width = 640,
    this.fallback = '/',
    this.close = false,
    this.floating,
    this.onBack,
  });

  final String title;
  final Widget? titleWidget;
  final List<Widget> children;
  final List<Widget> actions;

  /// Pinned below the content, for the main button.
  final Widget? bottom;

  /// Why the main button didn't work. Stays above it until that's put right.
  final String? problem;

  /// How often it was pressed in vain. The reason shakes its head each time.
  final int tries;
  final double width;

  /// Where back goes when the page was opened from a link.
  final String fallback;
  final bool close;
  final Widget? floating;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => _ClearsToast(
    form: bottom != null,
    child: Scaffold(
      appBar: PageBar(
        width: width,
        leading: BackLink(fallback: fallback, close: close, onTap: onBack),
        title: titleWidget ?? Text(title),
        actions: actions,
      ),
      floatingActionButton: floating,
      body: PageList(width: width, children: children),
      // In this slot, messages appear above the button and not on top of it. The
      // slot ignores the keyboard, so the padding lifts the button over it.
      bottomNavigationBar: bottom == null
          ? null
          : Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    // As wide as the page above it, plus the margins.
                    constraints: BoxConstraints(maxWidth: width + 32),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (problem != null)
                            Semantics(
                              liveRegion: true,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                                child: Shake(
                                  turn: tries,
                                  child: Text(problem!, style: Type.smallStrong.copyWith(color: context.c.orange)),
                                ),
                              ),
                            ),
                          bottom!,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    ),
  );
}

/// The top of a page, in line with what's below it.
class PageBar extends StatelessWidget implements PreferredSizeWidget {
  const PageBar({
    super.key,
    required this.title,
    this.leading,
    this.actions = const [],
    this.width = 640,
    this.style,
    this.height = 64,
  });

  final Widget title;
  final Widget? leading;
  final List<Widget> actions;
  final double width;
  final TextStyle? style;
  final double height;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) => Material(
    color: context.c.canvas,
    child: SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = math.max(16.0, (box.maxWidth - width) / 2);
          return Padding(
            // Icons have room of their own, so they line up by what you see.
            padding: EdgeInsets.fromLTRB(
              leading == null ? side + 6 : side - 10,
              0,
              actions.isEmpty ? side : side - 8,
              0,
            ),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 6)],
                Expanded(
                  child: Semantics(
                    namesRoute: true,
                    header: true,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.34,
                      child: DefaultTextStyle(
                        style: (style ?? Type.heading).copyWith(color: context.c.ink),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        child: title,
                      ),
                    ),
                  ),
                ),
                ...actions,
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Takes away the last message when a form opens. It was about the page before.
class _ClearsToast extends StatefulWidget {
  const _ClearsToast({required this.form, required this.child});

  /// Whether the page has a main button from the start. One that turns up later, such as on
  /// a friend's page with the first bill, comes with a message of its own.
  final bool form;
  final Widget child;

  @override
  State<_ClearsToast> createState() => _ClearsToastState();
}

class _ClearsToastState extends State<_ClearsToast> {
  @override
  void initState() {
    super.initState();
    // What was said on the way here belongs to this page.
    if (!widget.form || _justSaid) return;
    // Not during the build itself: this makes another widget rebuild.
    WidgetsBinding.instance.addPostFrameCallback((_) => messengerKey.currentState?.hideCurrentSnackBar());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A scrolling list held to a readable width.
class PageList extends StatelessWidget {
  const PageList({super.key, required this.children, this.width = 640, this.controller, this.bottomGap = 32});

  final List<Widget> children;
  final double width;
  final ScrollController? controller;
  final double bottomGap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = math.max(16.0, (box.maxWidth - width) / 2);
      return ListView(
        controller: controller,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(side, 4, side, bottomGap + MediaQuery.paddingOf(context).bottom),
        children: children,
      );
    },
  );
}

class BackLink extends StatelessWidget {
  const BackLink({super.key, this.fallback = '/', this.close = false, this.onTap});
  final String fallback;
  final bool close;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(close ? LucideIcons.x : LucideIcons.arrowLeft),
    tooltip: close ? 'Close' : 'Back',
    onPressed: onTap ?? () => goBack(context, fallback),
  );
}

/// A white round button that sits on a photo.
class RoundButton extends StatelessWidget {
  const RoundButton(this.icon, this.label, this.onTap, {super.key});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: Color(0x33141213), blurRadius: 14, offset: Offset(0, 4))],
    ),
    child: IconButton(
      style: IconButton.styleFrom(
        backgroundColor: context.c.surface,
        foregroundColor: context.c.ink,
        minimumSize: const Size(46, 46),
        maximumSize: const Size(46, 46),
      ),
      icon: Icon(icon, size: 21),
      tooltip: label,
      onPressed: onTap,
    ),
  );
}

void goBack(BuildContext context, [String fallback = '/']) => context.canPop() ? context.pop() : context.go(fallback);

/// A white tile. Rows inside are separated by fine lines.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = EdgeInsets.zero, this.color, this.edge});

  Panel.rows(List<Widget> rows, {super.key, this.color, this.edge})
    : padding = const EdgeInsets.symmetric(vertical: 5),
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Without this, screen readers can take a row for the whole panel.
          // With its key, a row stays what it is when one above it comes or goes.
          for (final (i, r) in rows.indexed)
            Semantics(
              key: r.key == null ? null : ValueKey(r.key),
              container: true,
              child: RowReach(
                EdgeInsets.only(top: i == 0 ? 5 : 0, bottom: i == rows.length - 1 ? 5 : 0),
                child: r,
              ),
            ),
        ],
      );

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? edge;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: color ?? c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(corner),
        side: edge == null ? BorderSide.none : BorderSide(color: edge!),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.top = 26});
  final String text;
  final Widget? trailing;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(14, top, trailing == null ? 14 : 2, trailing == null ? 10 : 2),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: Type.strong.copyWith(color: context.c.ink)),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Shown when a list has nothing in it, with the next thing to do.
class EmptyNote extends StatelessWidget {
  const EmptyNote({super.key, this.pictures = const [], required this.title, this.text, this.action});

  /// One of the bill pictures or a few, the first of them in the middle.
  final List<String> pictures;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pictures.isNotEmpty) ...[Bouquet(pictures), const SizedBox(height: 16)],
        Text(title, style: Type.heading),
        if (text case final t?) ...[
          const SizedBox(height: 6),
          Text(t, style: Type.body.copyWith(color: context.c.muted)),
        ],
        if (action != null) ...[const SizedBox(height: 18), action!],
      ],
    ),
  );
}

/// Up to three pictures held together, the first one in the middle and in front. They come
/// up one after the other.
class Bouquet extends StatelessWidget {
  const Bouquet(this.pictures, {super.key});
  final List<String> pictures;

  static const _size = 60.0;

  @override
  Widget build(BuildContext context) {
    const places = [
      (x: 0.0, turn: 0.0, small: 1.0),
      (x: -0.84, turn: -0.2, small: 0.84),
      (x: 0.84, turn: 0.2, small: 0.84),
    ];
    final still = MediaQuery.disableAnimationsOf(context), sides = pictures.length > 1;
    return ExcludeSemantics(
      child: SizedBox(
        width: _size * (sides ? 2.56 : 1),
        height: _size * (sides ? 1.16 : 1),
        child: TweenAnimationBuilder(
          tween: Tween(begin: still ? 1.0 : 0.0, end: 1.0),
          duration: const Duration(milliseconds: 620),
          builder: (_, t, _) => Stack(
            alignment: Alignment.bottomCenter,
            children: [
              for (final (i, picture) in pictures.indexed.toList().reversed)
                Transform.translate(
                  offset: Offset(places[i].x * _size, i == 0 && sides ? -_size * 0.14 : 0),
                  child: Transform.rotate(
                    angle: places[i].turn,
                    child: Transform.scale(
                      alignment: Alignment.bottomCenter,
                      scale: places[i].small * Curves.easeOutBack.transform(((t - i * 0.18) / 0.64).clamp(0, 1)),
                      child: BillPic.of(picture, size: _size),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of information or advice.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.icon = LucideIcons.info, this.tone, this.soft, this.action});

  Notice.private(BuildContext context, this.text, {super.key, this.action})
    : icon = LucideIcons.lock,
      tone = context.c.own,
      soft = context.c.ownSoft;

  final String text;
  final IconData icon;
  final Color? tone;
  final Color? soft;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(color: soft ?? c.sunken, borderRadius: BorderRadius.circular(smallCorner)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 19, color: tone ?? c.muted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: Type.small.copyWith(color: c.ink)),
                ?action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---- rows ------------------------------------------------------------------

class RowTile extends StatefulWidget {
  const RowTile({
    super.key,
    required this.title,
    this.said,
    this.subtitle,
    this.subtitleSaid,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.chevron = false,
    this.subtitleColor,
    this.titleStyle,
    this.dense = false,
  });

  final String title;

  /// The title for a screen reader, when it has signs in it.
  final String? said;
  final String? subtitle;
  final String? subtitleSaid;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool chevron;
  final Color? subtitleColor;
  final TextStyle? titleStyle;
  final bool dense;

  @override
  State<RowTile> createState() => _RowTileState();
}

class _RowTileState extends State<RowTile> {
  bool _near = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final RowTile(:title, :subtitle, :leading, :trailing, :chevron, :subtitleColor, :titleStyle, :dense) = widget;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          semanticsLabel: widget.said,
          style: titleStyle ?? Type.strong,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (subtitle != null && subtitle.isNotEmpty)
          _Together(
            subtitle,
            said: widget.subtitleSaid,
            style: Type.small.copyWith(color: subtitleColor ?? c.muted),
          ),
      ],
    );
    // With large text an amount goes under the name when both don't fit.
    final drop = trailing != null && trailing is! Icon && largeText(context);
    return RowInk(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onHover: chevron ? (on) => setState(() => _near = on) : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: dense ? 54 : 68),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          child: Row(
            children: [
              if (leading != null) ...[leading, const SizedBox(width: 14)],
              Expanded(
                child: drop
                    ? OverflowBar(alignment: MainAxisAlignment.spaceBetween, spacing: 12, children: [words, trailing])
                    : words,
              ),
              if (trailing != null && !drop) ...[const SizedBox(width: 12), trailing],
              if (chevron) ...[const SizedBox(width: 6), OpeningArrow(open: _near, color: c.faint)],
            ],
          ),
        ),
      ),
    );
  }
}

/// Stands between two words that belong on one line, such as a name and an amount.
const together = '\uE000';

/// Two lines at most, three on a very narrow screen. Words with [together] between them stay on one line if they fit there.
/// Without a check they'd be broken in the middle of a number instead.
class _Together extends StatelessWidget {
  const _Together(this.text, {required this.style, this.said});
  final String text;
  final TextStyle style;
  final String? said;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 350;
    Text show(String text) =>
        Text(text, semanticsLabel: said, style: style, maxLines: narrow ? 3 : 2, overflow: TextOverflow.ellipsis);
    if (!text.contains(together)) return show(text);
    final kept = text.replaceAll(together, '\u00A0');
    return LayoutBuilder(
      builder: (context, box) {
        final fits = kept.split(' ').every((part) {
          final p = TextPainter(
            text: TextSpan(text: part, style: style),
            textScaler: MediaQuery.textScalerOf(context),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          final width = p.width;
          p.dispose();
          return width <= box.maxWidth;
        });
        return show(fits ? kept : text.replaceAll(together, ' '));
      },
    );
  }
}

/// A title or an amount that stays on one line, getting smaller if it has to.
class OneLine extends StatelessWidget {
  const OneLine(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(text, style: style, maxLines: 1, softWrap: false),
  );
}

/// Whether text is set so large that things side by side should be stacked.
bool largeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(16) > 19;

/// What someone is owed or owes, told by its colour alone: green comes to you,
/// rust is yours to pay. The words are still there for a screen reader.
class Owed extends StatelessWidget {
  const Owed(
    this.amount,
    this.currency, {
    super.key,
    this.positive = 'owes you',
    this.negative = 'you owe',
    this.zero = 'settled',
    this.color,
  });

  final int amount;
  final String currency;
  final String positive, negative, zero;
  final Color? color;

  @override
  Widget build(BuildContext context) => amount == 0
      ? Icon(LucideIcons.check, size: 18, color: context.c.faint, semanticLabel: zero)
      : ToldAmount(
          amount > 0 ? positive : negative,
          formatMoney(amount.abs(), currency),
          color: color ?? context.c.forAmount(amount),
        );
}

/// An amount whose meaning is in its colour or its place. [words] say it aloud.
class ToldAmount extends StatelessWidget {
  const ToldAmount(this.words, this.amount, {super.key, this.color});
  final String words, amount;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    amount,
    semanticsLabel: '$words $amount',
    style: Type.amount.copyWith(color: color),
  );
}

/// Nothing to pay and nothing to get: a small tick and two quiet words. Big letters are
/// for amounts, and here there is none.
class SettledWords extends StatelessWidget {
  const SettledWords([this.words = 'All settled', Key? key]) : said = null, super(key: key);
  const SettledWords.said(this.words, {required this.said, super.key});
  final String words;

  /// In full for a screen reader.
  final String? said;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(LucideIcons.check, size: 18, color: context.c.jade),
      const SizedBox(width: 7),
      Flexible(
        child: Text(
          words,
          semanticsLabel: said,
          style: Type.strong.copyWith(color: context.c.muted),
        ),
      ),
    ],
  );
}

/// Several currencies stacked, for people you share trips abroad with.
class OwedAll extends StatelessWidget {
  const OwedAll(this.amounts, {super.key, this.color, this.positive = 'owes you', this.zero = 'settled'});
  final Map<String, int> amounts;
  final Color? color;
  final String positive, zero;

  @override
  Widget build(BuildContext context) => amounts.isEmpty
      ? Icon(LucideIcons.check, size: 18, color: context.c.faint, semanticLabel: zero)
      : Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: largeText(context) ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [for (final e in amounts.entries) Owed(e.value, e.key, color: color, positive: positive)],
        );
}

/// Around new names in a form. Each has the face it will keep already, and no two the same.
class NewFaces extends InheritedWidget {
  const NewFaces({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<NewFaces>() != null;

  @override
  bool updateShouldNotify(NewFaces old) => false;
}

/// Someone's photo, or the wooden figure that stands for them.
class Avatar extends ConsumerWidget {
  const Avatar(this.name, {super.key, this.photoUrl, this.size = 44, this.ghost = false, this.figure});

  final String name;
  final String? photoUrl;
  final double size;

  /// Paler, for someone who hasn't joined yet.
  final bool ghost;

  /// Shows this one instead of theirs.
  final int? figure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typed = NewFaces.of(context) ? ref.watch(typedFiguresProvider) : null;
    final number =
        figure ??
        ref.watch(
          figuresProvider.select((all) => typed == null ? figureFor(name, all) : figureTyped(name, all, typed)),
        );
    final wooden = Image.asset(
      'assets/art/people/$number.webp',
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      opacity: ghost ? const AlwaysStoppedAnimation(0.6) : null,
    );
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: context.c.stage, shape: BoxShape.circle),
        child: photoUrl == null || figure != null
            ? wooden
            : switch (ref.watch(isPhotoProvider(photoUrl!))) {
                AsyncValue(value: true) => Image.network(
                  photoUrl!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => wooden,
                ),
                AsyncValue(hasValue: true) || AsyncValue(hasError: true) => wooden,
                // The empty circle, so nobody turns up with a face that's gone a moment later.
                _ => null,
              },
      ),
    );
  }
}

/// A round badge with an icon, for things without a picture.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.size = 44, this.color, this.background});
  final IconData icon;
  final double size;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: background ?? context.c.sunken, shape: BoxShape.circle),
    child: Icon(icon, size: size * 0.46, color: color ?? context.c.ink),
  );
}

/// The day of something in a list. Under a heading with the month the number is
/// enough, other lists need the [month] too.
class DayMark extends StatelessWidget {
  const DayMark(this.date, {super.key, this.month = false});
  final DateTime date;
  final bool month;

  @override
  Widget build(BuildContext context) {
    final style = Type.small.copyWith(color: context.c.muted, height: 1.15);
    return Semantics(
      label: '${date.day} ${monthNames[date.month - 1]}',
      excludeSemantics: true,
      child: SizedBox(
        width: month ? 34 : 24,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${date.day}', style: style.copyWith(fontSize: 16)),
              if (month) Text(months[date.month - 1], style: style.copyWith(fontSize: Type.tiny.fontSize)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The rows few people need, folded away at the end of a panel. One that is set
/// stays in sight, folded or not, so nothing works in secret.
class MoreRows extends StatefulWidget {
  const MoreRows({super.key, required this.rows, required this.hint});

  /// Each with whether it is set.
  final List<(bool, Widget)> rows;

  /// What's in there, in a small line below: `Interest, photo`.
  final String hint;

  @override
  State<MoreRows> createState() => _MoreRowsState();
}

class _MoreRowsState extends State<MoreRows> {
  bool _open = false;

  /// Stays once it was there: a heading that vanishes when it's pressed would be odd.
  bool _fold = false;

  /// Rows with a key that were in sight because they were set. They stay there when
  /// they're turned off.
  final _seen = <Key>{};

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    for (final (on, row) in widget.rows) {
      if (row.key case final key? when on) _seen.add(key);
    }
    bool out((bool, Widget) r) => r.$1 || _seen.contains(r.$2.key);
    // Folding a single one away would take as much room as showing it.
    final fold = _fold |= widget.rows.where((r) => !out(r)).length > 1;
    // The last one in sight is at the end of the tile, if any of them is.
    final reach = RowReach.of(context), last = widget.rows.lastIndexWhere((r) => out(r) || _open || !fold);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fold)
          Semantics(
            expanded: _open,
            child: RowInk(
              reach: reach.copyWith(bottom: last < 0 ? null : 0),
              onTap: () => setState(() => _open = !_open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  child: Row(
                    children: [
                      Icon(LucideIcons.slidersHorizontal, size: 20, color: c.muted),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('More options', style: Type.body.copyWith(color: c.ink)),
                            // Once it's open, the rows say it themselves.
                            AnimatedSize(
                              duration: Motion.of(context),
                              curve: Motion.curve,
                              alignment: Alignment.topLeft,
                              child: _open
                                  ? const SizedBox(width: double.infinity)
                                  : Text(widget.hint, style: Type.small.copyWith(color: c.muted)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: Motion.of(context),
                        curve: Motion.curve,
                        child: Icon(LucideIcons.chevronDown, size: 18, color: c.faint),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        for (final (i, r) in widget.rows.indexed)
          AnimatedSize(
            duration: Motion.of(context),
            curve: Motion.curve,
            alignment: Alignment.topCenter,
            child: out(r) || _open || !fold
                ? RowReach(
                    reach.copyWith(top: fold || i > 0 ? 0 : null, bottom: i == last ? null : 0),
                    child: r.$2,
                  )
                : const SizedBox(width: double.infinity),
          ),
      ],
    );
  }
}

// ---- asking for things -----------------------------------------------------

/// When something opened over a page closes, the box that was being typed in gets
/// the keyboard back. That helps while it's still empty. Once it's filled in, the
/// keyboard would only cover what comes next, so it stays away.
Future<T?> _over<T>(Future<T?> Function() open) async {
  final box = FocusManager.instance.primaryFocus;
  final typed = box?.context?.findAncestorWidgetOfExactType<EditableText>()?.controller.text ?? '';
  final answer = await open();
  if (typed.isNotEmpty && box!.context != null) {
    // Focus it and let go at once, or the page would hand it the focus again.
    box
      ..requestFocus()
      ..unfocus();
  }
  return answer;
}

/// A card that floats up from the bottom on phones, a dialog on wide screens.
Future<T?> showSheet<T>(BuildContext context, Widget Function(BuildContext) builder, {double width = 480}) {
  final typed = context.getInheritedWidgetOfExactType<NewFaces>() != null;
  Widget sheet(BuildContext ctx) => typed ? NewFaces(child: Builder(builder: builder)) : builder(ctx);
  return _over(() => _showSheet(context, sheet, width));
}

Future<T?> _showSheet<T>(BuildContext context, Widget Function(BuildContext) builder, double width) {
  if (context.wide) {
    return grow<T>(
      context,
      (ctx) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width, maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
          child: OnTile(child: Builder(builder: builder)),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    sheetAnimationStyle: Motion.sheet,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (ctx) {
      final below = math.max(MediaQuery.viewInsetsOf(ctx).bottom, MediaQuery.paddingOf(ctx).bottom);
      return Padding(
        padding: EdgeInsets.fromLTRB(10, 0, 10, below + 10),
        child: Material(
          color: ctx.c.surface,
          borderRadius: BorderRadius.circular(34),
          clipBehavior: Clip.antiAlias,
          child: MediaQuery.removePadding(
            context: ctx,
            removeBottom: true,
            child: OnTile(child: Builder(builder: builder)),
          ),
        ),
      );
    },
  );
}

/// Standard insides of a sheet: a title, scrolling content, buttons below.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.title, required this.children, this.footer, this.padded = true});
  final String title;
  final List<Widget> children;
  final Widget? footer;
  final bool padded;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: Semantics(header: true, child: Text(title, style: Type.heading)),
              ),
              IconButton(
                icon: const Icon(LucideIcons.x),
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padded ? 20 : 0, 0, padded ? 20 : 0, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final w in children)
                  // Rows have some space of their own. This puts them in line
                  // with the title.
                  if (!padded && (w is RowTile || w is ChoiceField))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: RowReach(const EdgeInsets.symmetric(horizontal: 6), child: w),
                    )
                  else
                    w,
              ],
            ),
          ),
        ),
        if (footer != null) Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), child: footer),
      ],
    ),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String action,
  String cancel = 'Cancel',
  bool danger = false,
  ValueChanged<BuildContext>? opened,
}) async {
  final yes = await _over(
    () => grow<bool>(context, (ctx) {
      opened?.call(ctx);
      return AlertDialog(
        title: Text(title),
        content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Text(text)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
          FilledButton(
            style: danger ? beside.copyWith(backgroundColor: WidgetStatePropertyAll(ctx.c.orange)) : beside,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      );
    }),
  );
  return yes ?? false;
}

/// Asks for one line of text. [check] says what's wrong with it, and the box
/// stays open until that's put right.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String action,
  String? label,
  String initial = '',
  String? helper,
  TextInputType? keyboard,
  TextCapitalization caps = TextCapitalization.sentences,
  String? Function(String)? check,
}) => showSheet<String>(
  context,
  (ctx) => _TextSheet(
    title: title,
    action: action,
    label: label,
    initial: initial,
    helper: helper,
    keyboard: keyboard,
    caps: caps,
    check: check,
  ),
);

class _TextSheet extends StatefulWidget {
  const _TextSheet({
    required this.title,
    required this.action,
    required this.label,
    required this.initial,
    required this.helper,
    required this.keyboard,
    required this.caps,
    required this.check,
  });
  final String title, action, initial;
  final String? label, helper;
  final TextInputType? keyboard;
  final TextCapitalization caps;
  final String? Function(String)? check;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _text = TextEditingController(text: widget.initial);
  final _box = FocusNode();
  String? _wrong;
  int _tries = 0;

  @override
  void dispose() {
    _text.dispose();
    _box.dispose();
    super.dispose();
  }

  void _done() {
    final text = _text.text.trim();
    final wrong = widget.check?.call(text);
    if (wrong == null) return Navigator.pop(context, text);
    setState(() {
      _wrong = wrong;
      _tries++;
    });
    _box.requestFocus();
  }

  @override
  Widget build(BuildContext context) => SheetBody(
    title: widget.title,
    footer: FilledButton(onPressed: _done, child: Text(widget.action)),
    children: [
      const SizedBox(height: 6),
      Shake(
        turn: _tries,
        child: TextField(
          controller: _text,
          focusNode: _box,
          autofocus: true,
          keyboardType: widget.keyboard,
          textCapitalization: widget.caps,
          decoration: InputDecoration(labelText: widget.label, helperText: widget.helper, errorText: _wrong),
          onChanged: (_) => _wrong == null ? null : setState(() => _wrong = null),
          // Not onSubmitted, which puts the keyboard away even when it's wrong.
          onEditingComplete: _done,
        ),
      ),
    ],
  );
}

/// Pick one from a short list.
Future<T?> pickOne<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  T? selected,
  Widget Function(T)? leading,
  String Function(T)? subtitle,
}) => showSheet<T>(
  context,
  (ctx) => SheetBody(
    title: title,
    padded: false,
    children: [
      for (final (value, label) in options)
        RowTile(
          title: label,
          subtitle: subtitle?.call(value),
          leading: leading?.call(value),
          dense: true,
          trailing: value == selected ? const Icon(LucideIcons.check, size: 20) : null,
          onTap: () => Navigator.pop(ctx, value),
        ),
    ],
  ),
);

Future<Category?> pickCategory(BuildContext context, String current) => pickOne<Category>(
  context,
  title: 'Category',
  selected: Category.of(current),
  options: [for (final c in Category.all) (c, c.label)],
  leading: (c) => BillPic(c.id, size: 32),
);

Future<String?> pickCurrency(BuildContext context, String current) =>
    showSheet<String>(context, (_) => _CurrencySheet(current));

class _CurrencySheet extends StatefulWidget {
  const _CurrencySheet(this.current);
  final String current;
  @override
  State<_CurrencySheet> createState() => _CurrencySheetState();
}

class _CurrencySheetState extends State<_CurrencySheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final hits = Currency.all.where((c) => c.code.toLowerCase().contains(q) || c.name.toLowerCase().contains(q));
    return SheetBody(
      title: 'Currency',
      padded: false,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search currencies',
              prefixIcon: Icon(LucideIcons.search, size: 19),
            ),
            onChanged: (v) => setState(() => _q = v.trim()),
          ),
        ),
        for (final c in hits)
          RowTile(
            title: c.name,
            dense: true,
            leading: SizedBox(
              width: 46,
              child: Text(c.symbol, style: Type.amount, textAlign: TextAlign.center),
            ),
            trailing: c.code == widget.current
                ? const Icon(LucideIcons.check, size: 20)
                : Text(c.code, style: Type.small.copyWith(color: context.c.muted)),
            onTap: () => Navigator.pop(context, c.code),
          ),
      ],
    );
  }
}

Future<DateTime?> pickDate(BuildContext context, DateTime initial, {DateTime? first, DateTime? last}) {
  return _over(
    () => grow<DateTime>(
      context,
      (_) => DatePickerDialog(
        initialDate: initial,
        firstDate: first ?? DateTime(2010),
        lastDate: last ?? DateTime(2060),
        initialEntryMode: DatePickerEntryMode.calendarOnly,
      ),
    ),
  );
}

/// A tappable field-like row for things chosen from a list.
class ChoiceField extends StatelessWidget {
  const ChoiceField({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.onClear,
    this.tone,
    this.clearLabel = 'Remove',
    this.long = false,
    this.said,
  });
  final IconData icon;

  /// What it is about, or simply what was chosen when the icon says the rest.
  final String label;
  final String? value;

  /// What it is about, for a screen reader, when only the icon says so.
  final String? said;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final Color? tone;
  final String clearLabel;

  /// A short label with a value that needs most of the row.
  final bool long;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return RowInk(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              Icon(icon, size: 20, color: tone ?? c.muted),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    label,
                    semanticsLabel: said == null ? null : '$said, $label',
                    style: Type.body.copyWith(color: c.ink),
                  ),
                ),
              ),
              if (value != null)
                Expanded(
                  flex: long ? 2 : 1,
                  child: Text(
                    value!,
                    style: Type.strong.copyWith(color: tone),
                    textAlign: TextAlign.right,
                    maxLines: long ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (value != null && onClear != null)
                IconButton(icon: const Icon(LucideIcons.x, size: 18), tooltip: clearLabel, onPressed: onClear)
              else if (onTap != null) ...[
                const SizedBox(width: 8),
                Icon(LucideIcons.chevronRight, size: 18, color: c.faint),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A note that sits in a panel of [ChoiceField]s and lines up with them.
class NoteField extends StatelessWidget {
  const NoteField({super.key, required this.controller, this.onChanged, this.hint = 'Note'});
  final TextEditingController controller;
  final VoidCallback? onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 19),
          child: Icon(LucideIcons.pencilLine, size: 20, color: context.c.muted),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: TextField(
            controller: controller,
            minLines: 1,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => onChanged?.call(),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: Type.body.copyWith(color: context.c.ink),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 18),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Lets through digits, one decimal point per number, and simple sums.
final TextInputFormatter amountInput = _AmountInput();

class _AmountInput extends TextInputFormatter {
  static final _sum = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,+\-*/×÷]'));
  static final _words = RegExp(r'[^0-9.,+\-*/×÷\s]');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    // Something pasted, like `Rs. 1,250.00 paid`, comes down to its amount. Without its
    // letters alone the point after Rs would make paise of it.
    final at = old.selection.start, added = now.text.length - old.text.length + (old.selection.end - at);
    if (at >= 0 && added > 1 && at + added <= now.text.length) {
      final piece = now.text.substring(at, at + added);
      if (_words.hasMatch(piece)) {
        final sum = amountIn(piece) ?? '';
        now = TextEditingValue(
          text: now.text.replaceRange(at, at + added, sum),
          selection: TextSelection.collapsed(offset: at + sum.length),
        );
      }
    }
    return _sum.formatEditUpdate(old, now);
  }
}

/// The question below, while it's open.
BuildContext? _asking;

/// Asks before something half-written goes away. Going back once more while it asks is a
/// way to stay.
Future<bool> confirmLeaving(BuildContext context) async {
  if (_asking case final open? when open.mounted && (ModalRoute.of(open)?.isCurrent ?? false)) {
    Navigator.pop(open, false);
    return false;
  }
  return confirm(
    context,
    title: 'Leave without saving?',
    text: "What you've filled in will be lost.",
    action: 'Leave',
    cancel: 'Keep editing',
    opened: (it) => _asking = it,
  );
}

/// Lets a page ask before it's left, however that happens, also with the browser's own
/// back button.
abstract final class LeaveGuard {
  static final _pages = <Object, Unsaved>{};

  /// Goes to [to] in place of everything that is open now, once every page agrees.
  static Future<void> leaveFor(BuildContext context, String to) async {
    var left = false;
    for (final page in _pages.values.toList().reversed) {
      left |= page.touched;
      if (!await page._ask()) return;
    }
    if (!context.mounted) return;
    // What was left isn't in the browser's history either, see [Unsaved.close].
    left ? Router.neglect(context, () => context.go(to)) : context.go(to);
  }

  /// For the routes of those pages.
  static FutureOr<bool> mayLeave(BuildContext _, GoRouterState page) => _pages[page.pageKey]?._exit() ?? true;
}

/// For a page with something to fill in. Once it's [touched], every way out asks first: the
/// phone's back button and the browser's, a link, a tap in the bar at the top. Its route
/// needs [LeaveGuard.mayLeave].
mixin Unsaved<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  bool touched = false;
  String _fallback = '/';

  Future<bool> _ask() async {
    if (touched && !await confirmLeaving(context)) return false;
    touched = false;
    return true;
  }

  /// Stays for now, asks, and leaves for good after that. The browser is on the page before
  /// already when it says so: going back once more while it asks would leave the website.
  FutureOr<bool> _exit() {
    if (!touched) return true;
    final router = GoRouter.of(context), wanted = router.routeInformationProvider.value;
    final now = router.state.uri;
    if (wanted.uri == now) {
      _leaveFor(null);
      return false;
    }
    // The router can't tell a page the browser goes back to, or past, from one that goes.
    return router.routeInformationParser.parseRouteInformationWithDependencies(wanted, context).then((next) {
      if (!mounted || _holds(next.matches)) return true;
      _leaveFor(wanted.uri);
      return false;
    });
  }

  bool _holds(List<RouteMatchBase> pages) =>
      pages.any((p) => p.pageKey == GoRouterState.of(context).pageKey || p is ShellRouteMatch && _holds(p.matches));

  /// Asks, and then closes. The browser may have gone back several pages at once [to] another.
  Future<void> _leaveFor(Uri? to) async {
    final router = GoRouter.of(context);
    if (!await _ask() || !mounted) return;
    ModalWatcher.closeAll(now: true);
    close();
    if (to == null) return;
    await Future<void>.delayed(Duration.zero);
    if (router.state.uri != to) router.go('$to');
  }

  /// Closes the page, saved or not. It isn't in the browser's history after that, where the
  /// back button would bring it up again, empty.
  void close([String? to]) {
    touched = false;
    Router.neglect(context, () => goBack(context, to ?? _fallback));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    LeaveGuard._pages[GoRouterState.of(context).pageKey] = this;
  }

  @override
  void dispose() {
    LeaveGuard._pages.removeWhere((_, page) => page == this);
    super.dispose();
  }

  /// Around the page, so the phone's back gesture doesn't start to close it. Without a page
  /// before it, it leaves for [fallback].
  Widget guarded(Widget page, {required String fallback}) {
    _fallback = fallback;
    return PopScope(
      canPop: !touched,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goBack(context, fallback);
      },
      child: page,
    );
  }
}

/// Enter goes on to the next thing. On a phone the same key only puts the keyboard away.
void afterTyping() {
  final box = FocusManager.instance.primaryFocus;
  FocusManager.instance.highlightMode == FocusHighlightMode.touch ? box?.unfocus() : box?.nextFocus();
}

/// Puts the commas in while you type, and keeps the cursor at the same digit.
class GroupedInput extends TextInputFormatter {
  const GroupedInput(this.currency);
  final String currency;

  static String _plain(String s) => s.replaceAll(',', '');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    var text = now.text, cursor = now.selection.end < 0 ? text.length : now.selection.end;
    // Taking away only a comma would put it straight back, so the digit beside
    // it goes: the one before for backspace, the one after for delete.
    // Something typed or pasted over it isn't that.
    if (old.selection.isCollapsed && text.length == old.text.length - 1 && _plain(text) == _plain(old.text)) {
      final at = old.selection.end > cursor ? cursor - 1 : cursor;
      if (at >= 0 && at < text.length) {
        text = text.replaceRange(at, at + 1, '');
        if (at < cursor) cursor--;
      }
    }
    final before = _plain(text.substring(0, cursor)).length;
    final out = groupTyped(text, currency);
    var place = 0;
    for (var seen = 0; seen < before; place++) {
      if (out[place] != ',') seen++;
    }
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: place),
    );
  }
}

/// The big amount at the top of every form, with a currency button.
class AmountEntry extends StatelessWidget {
  const AmountEntry({
    super.key,
    required this.controller,
    required this.currency,
    required this.onCurrency,
    this.onChanged,
    this.autofocus = false,
    this.tone,
  });

  final TextEditingController controller;
  final String currency;
  final ValueChanged<String>? onCurrency;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final text = controller.text;
    final isSum = RegExp(r'\d\s*[+\-*/×÷]\s*\d').hasMatch(text);
    final value = isSum ? parseAmount(text, currency) : null;
    final cur = Currency.of(currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(58, 58),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: Type.amountBig,
              ),
              onPressed: onCurrency == null
                  ? null
                  : () async {
                      final picked = await pickCurrency(context, currency);
                      if (picked == null) return;
                      controller.text = groupTyped(controller.text, picked);
                      onCurrency!(picked);
                    },
              child: Text(cur.symbol, semanticsLabel: 'Currency: ${cur.name}'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                label: 'Amount',
                child: TextField(
                  controller: controller,
                  autofocus: autofocus,
                  onChanged: onChanged,
                  style: Type.huge.copyWith(color: tone ?? c.ink),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  inputFormatters: [amountInput, GroupedInput(currency)],
                  onEditingComplete: afterTyping,
                  decoration: InputDecoration(
                    hintText: '0',
                    hintStyle: Type.huge.copyWith(color: c.faint.withValues(alpha: 0.6)),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    semanticCounterText: '',
                  ),
                ),
              ),
            ),
          ],
        ),
        if (value != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('= ${formatMoney(value, currency)}', style: Type.smallStrong.copyWith(color: c.muted)),
          ),
      ],
    );
  }
}

// ---- feedback --------------------------------------------------------------

final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Knows when a sheet or dialog is open. It would cover a message at the bottom
/// of the page, so then the message goes at the top instead.
class ModalWatcher extends NavigatorObserver {
  static final _open = <PopupRoute<dynamic>>[];

  static OverlayState? get overlay => _open.lastOrNull?.navigator?.overlay;

  /// Takes away whatever is open over the pages: at once, or after this frame when another
  /// page or the lock comes, so that something about to close itself can do that.
  static void closeAll({bool now = false}) {
    final open = [
      for (final r in _open.reversed)
        if (_byItself[r] == null) r,
    ];
    void close(_) {
      for (final r in open) {
        if (_open.contains(r)) r.navigator?.removeRoute(r);
      }
    }

    if (open.isEmpty) return;
    if (now) return close(null);
    WidgetsBinding.instance
      ..addPostFrameCallback(close)
      ..ensureVisualUpdate();
  }

  /// For a sheet that closes in its own time.
  static void closesItself(Route<dynamic> route) => _byItself[route] = true;
  static final _byItself = Expando<bool>();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) _open.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _open.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _open.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _open.remove(oldRoute);
    if (newRoute is PopupRoute) _open.add(newRoute);
  }
}

OverlayEntry? _top;
Timer? _topTimer;
final _topKey = GlobalKey<_TopToastState>();

void _clearTop() {
  _topTimer?.cancel();
  _top?.remove();
  _top = null;
}

/// For while something is open over the page. It comes down from the top, and
/// goes back up faster than it came.
class _TopToast extends StatefulWidget {
  const _TopToast(this.text, {super.key, required this.done});
  final String text;
  final bool done;

  @override
  State<_TopToast> createState() => _TopToastState();
}

class _TopToastState extends State<_TopToast> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: Motion.enter, reverseDuration: Motion.leave);
  late final _shown = CurvedAnimation(parent: _clock, curve: Motion.curve, reverseCurve: Motion.back);

  @override
  void initState() {
    super.initState();
    unawaited(_clock.forward());
  }

  Future<void> leave() => _clock.reverse().orCancel.catchError((Object _) {});

  @override
  void dispose() {
    _shown.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
    top: 0,
    left: 0,
    right: 0,
    child: IntoFocus(
      _shown,
      rise: -34,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Center(
            child: Material(
              color: context.c.ink,
              elevation: 6,
              borderRadius: BorderRadius.circular(26),
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.done) ...[
                          SuccessCheck(size: 22, color: context.c.onInk, tick: context.c.ink),
                          const SizedBox(width: 12),
                        ],
                        Flexible(
                          child: Text(widget.text, style: Type.smallStrong.copyWith(color: context.c.onInk)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Knows where the message at the bottom is. While one page turns into another
/// it's on both for a moment, and then the newer one counts.
class _ToastSpot extends StatefulWidget {
  const _ToastSpot({required this.child, this.around = const EdgeInsets.symmetric(horizontal: 16, vertical: 14)});
  final Widget child;

  /// How far the message goes on around this.
  final EdgeInsets around;

  static final _shown = <State<_ToastSpot>>[];

  @override
  State<_ToastSpot> createState() => _ToastSpotState();
}

class _ToastSpotState extends State<_ToastSpot> {
  @override
  void initState() {
    super.initState();
    _ToastSpot._shown.add(this);
  }

  @override
  void dispose() {
    _ToastSpot._shown.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Where the message at the bottom is, for paper to land on.
Rect? toastRect() {
  final box = _ToastSpot._shown.lastOrNull?.context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  final r = box.localToGlobal(Offset.zero) & box.size;
  return _ToastSpot._shown.last.widget.around.inflateRect(r);
}

/// How long a message stays: enough to notice it and to read it calmly.
Duration _toRead(String text) => Duration(milliseconds: (1400 + 55 * text.length).clamp(3000, 8000));

/// Whether something was said since the last frame.
bool _justSaid = false;

/// Says something at the bottom of the page. The tick is for payments, when one is
/// [done]. Everyday things like copying or signing in just say so.
void toast(String text, {String? action, VoidCallback? onAction, bool done = false}) {
  _justSaid = true;
  WidgetsBinding.instance.addPostFrameCallback((_) => _justSaid = false);
  _clearTop();
  if (ModalWatcher.overlay case final overlay?) {
    overlay.insert(
      _top = OverlayEntry(
        builder: (_) => _TopToast(text, key: _topKey, done: done),
      ),
    );
    _topTimer = Timer(_toRead(text) + const Duration(seconds: 1), () async {
      final leaving = _top;
      await _topKey.currentState?.leave();
      if (_top == leaving) _clearTop();
    });
    return;
  }
  final m = messengerKey.currentState;
  if (m == null) return;
  // On the website it's only as wide as what it says, and out of the way in the
  // corner of the page.
  EdgeInsets? margin;
  if (m.context.wide) {
    double wide(String text, TextStyle style) {
      final words = TextPainter(
        text: TextSpan(text: text, style: style),
        textScaler: MediaQuery.textScalerOf(m.context),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final width = words.width;
      words.dispose();
      return width;
    }

    final room = action == null ? 72 : _CutMessage.room + wide(action, Type.button);
    final width = math.min(600, wide(text, Type.smallStrong) + room + (done ? 34 : 0));
    final window = MediaQuery.sizeOf(m.context).width;
    final right = math.max(32.0, (window - siteWidth) / 2 + 32);
    margin = EdgeInsets.fromLTRB(window - right - width, 5, right, 26);
  }
  final words = Builder(
    builder: (context) => Row(
      children: [
        if (done) ...[SuccessCheck(size: 22, color: context.c.onInk, tick: context.c.ink), const SizedBox(width: 12)],
        Flexible(child: Text(text)),
      ],
    ),
  );
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
      action == null
          ? SnackBar(
              content: _ToastSpot(
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: words),
              ),
              duration: _toRead(text),
              persist: false,
              margin: margin,
            )
          : SnackBar(
              content: _ToastSpot(
                around: EdgeInsets.zero,
                child: _CutMessage(words: words, action: action, onAction: onAction),
              ),
              // The two pieces are the message, so there's nothing around them.
              padding: EdgeInsets.zero,
              backgroundColor: Colors.transparent,
              elevation: 0,
              clipBehavior: Clip.none,
              duration: const Duration(seconds: 7),
              persist: false,
              margin: margin,
            ),
      snackBarAnimationStyle: const AnimationStyle(duration: Motion.enter, reverseDuration: Motion.leave),
    );
}

/// A message with something to do about it: cut in two like the logo, and the piece at the
/// end is what to press.
class _CutMessage extends StatefulWidget {
  const _CutMessage({required this.words, required this.action, this.onAction});
  final Widget words;
  final String action;
  final VoidCallback? onAction;

  static const _start = 24.0, _between = 26.0, _side = 28.0;

  /// What it needs besides its words, with some to spare.
  static const room = _start + _between + 2 * _side + 4;

  @override
  State<_CutMessage> createState() => _CutMessageState();
}

class _CutMessageState extends State<_CutMessage> {
  bool _pressed = false;

  void _press() {
    // It's still there while it leaves.
    if (_pressed) return;
    _pressed = true;
    widget.onAction?.call();
    ScaffoldMessenger.of(context).hideCurrentSnackBar(reason: SnackBarClosedReason.action);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Material(
              color: c.ink,
              shape: const CutPiece(last: false),
              textStyle: Type.smallStrong.copyWith(color: c.onInk),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(_CutMessage._start, 14, _CutMessage._between, 14),
                child: widget.words,
              ),
            ),
          ),
          Material(
            color: c.ink,
            shape: const CutPiece(last: true),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              // Something of its own, not a part of what the message says.
              container: true,
              button: true,
              child: InkWell(
                onTap: _press,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _CutMessage._side),
                    child: Center(
                      widthFactor: 1,
                      child: Text(widget.action, style: Type.button.copyWith(color: c.onInk), maxLines: 1),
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

String explain(Object e) => e is Problem ? e.message : 'Something went wrong. Try again.';

/// A button that shows it's working and reports problems in words.
class BusyButton extends StatefulWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
    this.tone,
  });
  final String label;
  final IconData? icon;
  final Future<void> Function()? onPressed;
  final bool outlined;
  final Color? tone;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  Future<void> _go() async {
    // A second press before the button has changed.
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } on Object catch (e) {
      toast(explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _busy || widget.onPressed == null ? null : _go;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedSize(
          duration: Motion.of(context, leaving: !_busy),
          curve: Motion.curve,
          child: Swap(
            icon: true,
            child: _busy
                ? const Padding(
                    key: ValueKey(1),
                    padding: EdgeInsets.only(right: 9),
                    child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  )
                : widget.icon == null
                ? const SizedBox.shrink(key: ValueKey(2))
                : Padding(
                    key: const ValueKey(3),
                    padding: const EdgeInsets.only(right: 9),
                    child: Icon(widget.icon, size: 19),
                  ),
          ),
        ),
        Flexible(child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
    return widget.outlined
        ? OutlinedButton(onPressed: onPressed, child: child)
        : FilledButton(
            style: widget.tone == null ? null : FilledButton.styleFrom(backgroundColor: widget.tone),
            onPressed: onPressed,
            child: child,
          );
  }
}

/// Runs something in the background and says so if it fails.
void attempt(Future<void> Function() run) {
  unawaited(() async {
    try {
      await run();
    } on Object catch (e) {
      toast(explain(e));
    }
  }());
}

/// Two to four choices side by side, with a dark pill that slides to the one
/// that's on.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.color,
    this.height = 46,
    this.builder,
    this.pill,
  });

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// The groove. White unless it sits on a white tile.
  final Color? color;
  final double height;

  /// What's in each one, if a word isn't enough. The second value says how far
  /// the pill is under it, or the mouse on it, from 0 to 1.
  final Widget Function(T value, double on)? builder;

  /// Where the pill is and how large, while something else moves it: 1.5 is
  /// halfway between the second and the third.
  final (double at, double size)? pill;

  @override
  Widget build(BuildContext context) {
    // Words this large don't fit next to each other.
    if (builder == null && largeText(context)) {
      return Choices(options: options, value: value, onChanged: onChanged, wrap: true);
    }
    if (pill case (final at, final size)?) return _draw(context, at, size);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: options.indexWhere((o) => o.$1 == value).toDouble()),
      duration: Motion.of(context),
      curve: Motion.curve,
      builder: (context, at, _) => _draw(context, at, 1),
    );
  }

  Widget _draw(BuildContext context, double at, double size) {
    final c = context.c;
    final raised = color != null;
    return Material(
      color: color ?? c.surface,
      borderRadius: BorderRadius.circular(height / 2 + 5),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment(options.length < 2 ? 0 : -1 + 2 * at / (options.length - 1), 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / options.length,
                    heightFactor: 1,
                    child: Transform.scale(
                      scale: size,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: raised ? c.lift : c.pick,
                          borderRadius: BorderRadius.circular(height / 2),
                          boxShadow: raised
                              ? const [BoxShadow(color: Color(0x293C2C1E), blurRadius: 5, offset: Offset(0, 1))]
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, (v, label)) in options.indexed)
                    Expanded(
                      child: Said(
                        // With its words, or the button says nothing.
                        label: builder == null ? label : null,
                        selected: v == value,
                        inMutuallyExclusiveGroup: true,
                        onTap: () => onChanged(v),
                        // There is one pill, and it's under what is chosen. The mouse only
                        // turns the words dark.
                        child: PressNear(
                          excludeFromSemantics: true,
                          onTap: () => onChanged(v),
                          builder: (near) => Center(
                            child: _words(
                              c,
                              v,
                              label,
                              math.max(near, (size - (at - i).abs() * 1.6).clamp(0, 1).toDouble()),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Turns dark where the pill is under it.
  Widget _words(Palette c, T v, String label, double on) =>
      builder?.call(v, on) ??
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: OneLine(label, style: Type.smallStrong.copyWith(color: Color.lerp(c.muted, c.ink, on))),
      );
}

/// A part of the page that is read out, and gone through with the Tab key, before the one
/// beside it. Two columns would be mixed line by line otherwise.
class Section extends StatelessWidget {
  const Section({super.key, this.order, required this.child});
  final Widget child;

  /// Where it comes, for parts that lie on top of each other. All of them need one then,
  /// and [Section.ordered] around them.
  final double? order;

  static Widget ordered({required Widget child}) => FocusTraversalGroup(policy: OrderedTraversalPolicy(), child: child);

  @override
  Widget build(BuildContext context) {
    final part = FocusTraversalGroup(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        sortKey: order == null ? null : OrdinalSortKey(order!),
        child: child,
      ),
    );
    return order == null ? part : FocusTraversalOrder(order: NumericFocusOrder(order!), child: part);
  }
}

/// A row that goes on to the side. A mouse can pull it too: most have no other way to
/// scroll sideways.
class SideScroll extends StatefulWidget {
  const SideScroll({super.key, required this.child, this.padding, this.clip = Clip.none});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// Runs to the edge of the screen, unless it's in a tile. In a column with room beside
  /// it, it fades out there instead: what lies outside can't be pressed.
  final Clip clip;

  @override
  State<SideScroll> createState() => _SideScrollState();
}

class _SideScrollState extends State<SideScroll> {
  /// Whether there is more on the left and on the right.
  (bool, bool) _more = (false, false);

  bool _look(ScrollMetrics m) {
    final more = (m.extentBefore > 1, m.extentAfter > 1);
    if (more != _more) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _more = more);
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final beside = widget.clip == Clip.none && MediaQuery.sizeOf(context).width - box.maxWidth > 60;
      final row = ScrollConfiguration(
        behavior: ScrollConfiguration.of(context)
            .copyWith(dragDevices: PointerDeviceKind.values.toSet(), scrollbars: false),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: beside ? Clip.hardEdge : widget.clip,
          padding: widget.padding,
          child: widget.child,
        ),
      );
      if (!beside) return row;
      final (left, right) = _more;
      final soft = (40 / box.maxWidth).clamp(0.0, 0.5);
      return NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _look(n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _look(n.metrics),
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => LinearGradient(
              colors: [
                left ? const Color(0x00000000) : const Color(0xFF000000),
                const Color(0xFF000000),
                const Color(0xFF000000),
                right ? const Color(0x00000000) : const Color(0xFF000000),
              ],
              stops: [0, soft, 1 - soft, 1],
            ).createShader(r),
            child: row,
          ),
        ),
      );
    },
  );
}

/// A row of options where one is on.
class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.wrap = false,
    this.tone,
  });
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool wrap;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final chips = [
      for (final (v, label) in options)
        ChoiceChip(
          label: Text(label),
          selected: v == value,
          side: v == value && tone != null
              ? BorderSide(color: tone!, width: 1.8, strokeAlign: BorderSide.strokeAlignInside)
              : null,
          labelStyle: Type.smallStrong.copyWith(color: v == value ? tone ?? c.ink : c.ink),
          onSelected: (_) => onChanged(v),
        ),
    ];
    if (wrap) return Wrap(spacing: 8, runSpacing: 8, children: chips);
    return SideScroll(
      clip: Clip.hardEdge,
      child: Row(
        children: [
          for (final (i, chip) in chips.indexed) ...[if (i > 0) const SizedBox(width: 8), chip],
        ],
      ),
    );
  }
}

/// Copies something, and says so where you pressed.
class CopyWord extends StatefulWidget {
  const CopyWord(this.text, {super.key, this.style});
  final String text;
  final ButtonStyle? style;

  @override
  State<CopyWord> createState() => _CopyWordState();
}

class _CopyWordState extends State<CopyWord> {
  bool _done = false, _near = false;
  Timer? _then;

  @override
  void dispose() {
    _then?.cancel();
    super.dispose();
  }

  void _copy() {
    unawaited(Clipboard.setData(ClipboardData(text: widget.text)));
    _then?.cancel();
    _then = Timer(const Duration(milliseconds: 1800), () => setState(() => _done = false));
    setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: TextButton(
      style: (widget.style ?? const ButtonStyle()).copyWith(foregroundBuilder: noLine),
      onPressed: _copy,
      onHover: (v) => setState(() => _near = v),
      child: Swap(
        align: AlignmentDirectional.centerEnd.resolve(Directionality.of(context)),
        child: _done
            ? const Row(
                key: ValueKey(1),
                mainAxisSize: MainAxisSize.min,
                children: [Icon(LucideIcons.check, size: 16), SizedBox(width: 5), Text('Copied')],
              )
            : Lined(key: const ValueKey(0), always: true, near: _near, child: const Text('Copy')),
      ),
    ),
  );
}
