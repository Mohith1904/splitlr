import 'dart:math' as math;

import '../app/state.dart';
import '../data/models.dart';
import 'friends.dart' show friendAtProvider;
import 'kit.dart';
import 'opening.dart';
import 'quick_add_sheet.dart';

const _tabs = [('/', 'Home'), ('/friends', 'Friends'), ('/groups', 'Groups'), ('/activity', 'Activity')];

/// Space the website's bar takes at the top of every page but Home.
const _barSpace = 92.0;

/// A bar that floats at the bottom of the phone's four main pages, or along the
/// top of every page on the website.
class Shell extends ConsumerWidget {
  const Shell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep these running while the app is open.
    ref
      ..watch(repeatingBillsProvider)
      ..watch(linkPeopleProvider)
      ..watch(myNumberProvider)
      ..watch(waitForFriendsProvider)
      ..watch(remindersProvider)
      ..watch(accessProvider)
      ..watch(shareUpiProvider)
      ..watch(keepFiguresProvider);
    ref.listen(problemsProvider, (_, next) {
      if (next.value case final p?) toast(p.message);
    });

    final wide = context.wide;
    final atTab = _tabs.any((t) => t.$1 == path);
    final view = MediaQuery.of(context);
    // The bars float over the page, so the page is told how much room they take:
    // lists end above them, and messages appear clear of them.
    final below = wide || !atTab ? 0.0 : BottomBar.height + BottomBar.gap * 2;
    final above = wide && path != '/' ? _barSpace : 0.0;
    EdgeInsets room(EdgeInsets p) => p.copyWith(top: p.top + above, bottom: p.bottom + below);

    return PopScope(
      // The phone's back button returns to Home first, then closes the app.
      canPop: path == '/',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/');
      },
      child: ColoredBox(
        color: context.c.canvas,
        child: Stack(
          children: [
            Positioned.fill(
              child: MediaQuery(
                data: view.copyWith(padding: room(view.padding), viewPadding: room(view.viewPadding)),
                child: child,
              ),
            ),
            if (atTab && !wide) Positioned(left: 0, right: 0, bottom: 0, child: BottomBar(path: path)),
            // Home has its own, because it scrolls away with the page there.
            if (wide && path != '/')
              Positioned(
                left: 0,
                right: 0,
                top: view.padding.top,
                child: _TopBar(path: path),
              ),
          ],
        ),
      ),
    );
  }
}

/// Home, Friends, Groups and Activity, with a round button beside them to add a
/// bill.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.path});
  final String path;

  static const height = 64.0, gap = 12.0;
  static const _shadow = [BoxShadow(color: Color(0x38281C12), blurRadius: 28, offset: Offset(0, 10))];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, gap, 10, gap),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox(
              height: height,
              child: Row(
                children: [
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(32), boxShadow: _shadow),
                      child: Material(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(32),
                        child: Padding(
                          padding: const EdgeInsets.all(7),
                          child: Row(
                            children: [
                              for (final (to, label) in _tabs)
                                // Longer words get a little more room.
                                Expanded(
                                  flex: 40 + label.length * 5,
                                  child: _Tab(to: to, label: label, on: to == path),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DecoratedBox(
                    decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: _shadow),
                    child: SizedBox.square(
                      dimension: height,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: c.ink, foregroundColor: c.onInk),
                        icon: const Icon(LucideIcons.plus, size: 25),
                        tooltip: 'Add',
                        onPressed: () => showQuickAdd(context),
                      ),
                    ),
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

class _Tab extends ConsumerWidget {
  const _Tab({required this.to, required this.label, required this.on, this.pad = 4});
  final String to, label;
  final bool on;
  final double pad;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final fresh = to == '/activity' && !on ? ref.watch(unseenProvider) : 0;
    return Said(
      selected: on,
      label: fresh > 0 ? '$label, $fresh new' : label,
      onTap: () => LeaveGuard.leaveFor(context, to),
      child: Material(
        color: on ? c.pick : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        // The pill belongs to the page that's open.
        child: PressWords(
          line: !on,
          onTap: () => LeaveGuard.leaveFor(context, to),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            child: Center(
              child: Badge(
                isLabelVisible: fresh > 0,
                smallSize: 8,
                backgroundColor: c.orange,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: Type.small.copyWith(
                        color: c.ink,
                        fontWeight: FontWeight.w600,
                        fontSize: Type.wide ? 15.5 : 14,
                        height: 1.2,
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
}

/// The website's bar: the logo, the four main pages, and you.
class SiteBar extends ConsumerWidget {
  const SiteBar({super.key, required this.path});
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final Me me = ref.watch(meProvider);
    final name = ref.watch(profileProvider).value?.name ?? me.name;
    bool under(String to) => to == '/' ? path == '/' : path == to || path.startsWith('$to/');
    // Pages that live inside another one light that one up.
    final at = _tabs
        .map((t) => t.$1)
        .firstWhere(
          under,
          orElse: () => path.startsWith('/people') || path.startsWith('/private')
              ? '/friends'
              : path.startsWith('/spending')
              ? '/activity'
              : '',
        );
    // With large text it gets a little smaller, so nothing of it lies outside.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(30),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Logo(
                  // On Home it plays the opening again.
                  onTap: () {
                    final again = path == '/' ? Opening.againOf(context) : null;
                    again == null ? LeaveGuard.leaveFor(context, '/') : again();
                  },
                ),
                for (final (i, (to, label)) in _tabs.indexed)
                  Enter(
                    arrive(const Pose(x: -22, fade: 0), at: 1060 + i * 70, ms: 460),
                    child: _Tab(to: to, label: label, on: to == at, pad: 14),
                  ),
                const SizedBox(width: 6),
                Tooltip(
                  message: 'Settings',
                  child: Semantics(
                    button: true,
                    label: 'Settings',
                    child: PressPicture(
                      onTap: () => context.push('/settings'),
                      child: Avatar(name, photoUrl: me.photoUrl),
                    ),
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

/// The name in the bar. Its coin comes apart a little under the mouse.
class _Logo extends StatefulWidget {
  const _Logo({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_Logo> createState() => _LogoState();
}

class _LogoState extends State<_Logo> {
  bool _near = false;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: widget.onTap,
    onHover: (v) => setState(() => _near = v),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashFactory: NoSplash.splashFactory,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(13, 0, 14, 0),
      child: Center(
        child: TweenAnimationBuilder(
          tween: Tween<double>(end: _near ? 0.11 : 0),
          duration: Motion.of(context, leaving: !_near),
          curve: _near ? Curves.easeOutBack : Motion.curve,
          builder: (_, near, _) => AtTime<double>(
            pick: (t) => 1 - span(t, 500, 520, Spring.pop),
            builder: (_, apart) => Wordmark(apart: apart + near),
          ),
        ),
      ),
    ),
  );
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.path});
  final String path;

  /// Pages where something is being filled in already, or that have a box for
  /// adding a bill themselves.
  static final _busy = RegExp(r'^/(add|join|import|groups/|private/(add|loan/)|spending/.)');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final main = _tabs.any((t) => t.$1 == path) || path.startsWith('/people/');
    // Beside a friend's page it's for a bill with them.
    final friend = ref.watch(friendAtProvider(path));
    return LayoutBuilder(
      builder: (context, box) => Padding(
        padding: EdgeInsets.fromLTRB(
          math.max(20, (box.maxWidth - siteWidth) / 2 + 20),
          18,
          math.max(20, (box.maxWidth - siteWidth) / 2 + 20),
          0,
        ),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: SiteBar(path: path),
              ),
            ),
            const SizedBox(width: 12),
            if (!_busy.hasMatch(path))
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(64, 58),
                  // Black and cut where it's the main thing to do, quiet beside a page's own button.
                  shape: main ? const CutPill() : const StadiumBorder(),
                  padding: main ? CutPill.room(58, before: 28) : const EdgeInsets.symmetric(horizontal: 28),
                  backgroundColor: main ? c.ink : c.surface,
                  foregroundColor: main ? c.onInk : c.ink,
                ),
                onPressed: () => friend == null
                    ? showQuickAdd(context)
                    : showQuickAdd(context, start: friend.start, withName: friend.name.split(' ').first),
                child: const Text('Add a bill'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Top of the main pages: a large title, search, and on phones a way to your
/// settings.
class TabHeader extends ConsumerWidget implements PreferredSizeWidget {
  const TabHeader({super.key, required this.title, this.actions = const [], this.width = 640});

  final String title;
  final List<Widget> actions;
  final double width;

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Me me = ref.watch(meProvider);
    final name = ref.watch(profileProvider).value?.name ?? me.name;
    return PageBar(
      height: 70,
      width: width,
      style: Type.title,
      title: OneLine(title),
      actions: [
        ...actions,
        IconButton(icon: const Icon(LucideIcons.search), tooltip: 'Search', onPressed: () => context.push('/search')),
        if (!context.wide)
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 4),
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'Settings',
              icon: Avatar(name, photoUrl: me.photoUrl, size: 40),
              onPressed: () => context.push('/settings'),
            ),
          ),
      ],
    );
  }
}
