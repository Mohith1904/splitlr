import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/ui/kit.dart';

import 'app.dart';

/// The logo is drawn by the app, by the page while the site loads, and by every icon.
void main() {
  setUpAll(loadFonts);

  test('the film is there, in both shapes and for every browser', () {
    final names = RegExp(r"'(film/[a-z]+\.[0-9a-f]{8})'")
        .allMatches(File('web/film.js').readAsStringSync())
        .map((m) => m[1]!);
    expect(names, hasLength(2));
    for (final name in names) {
      for (final kind in ['webm', 'mp4']) {
        expect(File('web/$name.$kind').lengthSync(), inInclusiveRange(50000, 900000), reason: '$name.$kind');
      }
    }
  });

  testWidgets('the logo and all seven letters fill exactly the room they ask for', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Center(
          child: RepaintBoundary(key: key, child: const Wordmark(capitals: 60)),
        ),
      ),
    );
    final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final (width, height) = (box.size.width.ceil(), box.size.height.ceil());
    final dots = (await tester.runAsync(() async => (await box.toImage()).toByteData()))!;
    bool inked(int x, int y) => dots.getUint8((y * width + x) * 4 + 3) > 90;
    final columns = [for (var x = 0; x < width; x++) List.generate(height, (y) => y).any((y) => inked(x, y))];
    final rows = [for (var y = 0; y < height; y++) List.generate(width, (x) => x).any((x) => inked(x, y))];

    expect(columns.indexOf(true), lessThan(2));
    expect(columns.lastIndexOf(true), greaterThan(width - 4));
    expect(rows.indexOf(true), lessThan(2));
    expect(rows.lastIndexOf(true), greaterThan(height - 4));
    // The coin, then S, p, l, i, t, l and r, each with a little room around it.
    final parts = [for (var x = 1; x < width; x++) columns[x] && !columns[x - 1]].where((starts) => starts).length;
    expect(parts + (columns.first ? 1 : 0), 8);
  });

  test('it has the same outline everywhere', () {
    const halves = ['M15.966 1.322A8.04 8.04 0 0 0 9.452 15.953Z', 'M14.548 8.047A8.04 8.04 0 0 1 8.034 22.678Z'];
    const drawables = 'android/app/src/main/res/drawable';
    for (final file in [
      'web/index.html',
      'web/icons/mark.svg',
      'web/docs/logo.svg',
      for (final d in ['mark', 'ic_notification', 'ic_launcher_foreground', 'ic_launcher_monochrome'])
        '$drawables/$d.xml',
    ]) {
      // Android writes a comma between two numbers.
      final text = File(file).readAsStringSync().replaceAll(RegExp(r'(?<=\d),(?=\d)'), ' ');
      for (final half in halves) {
        expect(half.allMatches(text).length, 1, reason: '$half in $file');
      }
    }
    // The name is drawn once in the app, and once by the page in front of it.
    String outlines(String file) =>
        RegExp(r"'([MLHVQAZ][-MLHVQAZ\d. ]{12,})'").allMatches(File(file).readAsStringSync()).map((m) => m[1]).join();
    expect(outlines('web/film.js'), outlines('lib/ui/art.dart'));
    final docs = RegExp('d="([^"]+)"').allMatches(File('web/docs/logo.svg').readAsStringSync()).map((m) => m[1]!);
    expect(docs.skip(2).join(), outlines('lib/ui/art.dart'));
    // Both halves are the same, turned half a turn around the middle.
    final (a, b) = (MarkPainter.left.getBounds(), MarkPainter.right.getBounds());
    expect(a.left + b.right, moreOrLessEquals(24, epsilon: 0.05));
    expect(a.top + b.bottom, moreOrLessEquals(24, epsilon: 0.05));
  });

  for (final wide in const [360.0, 392.7, 430.0]) {
    testWidgets('has as much room after it as before it on a phone $wide wide', (tester) async {
      await openApp(tester, phone: Phone(Size(wide, 873)), demo: true, frames: 20);
      final name = tester.getRect(find.byType(Wordmark));
      // The picture itself, as it's painted: where the page ends beside the name.
      final view = tester.binding.renderViews.single;
      final layer = view.debugLayer! as OffsetLayer;
      final (width, dots) = (await tester.runAsync(() async {
        final image = await layer.toImage(view.paintBounds);
        final all = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final width = image.width;
        image.dispose();
        return (width, all!.buffer.asUint8List());
      }))!;
      final scale = width / wide;
      List<int> at(double x, double y) {
        final i = ((y * scale).round() * width + (x * scale).round()) * 4;
        return dots.sublist(i, i + 3);
      }

      final page = at(2, name.center.dy);
      double pictureAfter(double y) {
        var x = name.right + 2;
        while (at(x, y).toString() == page.toString()) {
          x += 0.5;
        }
        return x;
      }

      final gap = pictureAfter(name.center.dy) - name.right;
      expect(gap, closeTo(name.left, 2), reason: '${name.left} before it, $gap after it');
      expect(pictureAfter(name.top) - name.right, lessThan(name.left + 8));
      await closeApp(tester);
    });
  }
}
