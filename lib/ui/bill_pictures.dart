import '../core/categories.dart';
import '../core/pictures.dart';
import 'kit.dart';

/// Asks for a picture, which settles the category as well. What fits [title]
/// comes first, then everything there is. Returns the picture's ID.
Future<String?> pickBillPicture(
  BuildContext context, {
  required String title,
  required String picture,
  BillLook? look,
}) => showSheet<String>(context, (_) => _PictureSheet(title: title, picture: picture, look: look), width: 560);

class _PictureSheet extends StatefulWidget {
  const _PictureSheet({required this.title, required this.picture, this.look});
  final String title, picture;
  final BillLook? look;

  @override
  State<_PictureSheet> createState() => _PictureSheetState();
}

class _PictureSheetState extends State<_PictureSheet> {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final searching = billKey(_query.text).isNotEmpty;
    final look = widget.look;
    final fits = look == null ? const <String>[] : {...look.pictures, ...look.also}.take(12).toList();
    // What fits comes first and needs no name, except for a screen reader.
    final sections = <(String, List<String>)>[
      if (searching)
        ('', findPictures(_query.text))
      else ...[
        if (fits.isNotEmpty) ('', fits),
        for (final k in Category.all) (k.label, picturesByCategory[k.id] ?? const []),
      ],
    ];
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(header: true, child: Text('Picture and category', style: Type.heading)),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hint: Text(
                  'Search',
                  semanticsLabel: 'Search pictures, such as biryani or petrol',
                  style: Type.body.copyWith(color: c.faint),
                ),
                prefixIcon: Icon(LucideIcons.search, size: 20, color: c.muted),
              ),
            ),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                if (searching && sections.single.$2.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                      child: Text('No picture for that', style: Type.body.copyWith(color: c.muted)),
                    ),
                  ),
                for (final (label, ids) in sections) ...[
                  SliverToBoxAdapter(
                    child: label.isNotEmpty
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(24, 18, 24, 6),
                            child: Semantics(
                              header: true,
                              child: Text(label, style: Type.smallStrong.copyWith(color: c.muted)),
                            ),
                          )
                        : Semantics(
                            header: !searching,
                            label: searching ? null : 'Fits “${widget.title.trim()}”',
                            child: const SizedBox(height: 14),
                          ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid.builder(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 64,
                        mainAxisExtent: 60,
                      ),
                      itemCount: ids.length,
                      itemBuilder: (_, i) =>
                          _Choice(ids[i], on: ids[i] == widget.picture, onTap: () => Navigator.of(context).pop(ids[i])),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.id, {required this.on, required this.onTap});
  final String id;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: on,
      label: '${pictureName(id)}, ${Category.of(categoryOfPicture(id)).label}',
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: on ? c.sunken : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: on ? BorderSide(color: c.ink, width: 2) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: PressPicture(
            grow: 1.18,
            onTap: onTap,
            child: Center(child: BillPic.of(id, size: 38)),
          ),
        ),
      ),
    );
  }
}
