import 'package:collection/collection.dart';

import '../app/state.dart';
import '../services/contacts.dart';
import 'kit.dart';
import 'parts.dart';
import 'people_picker.dart';

/// Everyone you know as a row of faces, the ones you had something with last in
/// front, to pick one with a tap.
class FaceRow extends ConsumerStatefulWidget {
  const FaceRow({super.key, required this.picked, required this.onPicked, this.asked = 'Who?'});
  final Picked? picked;
  final ValueChanged<Picked> onPicked;

  /// The whole question, for a screen reader and when a new name is typed.
  final String asked;

  @override
  ConsumerState<FaceRow> createState() => _FaceRowState();
}

class _FaceRowState extends ConsumerState<FaceRow> {
  /// Whoever was picked already when the page opened comes first, so they are in
  /// sight. Nobody moves after that.
  late final _first = widget.picked;

  /// Everybody, not only as many as two lines hold.
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final latest = <String, int>{};
    for (final (i, l) in ref.watch(loansProvider).sortedBy((l) => l.date).reversed.indexed) {
      latest.putIfAbsent(l.personId, () => i);
    }
    final known = [
      for (final p in ref.watch(peopleProvider)) Picked(p.name, person: p),
      for (final f in ref.watch(friendsProvider))
        if (f.person == null && f.uid != null) Picked(f.name, uid: f.uid),
    ];
    int place(Picked p) => _first != null && p.same(_first) ? -1 : latest[p.person?.id] ?? 100000;
    final faces = mergeSorted(known, place);
    // A new name isn't in the list yet.
    if (widget.picked case final p? when !faces.any(p.same)) faces.insert(0, p);

    return Semantics(
      container: true,
      // The empty face in the card above asks it already.
      label: widget.picked == null ? null : widget.asked,
      child: LayoutBuilder(
        builder: (context, box) {
          final spots = [
            if (canPickContacts) _Spot('Contacts', _fromPhone, sign: LucideIcons.contact, said: 'From your contacts'),
            _Spot('New', _new, sign: LucideIcons.plus, said: 'Someone new'),
            for (final p in faces)
              _Spot(
                p.name.split(' ').first,
                () => widget.onPicked(p),
                face: Avatar(p.name, size: 48),
                on: widget.picked != null && p.same(widget.picked!),
                said: p.name,
              ),
          ];
          // Faces beside the page's column could be seen but not pressed.
          if (MediaQuery.sizeOf(context).width - box.maxWidth > 60) {
            final width = _Spot.widthOf(context), line = (box.maxWidth / width).floor(), two = 2 * line;
            final fits = _all || spots.length <= two;
            return Wrap(
              spacing: line < 2 ? 0 : (box.maxWidth - line * width) / (line - 1) - 0.01,
              runSpacing: 6,
              children: [
                ...fits ? spots : spots.take(two - 1),
                if (!fits)
                  _Spot(
                    'More',
                    () => setState(() => _all = true),
                    sign: LucideIcons.chevronDown,
                    said: '${spots.length - two + 1} more',
                  ),
              ],
            );
          }
          return SideScroll(
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: spots),
          );
        },
      ),
    );
  }

  Future<void> _fromPhone() async {
    final p = (await pickFromPhone(ref)).firstOrNull;
    if (p != null && mounted) widget.onPicked(p);
  }

  Future<void> _new() async {
    final p = await askPerson(context, title: widget.asked, action: 'Done');
    if (p != null && mounted) widget.onPicked(p);
  }
}

/// One circle of the row with a word below.
class _Spot extends StatelessWidget {
  const _Spot(this.word, this.onTap, {this.sign, this.face, this.on = false, this.said});
  final String word;
  final VoidCallback onTap;

  /// Either a sign or somebody.
  final IconData? sign;
  final Widget? face;
  final bool on;
  final String? said;

  static double widthOf(BuildContext context) => largeText(context) ? 94 : 68;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Said(
      selected: face == null ? null : on,
      inMutuallyExclusiveGroup: face == null ? null : true,
      label: said ?? word,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(3, 5, 3, 0),
        child: SizedBox(
          width: widthOf(context) - 6,
          child: RingTap(
            onTap: onTap,
            on: on,
            circle:
                face ??
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                  child: Icon(sign, size: 21),
                ),
            below: Padding(
              padding: const EdgeInsets.only(top: 9),
              child: OneLine(
                word,
                style: Type.tiny.copyWith(color: on ? c.ink : c.muted, fontWeight: on ? FontWeight.w600 : null),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sorted by [place], leaving equal ones in the order they came.
List<Picked> mergeSorted(List<Picked> all, int Function(Picked) place) => [
  for (final (_, p) in all.indexed.sorted((a, b) {
    final d = place(a.$2).compareTo(place(b.$2));
    return d != 0 ? d : a.$1 - b.$1;
  }))
    p,
];
