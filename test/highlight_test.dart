import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/ui/kit.dart';
import 'package:splitlr/ui/shell.dart';

import 'app.dart';

/// What the mouse is on may light up, but only in a shape that was there before: a tile, a
/// pill or a row from edge to edge. Words get a line, signs and pictures move.
void main() {
  setUpAll(loadFonts);

  const size = Size(460, 1500);
  late ui.Image before;

  /// The page as it is, one pixel for each.
  Future<(ui.Image, ByteData)> look(WidgetTester tester) async {
    final layer = tester.binding.renderViews.single.debugLayer! as OffsetLayer;
    final scale = tester.view.devicePixelRatio;
    return (await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & size * scale, pixelRatio: 1 / scale);
      return (image, (await image.toByteData())!);
    }))!;
  }

  int apart(ByteData a, ByteData b, int x, int y, [int? x2]) {
    final i = (y * before.width + x) * 4, j = (y * before.width + (x2 ?? x)) * 4;
    return [for (var c = 0; c < 3; c++) (a.getUint8(i + c) - b.getUint8(j + c)).abs()].reduce(math.max);
  }

  testWidgets('no highlight is a box or a blob of its own', (tester) async {
    final all = await openApp(tester, phone: const Phone(size, bars: false), demo: true);
    String id(String path, String name) => all.entries
        .firstWhere(
          (e) => e.key.startsWith(path) && e.value['name'] == name && e.key.split('/').length == path.split('/').length,
        )
        .key
        .split('/')
        .last;
    final goa = id('groups/', 'Goa trip'), ravi = id('users/local/people/', 'Ravi Kumar');
    final router = GoRouter.of(tester.element(find.byType(Shell)));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    addTearDown(mouse.removePointer);

    var looked = 0;
    final wrong = <String>[];
    for (final path in ['/friends', '/people/p-$ravi', '/groups/$goa', '/groups/$goa/settings', '/spending']) {
      await mouse.moveTo(const Offset(1, 1));
      router.go(path);
      await settle(tester);
      final (image, rest) = await look(tester);
      before = image;
      for (final e in find.byWidgetPredicate((w) => w is InkResponse && w.onTap != null).evaluate().toList()) {
        final box = e.renderObject! as RenderBox;
        final at = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
        final hits = HitTestResult();
        tester.binding.hitTestInView(hits, at.center, tester.view.viewId);
        if (!(Offset.zero & size).contains(at.center) || !hits.path.any((h) => h.target == box)) continue;
        await mouse.moveTo(at.center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 320));
        final (_, lit) = await look(tester);
        looked++;
        // What changed, and how much of it.
        var left = before.width, top = before.height, right = -1, bottom = -1, many = 0;
        for (var y = 0; y < before.height; y++) {
          for (var x = 0; x < before.width; x++) {
            if (apart(rest, lit, x, y) < 3) continue;
            (left, right, top, bottom) = (math.min(left, x), math.max(right, x), math.min(top, y), math.max(bottom, y));
            many++;
          }
        }
        final wide = right - left + 1, high = bottom - top + 1;
        // Lines, signs and pictures aren't filled from side to side.
        if (wide < 20 || high < 20 || many < wide * high * 0.75) continue;
        // On both sides there has to be an edge already: another colour, or an outline.
        final middle = (top + bottom) ~/ 2;
        int edge(int x, int out) => x + 4 * out < 0 || x + 4 * out >= before.width
            ? 99
            : [for (var i = -2; i < 4; i++) apart(rest, rest, x - i * out, middle, x + 4 * out)].reduce(math.max);
        if (math.min(edge(left, -1), edge(right, 1)) < 4) {
          wrong.add('$path: ${at.width.round()} x ${at.height.round()} at ${at.topLeft}');
        }
      }
    }
    expect(looked, greaterThan(45));
    expect(wrong, isEmpty);
    await closeApp(tester);
  });

  testWidgets('words get a line that grows, and it leaves again', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: TextButton(onPressed: () {}, child: const Text('Cancel')),
          ),
        ),
      ),
    );
    double line() => tester.widget<Lined>(find.byType(Lined)).near ? 1 : 0;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    expect(find.byType(Lined), isNot(paints..line()));
    await mouse.moveTo(tester.getCenter(find.text('Cancel')));
    await tester.pumpAndSettle();
    expect(line(), 1);
    expect(find.byType(Lined), paints..line());
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(find.byType(Lined), isNot(paints..line()));
  });
}
