import '../app/state.dart';
import '../core/figures.dart';
import 'kit.dart';

/// Lets you pick which wooden figure stands for [name]. Only you see it.
Future<void> chooseFigure(BuildContext context, WidgetRef ref, String name, {String? title}) =>
    showSheet<void>(context, width: 520, (_) => _FigureSheet(name, title ?? 'A picture for ${name.split(' ').first}'));

class _FigureSheet extends ConsumerWidget {
  const _FigureSheet(this.name, this.title);
  final String name, title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final all = ref.watch(figuresProvider);
    final now = figureFor(name, all);
    return SheetBody(
      title: title,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final across = box.maxWidth > 420 ? 5 : 4;
            final size = (box.maxWidth - 10 * (across - 1)) / across;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 1; i <= figureCount; i++)
                  Semantics(
                    button: true,
                    selected: i == now,
                    label: 'Picture $i',
                    child: PressPicture(
                      onTap: () {
                        attempt(() => ref.read(ledgerProvider).setFigures({...all, figureKey(name): i}));
                        Navigator.pop(context);
                      },
                      child: Container(
                        width: size,
                        height: size,
                        padding: EdgeInsets.all(i == now ? 4 : 0),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: i == now ? Border.all(color: c.ink, width: 2.5) : null,
                        ),
                        child: Avatar(name, figure: i, size: size),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Text('Only you see this.', style: Type.small.copyWith(color: c.muted)),
        const SizedBox(height: 4),
      ],
    );
  }
}
