import 'dart:typed_data';

import '../app/state.dart';
import 'kit.dart';

final photoProvider = FutureProvider.family<Uint8List?, (String owner, String id)>(
  (ref, key) => ref.watch(photosProvider).load(key.$1, key.$2),
);

/// The photo of a bill, which opens full screen. It's as wide as the tile it's in, or
/// small where it can be taken off again.
class PhotoStrip extends ConsumerWidget {
  const PhotoStrip({
    super.key,
    this.bytes,
    required this.owner,
    this.photoId,
    this.onRemove,
    this.label = 'Photo of the bill',
    this.reading = false,
  });

  /// A photo not saved yet.
  final Uint8List? bytes;
  final String owner;
  final String? photoId;
  final VoidCallback? onRemove;

  /// What it is, for a screen reader.
  final String label;

  /// Whether the text on it is being read right now.
  final bool reading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final loaded = bytes == null && photoId != null ? ref.watch(photoProvider((owner, photoId!))) : null;
    final data = bytes ?? loaded?.value;
    final missing = data == null && !(loaded?.isLoading ?? false);
    final wide = onRemove == null && !missing;
    final photo = Semantics(
      button: true,
      label: label,
      onTapHint: 'open',
      onTap: data == null ? null : () => grow<void>(context, (_) => _FullPhoto(data)),
      child: Press(
        onTap: data == null ? null : () => grow<void>(context, (_) => _FullPhoto(data)),
        child: Container(
          width: wide ? null : 64,
          height: wide ? null : 64,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: c.sunken, borderRadius: BorderRadius.circular(wide ? 0 : 8)),
          child: data != null
              // A bill is tall, and its top says the most.
              ? Image.memory(data, fit: BoxFit.cover, alignment: Alignment.topCenter)
              : missing
              ? Icon(LucideIcons.imageOff, color: c.faint)
              : const Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
        ),
      ),
    );
    if (wide) return AspectRatio(aspectRatio: 16 / 9, child: photo);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
      child: Row(
        children: [
          photo,
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Shimmer(
                on: reading,
                light: c.surface.withValues(alpha: 0.8),
                child: Text(
                  reading
                      ? 'Reading the bill'
                      : missing
                      ? "Photo isn't here yet"
                      : '',
                  style: Type.body,
                ),
              ),
            ),
          ),
          if (reading)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else if (onRemove != null)
            IconButton(icon: const Icon(LucideIcons.trash2, size: 19), tooltip: 'Remove photo', onPressed: onRemove),
        ],
      ),
    );
  }
}

class _FullPhoto extends StatelessWidget {
  const _FullPhoto(this.bytes);
  final Uint8List bytes;

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: AnnotatedRegion(value: barsFor(Brightness.dark), child: _page(context)),
  );

  Widget _page(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: InteractiveViewer(maxScale: 6, child: Center(child: Image.memory(bytes))),
      ),
      Positioned(
        top: 12,
        right: 12,
        child: SafeArea(
          child: IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
            icon: const Icon(LucideIcons.x),
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
    ],
  );
}
