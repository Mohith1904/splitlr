/// Which little wooden figure stands for whom, for people without a photo.
library;

import 'dart:math' as math;

/// How many there are, numbered from 1.
const figureCount = 20;

/// The order they are handed out in.
const _order = [12, 4, 14, 1, 13, 2, 17, 16, 5, 15, 11, 19, 6, 9, 3, 20, 7, 8, 18, 10];

/// Figures go by name, so someone looks the same in every group.
String figureKey(String name) => name.trim().toLowerCase();

/// Keeps every figure already [given], and gives each new name the one it had
/// before it was saved. If that's taken it gets one that is used the least, so
/// friends look different for as long as possible.
Map<String, int> giveFigures(Map<String, int> given, Iterable<String> names) {
  final out = {...given};
  final uses = {for (final i in _order) i: 0};
  for (final i in given.values) {
    if (uses.containsKey(i)) uses[i] = uses[i]! + 1;
  }
  for (final name in names) {
    final key = figureKey(name);
    if (key.isEmpty || out.containsKey(key)) continue;
    final least = uses.values.reduce(math.min);
    final own = _byName(key);
    final pick = uses[own] == least ? own : _order.firstWhere((i) => uses[i] == least);
    out[key] = pick;
    uses[pick] = least + 1;
  }
  return out;
}

/// The figure of someone. A name nobody has given one yet always has the same.
int figureFor(String name, Map<String, int> given) {
  final key = figureKey(name);
  final set = given[key];
  return set != null && set >= 1 && set <= figureCount ? set : _byName(key);
}

/// The figure of a [name] that is only [typed] so far: one that is used the least, and the
/// same from then on, however many names follow.
int figureTyped(String name, Map<String, int> given, Map<String, int> typed) {
  final key = figureKey(name);
  if (key.isEmpty || given.containsKey(key)) return figureFor(name, given);
  return typed[key] ??= giveFigures({...given, ...typed}, [name])[key]!;
}

int _byName(String key) => 1 + key.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7fffffff) % figureCount;
