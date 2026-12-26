import '../app/state.dart';
import '../core/money.dart';
import '../core/pictures.dart';
import '../data/books.dart';
import '../data/models.dart';
import '../services/pictures.dart';
import 'kit.dart';

import 'photo_view.dart';

/// A group's photo: one that comes with the app, or one somebody in it added.
class CoverPic extends ConsumerWidget {
  const CoverPic(this.group, {super.key});
  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = group.cover;
    final usual = usualCover(group.name, group.kind.name, group.id);
    Widget ours(String name) => Image.asset(
      'assets/art/covers/$name.webp',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
    if (chosen != null && chosen.startsWith('photo:')) {
      final photo = ref.watch(photoProvider(('groups/${group.id}', chosen.substring(6)))).value;
      return photo == null
          ? ColoredBox(color: context.c.stage)
          : Image.memory(photo, fit: BoxFit.cover, excludeFromSemantics: true, gaplessPlayback: true);
    }
    return ours(covers.contains(chosen) ? chosen! : usual);
  }
}

/// A group's photo that travels from its tile to the top of its page, and goes
/// back into its place afterwards.
class FlyingCover extends StatelessWidget {
  const FlyingCover(this.group, {super.key});
  final Group group;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !MediaQuery.disableAnimationsOf(context),
    child: Hero(
      tag: 'cover-${group.id}',
      curve: Motion.curve,
      createRectTween: (a, b) => RectTween(begin: a, end: b),
      flightShuttleBuilder: (_, flight, _, _, _) => ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CoverPic(group),
            const PhotoShade(),
            // Only the tile has it, so it comes and goes on the way.
            FadeTransition(opacity: ReverseAnimation(flight), child: const WordShade()),
          ],
        ),
      ),
      child: CoverPic(group),
    ),
  );
}

/// An icon on a photo. White in dark mode as well, like all that's pinned to pictures.
class PhotoBadge extends StatelessWidget {
  const PhotoBadge(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      IconBadge(icon, size: 40, color: const Color(0xFF141213), background: Colors.white);
}

/// Makes white words readable at the bottom of a photo.
class PhotoShade extends StatelessWidget {
  const PhotoShade({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0.25, 0.62, 1],
        colors: [Color(0x00141213), Color(0x80141213), Color(0xE0141213)],
      ),
    ),
  );
}

/// More shade right behind the small words on a tile. With it their light green and
/// rust can be read on a white photo too.
class WordShade extends StatelessWidget {
  const WordShade({super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: SizedBox(
      width: double.infinity,
      height: MediaQuery.textScalerOf(context).scale(16) * 5.5,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, 0.65, 1],
            colors: [Color(0x00141213), Color(0x99141213), Color(0x00141213)],
          ),
        ),
      ),
    ),
  );
}

/// Where you stand in a group, on its photo: the amount alone, its colour says which
/// way it goes.
String coverLine(GroupBook? book, Group group) {
  if (book == null) return '';
  if (book.mine != 0) return formatMoney(book.mine.abs(), group.currency);
  return book.entries.isEmpty ? 'No bills yet' : 'All settled';
}

/// The same for a screen reader: `Flat 402, you owe ₹1,620`.
String coverLabel(GroupBook? book, Group group) {
  final way = switch (book?.mine.sign) {
    -1 => 'you owe ',
    1 => 'you get ',
    _ => '',
  };
  return '${group.name}, $way${coverLine(book, group)}';
}

/// A group's name and where you stand in it, for the bottom of its photo. Green and
/// rust are the light ones of dark mode.
class CoverWords extends StatelessWidget {
  const CoverWords(this.group, this.book, {super.key, this.size = 16.5});
  final Group group;
  final GroupBook? book;
  final double size;

  @override
  Widget build(BuildContext context) {
    final mine = book?.mine ?? 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          group.name,
          style: Type.small.copyWith(color: Colors.white),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        OneLine(
          coverLine(book, group),
          style: Type.strong.copyWith(color: mine == 0 ? Colors.white : Palette.dark.forAmount(mine), fontSize: size),
        ),
      ],
    );
  }
}

/// A group as a photo, with its name and where you stand on it.
class CoverCard extends ConsumerWidget {
  const CoverCard(this.group, {super.key, this.radius = 26, this.big = false});
  final Group group;
  final double radius;
  final bool big;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(bookProvider(group.id));
    return PhotoCard(
      radius: radius,
      picture: FlyingCover(group),
      label: coverLabel(book, group),
      onTap: () => context.push('/groups/${group.id}'),
      small: true,
      child: CoverWords(group, book, size: big ? 18 : 16.5),
    );
  }
}

/// A rounded photo with words at the bottom. It moves closer when pointed at.
class PhotoCard extends StatefulWidget {
  const PhotoCard({
    super.key,
    required this.picture,
    required this.child,
    required this.label,
    this.onTap,
    this.radius = 26,
    this.small = false,
    this.icon,
  });
  final Widget picture, child;
  final String label;
  final VoidCallback? onTap;
  final double radius;

  /// For what a tap does, when that isn't opening a group.
  final IconData? icon;

  /// Whether the words are small, which takes more shade than a title.
  final bool small;

  @override
  State<PhotoCard> createState() => _PhotoCardState();
}

class _PhotoCardState extends State<PhotoCard> {
  bool _near = false;

  @override
  Widget build(BuildContext context) => Said(
    button: widget.onTap != null,
    label: widget.label,
    onTap: widget.onTap,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: Material(
        color: context.c.stage,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (on) => setState(() => _near = on),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedScale(
                scale: _near ? 1.05 : 1,
                duration: Motion.of(context, leaving: !_near),
                curve: Motion.curve,
                child: widget.picture,
              ),
              const PhotoShade(),
              if (widget.small) const WordShade(),
              if (widget.icon case final icon?) Positioned(left: 14, top: 14, child: PhotoBadge(icon)),
              Positioned(left: 16, right: 12, bottom: 13, child: widget.child),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Lets someone pick another photo for a group, or use their own.
Future<void> chooseCover(BuildContext context, WidgetRef ref, Group group) =>
    showSheet<void>(context, width: 560, (ctx) => _CoverSheet(group));

class _CoverSheet extends ConsumerWidget {
  const _CoverSheet(this.group);
  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final now = ref.watch(groupProvider(group.id)) ?? group;
    final shown = now.cover ?? usualCover(now.name, now.kind.name, now.id);

    void pick(String cover) {
      attempt(() => ref.read(ledgerProvider).editGroup(now, cover: cover));
      Navigator.pop(context);
    }

    return SheetBody(
      title: 'Cover photo',
      footer: BusyButton(
        label: 'Add photo',
        icon: LucideIcons.image,
        onPressed: () async {
          final photo = await choosePicture(context, title: 'Cover photo');
          if (photo == null) return;
          final id = await ref.read(photosProvider).save('groups/${group.id}', photo.bytes, cover: true);
          await ref.read(ledgerProvider).editGroup(now, cover: 'photo:$id');
          if (context.mounted) Navigator.pop(context);
        },
      ),
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final across = box.maxWidth > 440 ? 4 : 3;
            final width = (box.maxWidth - 8 * (across - 1)) / across;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final name in covers)
                  Semantics(
                    button: true,
                    selected: name == shown,
                    label: 'Photo of $name',
                    onTap: () => pick(name),
                    child: Press(
                      onTap: () => pick(name),
                      child: Container(
                        width: width,
                        height: width * 0.72,
                        padding: EdgeInsets.all(name == shown ? 4 : 0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: name == shown ? Border.all(color: c.ink, width: 2.5) : null,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(name == shown ? 14 : 20),
                          child: Image.asset(
                            'assets/art/covers/$name.webp',
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text('Everyone in the group sees it', style: Type.small.copyWith(color: c.muted)),
        const SizedBox(height: 6),
      ],
    );
  }
}
