// How often a bill gets a fitting category and picture, on titles written by
// people who never saw the word lists.
//
//   dart run tool/words/measure.dart            the score
//   dart run tool/words/measure.dart -v messy   and what goes wrong in one exam
//
// Words are only added while looking at half of the titles (--seen). The score that
// counts is the one on the others (--unseen), with all of the real ones in it.
import 'dart:convert';
import 'dart:io';

import 'package:splitlr/core/pictures.dart';

void main(List<String> args) {
  final show = args.contains('-v'), seen = args.contains('--seen'), unseen = args.contains('--unseen');
  final only = args.where((a) => !a.startsWith('-')).toList();
  final folder = Directory('${File(Platform.script.toFilePath()).parent.path}/exam');
  final catalog = json.decode(File('${folder.parent.path}/pictures.json').readAsStringSync()) as Map<String, Object?>;
  final mixes = catalog['mixes']! as Map<String, Object?>;
  Set<String> open(List<Object?> ps) => {
    for (final p in ps.cast<String>())
      if (p.startsWith('~')) ...((mixes[p.substring(1)]! as Map)['pictures'] as List).cast<String>() else p,
  };
  var all = 0, cats = 0;
  var pics = 0.0;
  final clock = Stopwatch()..start();
  for (final f in folder.listSync().whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path))) {
    final name = f.uri.pathSegments.last.replaceAll('.json', '');
    if (only.isNotEmpty && !only.contains(name)) continue;
    var n = 0, good = 0;
    var fit = 0.0;
    for (final (i, x) in (json.decode(f.readAsStringSync()) as List).cast<Map<String, Object?>>().indexed) {
      final mine = name != 'real' && i.isEven;
      if (seen && !mine || unseen && mine) continue;
      final title = x['t']! as String, wanted = (x['c']! as List).cast<String>(), fits = open(x['p']! as List);
      final look = lookAt(title);
      final category = look?.category ?? 'other', shown = look?.pictures ?? const ['other'];
      final right = wanted.contains(category), share = shown.where(fits.contains).length / shown.length;
      n++;
      if (right) good++;
      fit += share;
      if (show && (!right || share < 0.5)) {
        stdout.writeln(
          '${right ? '      ' : 'WRONG '} $title  ->  $category ${look?.target}   wanted ${wanted.join('/')} ${(x['p']! as List).join(',')}',
        );
      }
    }
    if (n == 0) continue;
    stdout.writeln(
      '${name.padRight(12)} $n titles   category ${(100 * good / n).toStringAsFixed(1)}%   picture ${(100 * fit / n).toStringAsFixed(1)}%',
    );
    all += n;
    cats += good;
    pics += fit;
  }
  stdout.writeln(
    '${'all'.padRight(12)} $all titles   category ${(100 * cats / all).toStringAsFixed(1)}%   picture ${(100 * pics / all).toStringAsFixed(1)}%   ${(clock.elapsedMicroseconds / all).round()} µs each',
  );
}
