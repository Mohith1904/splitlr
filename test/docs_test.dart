import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/core/balances.dart';
import 'package:splitlr/core/categories.dart';
import 'package:splitlr/core/figures.dart';
import 'package:splitlr/core/interest.dart';
import 'package:splitlr/core/money.dart';
import 'package:splitlr/core/pictures.dart';
import 'package:splitlr/ui/kit.dart';
import 'package:splitlr/ui/opening.dart';

import '../tool/docs/build.dart';

/// The docs say what is really so. Where one of these fails, either the docs or the code has
/// to change: see docs/changes.md.
void main() {
  String read(String path) => File(path).readAsStringSync();
  final docs = {for (final p in docPages) p.file: read('docs/${p.file}')};
  final design = docs['design.md']!, pages = docs['pages.md']!, code = docs['code.md']!, data = docs['data.md']!;

  /// The rows of tables whose first part is `like this`, by that word.
  Map<String, List<String>> rows(String text) => {
    for (final m in RegExp(r'^\| `([^`]+)` \|(.*)\|$', multiLine: true).allMatches(text))
      m[1]!: [for (final cell in m[2]!.split('|')) cell.trim().replaceAll('`', '')],
  };

  test('the pages on the website are made from the text as it is now', () {
    final made = buildDocs('.');
    for (final MapEntry(key: path, value: html) in made.entries) {
      final file = File('web/docs/$path');
      expect(
        file.existsSync() && file.readAsStringSync() == html,
        isTrue,
        reason: 'web/docs/$path is not up to date. Run: dart run tool/docs/build.dart',
      );
    }
    final there = Directory('web/docs').listSync(recursive: true).whereType<File>().map((f) => f.path);
    expect([
      for (final f in there)
        if (f.endsWith('.html') && !made.containsKey(f.replaceFirst(RegExp(r'^(\./)?web/docs/'), ''))) f,
    ], isEmpty);
    // Every text is a page, and every picture is shown somewhere.
    expect(
      Directory('docs').listSync().map((f) => f.uri.pathSegments.last).toSet(),
      docPages.map((p) => p.file).toSet(),
    );
    final all = made.values.join();
    expect([
      for (final f in Directory('web/docs/pictures').listSync().map((f) => f.uri.pathSegments.last))
        if (!all.contains('pictures/$f')) f,
    ], isEmpty);
  });

  test('a link that leads nowhere is noticed', () {
    final folder = Directory.systemTemp.createTempSync('docs');
    addTearDown(() => folder.deleteSync(recursive: true));
    Directory('${folder.path}/docs').createSync();
    void write(String start) {
      for (final p in docPages) {
        File('${folder.path}/docs/${p.file}').writeAsStringSync('# One\n\nTwo\n\n## Three four\n\nFive\n');
      }
      File('${folder.path}/docs/README.md').writeAsStringSync('# One\n\n$start\n');
    }

    write('[a](money.md#three-four)');
    expect(buildDocs(folder.path)['index.html'], contains('href="money/#three-four"'));
    for (final wrong in ['[a](money.md#five)', '[a](nothing.md)', '![a](../web/docs/pictures/none.webp)']) {
      write(wrong);
      expect(() => buildDocs(folder.path), throwsA(isA<DocProblem>()), reason: wrong);
    }
  });

  test('colours are the ones of the app', () {
    Map<String, Color> named(Palette p) => {
      'canvas': p.canvas, 'surface': p.surface, 'sunken': p.sunken, 'line': p.line, 'ink': p.ink, //
      'muted': p.muted, 'faint': p.faint, 'jade': p.jade, 'jadeSoft': p.jadeSoft, 'orange': p.orange,
      'orangeSoft': p.orangeSoft, 'own': p.own, 'ownSoft': p.ownSoft, 'chart': p.chart, 'chartSoft': p.chartSoft,
      'stage': p.stage, 'onInk': p.onInk, 'pick': p.pick, 'lift': p.lift,
    };
    String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    final light = named(Palette.light), dark = named(Palette.dark);
    // All of them, in case there is a new one.
    final fields = RegExp(r'required this\.(\w+)')
        .allMatches(read('lib/ui/theme.dart').split('class Palette').last.split('});').first);
    expect(fields.map((m) => m[1]), unorderedEquals(light.keys));
    final told = rows(design);
    for (final name in light.keys) {
      expect(told[name]?.take(2), [hex(light[name]!), hex(dark[name]!)], reason: name);
    }
    // The docs themselves wear them too.
    final css = read('web/docs/style.css').split('@media (prefers-color-scheme: dark)');
    for (final (sheet, colours) in [(css[0], light), (css[1], dark)]) {
      for (final m in RegExp(r'--([a-z-]+): (#[0-9A-F]{6});').allMatches(sheet)) {
        final name = m[1]!.replaceAllMapped(RegExp('-([a-z])'), (l) => l[1]!.toUpperCase());
        if (colours.containsKey(name)) expect(m[2], hex(colours[name]!), reason: 'style.css $name');
      }
    }
    // Words can be read on all three grounds.
    for (final p in [Palette.light, Palette.dark]) {
      for (final word in [p.ink, p.muted, p.faint, p.jade, p.orange, p.own]) {
        for (final ground in [p.canvas, p.surface, p.sunken]) {
          final (a, b) = (word.computeLuminance() + 0.05, ground.computeLuminance() + 0.05);
          expect(a > b ? a / b : b / a, greaterThanOrEqualTo(4.5), reason: '${hex(word)} on ${hex(ground)}');
        }
      }
    }
    expect(design, contains('at least 4.5 to 1'));
  });

  test('letters are as large as in the app', () {
    Map<String, double> sizes({required bool wide}) {
      final before = Type.wide;
      Type.wide = wide;
      final all = {
        'huge': Type.huge, 'headline': Type.headline, 'title': Type.title, 'amountBig': Type.amountBig, //
        'heading': Type.heading, 'amount': Type.amount, 'button': Type.button, 'strong': Type.strong,
        'body': Type.body, 'smallStrong': Type.smallStrong, 'small': Type.small, 'tiny': Type.tiny,
      };
      Type.wide = before;
      return all.map((name, style) => MapEntry(name, style.fontSize!));
    }

    final phone = sizes(wide: false), site = sizes(wide: true), told = rows(design);
    for (final name in phone.keys) {
      expect(told[name]?.take(2).map(double.parse), [phone[name], site[name]], reason: name);
    }
  });

  test('shapes, movement and the opening are as they say', () {
    for (final says in [
      '${Motion.enter.inMilliseconds / 1000} seconds to come, ${Motion.leave.inMilliseconds / 1000} to go',
      'cubic-bezier(${[Motion.curve.a, Motion.curve.b, Motion.curve.c, Motion.curve.d].map((n) => '$n'.replaceFirst(RegExp(r'\.0$'), '')).join(', ')})',
      'corners of ${corner.toInt()}, smaller things inside them ${smallCorner.toInt()}',
      'in ${(openingTakes.inMilliseconds / 1000).toStringAsFixed(1)} seconds the slices',
      'leans ${(lean.atan2(1) * 57.29578).round()} degrees',
    ]) {
      expect(design, contains(says));
    }
    expect(pages, contains('from ${siteFrom.toInt()} pixels on'));
    expect(pages, contains('${siteWidth ~/ 1000},${siteWidth.toInt() % 1000} for the whole site'));
  });

  test('every address is there, and none that is gone', () {
    final routes = RegExp(r"path: '([^']+)'").allMatches(read('lib/app/router.dart')).map((m) => m[1]!);
    final told = rows(pages).keys.map((a) => a.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => ':${m[1]}'));
    expect(told, unorderedEquals(routes));
  });

  test('every file of the code is explained, and none that is gone', () {
    final real = {
      for (final folder in ['lib', 'test'])
        for (final f in Directory(folder).listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('.dart')) f.uri.pathSegments.last,
    };
    final told = {for (final m in RegExp(r'`(?:[\w-]+/)*(\w+(?:\.g)?\.dart)`').allMatches(code)) m[1]!};
    expect(real.difference(told), isEmpty, reason: 'not in docs/code.md');
    expect(told.difference(real), isEmpty, reason: 'only in docs/code.md');
    // Whatever else is named has to be there as well.
    for (final MapEntry(key: name, value: text) in docs.entries) {
      for (final m in RegExp(
        r'(?<!branch )`((?:lib|test|web|tool|docs|landing|assets|android)/[\w./-]+)`',
      ).allMatches(text)) {
        // Left out of the repository on purpose.
        if (const {'android/splitlr.jks', 'android/key.properties'}.contains(m[1])) continue;
        expect(FileSystemEntity.typeSync(m[1]!), isNot(FileSystemEntityType.notFound), reason: '${m[1]} in $name');
      }
    }
  });

  test('every place in the database is explained', () {
    // The rules are nested the way the places are.
    final open = <String>[];
    final places = <String>{};
    for (final line in read('firestore.rules').split('\n')) {
      final match = RegExp(r'^( *)match /(\S+) \{').firstMatch(line);
      if (match == null) continue;
      final depth = match[1]!.length ~/ 2;
      open
        ..length = depth < open.length ? depth : open.length
        ..addAll(List.filled(depth - open.length, ''))
        ..add(match[2]!);
      places.add(open.where((p) => p.isNotEmpty).skip(1).join('/').replaceAll(RegExp(r'\{\w+\}'), '*'));
    }
    final told = {
      for (final m in RegExp(r'^((?:users|groups|codes|numbers)/\S+) ', multiLine: true).allMatches(data))
        m[1]!.replaceAll(RegExp(r'\{\w+\}'), '*'),
    };
    expect(places, isNotEmpty);
    for (final place in places) {
      // One rule for all the lists somebody has for themselves, and none for a number alone.
      if (const ['', 'users/*/*/*', 'numbers/*'].contains(place)) continue;
      expect(told, contains(place));
    }
    for (final list in ['people', 'loans', 'spends', 'photos', 'devices']) {
      expect(told, contains('users/*/$list/*'));
    }
  });

  test('numbers in the text are right', () {
    final all = docs.values.join('\n').replaceAll('**', '');
    final pictures = picturesByCategory.values.expand((l) => l).length;
    final covers = Directory('assets/art/covers').listSync().where((f) => f.path.endsWith('.webp')).length;
    for (final says in [
      '$pictures pictures in ${Category.all.length - 1} categories',
      'any of ${Currency.all.length} currencies',
      '$figureCount figures',
      '$covers come with the app',
      '${Terms.most(monthly: true).toInt()}% a month at most, or ${Terms.most(monthly: false).toInt()}% a year',
      "it's ${Terms.most(monthly: true, private: true).toInt()}% a month or ${Terms.most(monthly: false, private: true).toInt()}% a year",
    ]) {
      expect(all, contains(says));
    }
    // As many people as the fewest payments are really looked for among.
    expect(read('lib/core/balances.dart'), contains('exactLimit = 14'));
    expect(all, contains('Up to 14 people'));
    expect(simplifyDebts({'a': 1, 'b': -1}), hasLength(1));
  });

  test('nothing in them is only for a few', () {
    for (final MapEntry(key: name, value: text) in {...docs, 'the pages': buildDocs('.').values.join()}.entries) {
      expect(RegExp(r'[\w.+-]+@[\w-]+\.(com|in|org|net)\b').allMatches(text), isEmpty, reason: '$name: an address');
      expect(
        RegExp(r'claude\.ai|github_pat_|ghp_|AIza|-----BEGIN|/home/|/Users/').allMatches(text),
        isEmpty,
        reason: name,
      );
      // A mobile number, unless it's clearly made up.
      expect(
        RegExp(r'(?<!\d)[6-9]\d{4} ?\d{5}(?!\d)').allMatches(text).where((m) => !m[0]!.startsWith('98765')),
        isEmpty,
        reason: '$name: a number',
      );
    }
  });
}

extension on double {
  double atan2(double x) => Offset(x, this).direction;
}
