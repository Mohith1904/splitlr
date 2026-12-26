/// Reads the spreadsheet Splitwise gives you from "Export as spreadsheet".
///
/// Splitwise exports each person's net effect per expense (what they paid minus
/// their share), not the two numbers separately. The balances can be rebuilt
/// exactly from that. Who-paid-what is exact when one person paid, which is
/// nearly always, and a sensible guess when several did.
library;

import 'dates.dart';
import 'money.dart';
import 'problem.dart';

class ImportedLine {
  const ImportedLine({
    required this.date,
    required this.title,
    required this.category,
    required this.currency,
    required this.amount,
    required this.paid,
    required this.owed,
    required this.isPayment,
  });

  final DateTime date;
  final String title;
  final String category;
  final String currency;
  final int amount;
  final Map<String, int> paid; // by column name
  final Map<String, int> owed;
  final bool isPayment;
}

class SplitwiseImport {
  const SplitwiseImport(this.people, this.lines, this.skipped);
  final List<String> people;
  final List<ImportedLine> lines;
  final int skipped;

  /// Currency used by most lines.
  String get currency {
    final count = <String, int>{};
    for (final l in lines) {
      count[l.currency] = (count[l.currency] ?? 0) + 1;
    }
    if (count.isEmpty) return 'INR';
    return count.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }
}

class ImportProblem implements Problem {
  const ImportProblem(this.message);
  @override
  final String message;
  @override
  String toString() => message;
}

List<List<String>> readCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  final s = text.replaceFirst('\uFEFF', '');
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (quoted) {
      if (c == '"' && i + 1 < s.length && s[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < s.length && s[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = [];
    } else {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
}

const _categoryMap = {
  'dining out': 'food', 'liquor': 'food', 'food and drink': 'food', 'groceries': 'groceries', //
  'taxi': 'transport', 'bus/train': 'transport', 'plane': 'transport', 'car': 'transport',
  'gas/fuel': 'transport', 'parking': 'transport', 'bicycle': 'transport', 'transportation': 'transport',
  'hotel': 'stay', 'rent': 'home', 'mortgage': 'home', 'furniture': 'home', 'household supplies': 'home',
  'maintenance': 'home', 'services': 'home', 'home': 'home', 'electricity': 'bills', 'heat/gas': 'bills',
  'water': 'bills', 'tv/phone/internet': 'bills', 'utilities': 'bills', 'trash': 'bills', 'cleaning': 'home',
  'insurance': 'bills', 'clothing': 'shopping', 'electronics': 'shopping', 'games': 'fun', 'movies': 'fun',
  'music': 'fun', 'sports': 'fun', 'entertainment': 'fun', 'gifts': 'gifts', 'medical expenses': 'health',
  'education': 'education', 'childcare': 'education', 'pets': 'other', 'general': 'other',
};

SplitwiseImport readSplitwise(String text) {
  final rows = readCsv(text);
  final head = rows.indexWhere(
    (r) => r.length >= 7 && r[0].trim().toLowerCase() == 'date' && r[3].trim().toLowerCase() == 'cost',
  );
  if (head < 0) throw const ImportProblem("This file isn't from Splitwise");
  final people = [for (final n in rows[head].skip(5)) n.trim()].where((n) => n.isNotEmpty).toList();
  if (people.length < 2) throw const ImportProblem('This file has fewer than two people');

  final lines = <ImportedLine>[];
  var skipped = 0;
  for (final r in rows.skip(head + 1)) {
    if (r.every((c) => c.trim().isEmpty)) continue;
    if (r.length < 5 + people.length) {
      skipped++;
      continue;
    }
    final title = r[1].trim();
    if (title.toLowerCase() == 'total balance') continue;
    final currency = r[4].trim().toUpperCase();
    final cost = parseAmount(r[3], currency);
    if (cost == null || cost <= 0 || !RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(r[0].trim())) {
      skipped++;
      continue;
    }
    final net = <String, int>{};
    for (var i = 0; i < people.length; i++) {
      final v = parseAmount(r[5 + i], currency) ?? 0;
      if (v != 0) net[people[i]] = v;
    }
    // Splitwise rounds each cell, so a row can be a paisa out. Put the
    // difference on the largest entry to keep the books balanced.
    final off = net.values.fold<int>(0, (a, b) => a + b);
    if (net.isEmpty || off.abs() > people.length) {
      skipped++;
      continue;
    }
    if (off != 0) {
      final big = net.entries.reduce((a, b) => b.value.abs() > a.value.abs() ? b : a).key;
      net[big] = net[big]! - off;
    }

    final plus = {
      for (final e in net.entries)
        if (e.value > 0) e.key: e.value,
    };
    final minus = {
      for (final e in net.entries)
        if (e.value < 0) e.key: -e.value,
    };
    final others = minus.values.fold<int>(0, (a, b) => a + b);
    // What the payers spent on themselves.
    final own = allocate(cost > others ? cost - others : 0, {for (final p in plus.keys) p: 1});
    final paid = {for (final p in plus.keys) p: plus[p]! + (own[p] ?? 0)};
    final owed = {
      ...minus,
      for (final e in own.entries)
        if (e.value > 0) e.key: e.value,
    };
    final cat = r[2].trim().toLowerCase();
    lines.add(
      ImportedLine(
        date: parseDay(r[0].trim()),
        title: title.isEmpty ? 'Imported bill' : title,
        category: _categoryMap[cat] ?? 'other',
        currency: currency,
        amount: paid.values.fold<int>(0, (a, b) => a + b),
        paid: paid,
        owed: owed,
        isPayment: cat == 'payment',
      ),
    );
  }
  if (lines.isEmpty) throw const ImportProblem('No bills in this file');
  return SplitwiseImport(people, lines, skipped);
}
