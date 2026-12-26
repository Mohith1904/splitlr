/// Makes sense of the text on a photographed bill.
///
/// Text recognition gives back scattered pieces of text with positions. This
/// puts them back into rows, then decides which rows are items, which are tax,
/// tip or discount, and which is the total.
library;

import 'dart:math' as math;

import 'dates.dart';
import 'money.dart';
import 'split.dart';

/// A piece of recognised text and where it sat on the page.
class TextPiece {
  const TextPiece(this.text, this.left, this.top, this.right, this.bottom);
  final String text;
  final double left, top, right, bottom;

  double get height => bottom - top;
  double get middle => (top + bottom) / 2;
}

class BillGuess {
  const BillGuess({
    required this.items,
    required this.extras,
    required this.total,
    required this.shop,
    required this.date,
  });

  final List<BillItem> items;
  final BillExtras extras;

  /// The total printed on the bill, if one was found.
  final int? total;
  final String? shop;
  final DateTime? date;

  int get sum => items.fold<int>(0, (a, i) => a + i.amount) + extras.total;

  /// How far the items and extras are from the printed total.
  int get gap => total == null ? 0 : total! - sum;
}

/// Rebuilds rows from loose pieces: anything that overlaps vertically by more
/// than half its height is on the same line.
List<String> joinRows(List<TextPiece> pieces) {
  final sorted = [...pieces]..sort((a, b) => a.middle.compareTo(b.middle));
  final rows = <List<TextPiece>>[];
  for (final p in sorted) {
    List<TextPiece>? home;
    for (final row in rows.reversed.take(4)) {
      final last = row.last;
      final overlap = math.min(p.bottom, last.bottom) - math.max(p.top, last.top);
      if (overlap > 0.5 * math.min(p.height, last.height)) {
        home = row;
        break;
      }
    }
    if (home != null) {
      home.add(p);
    } else {
      rows.add([p]);
    }
  }
  return [
    for (final row in rows) (row..sort((a, b) => a.left.compareTo(b.left))).map((p) => p.text.trim()).join('   '),
  ];
}

final _number = RegExp(r'(?:₹|rs\.?|inr|[$€£])?\s*(-?\d[\d,]*(?:\.\d{1,3})?)', caseSensitive: false);

/// Numbers at the end of a row, in order: quantity, rate, amount.
(String, List<double>) _columns(String row) {
  var rest = row.trimRight();
  final nums = <double>[];
  while (true) {
    final m = RegExp(
      r'(?:^|[\s:=x×@*])(-?\s?(?:₹|rs\.?|inr|[$€£])?\s*-?\d[\d,]*(?:\.\d{1,3})?)\s*(?:/-)?\s*$',
      caseSensitive: false,
    ).firstMatch(rest);
    if (m == null) break;
    final v = double.tryParse(_number.firstMatch(m[1]!)![1]!.replaceAll(',', ''));
    if (v == null) break;
    nums.insert(0, v);
    rest = rest.substring(0, m.start).trimRight();
    if (nums.length == 4) break;
  }
  return (rest.trim(), nums);
}

/// Recognition often reads 0 as O and 1 as l inside prices.
String _fixDigits(String row) => row
    .replaceAllMapped(RegExp(r'(?<=\d)[oO](?=[\d.,]|$|\s)'), (_) => '0')
    .replaceAllMapped(RegExp(r'(?<=[\d.,])[lI](?=\d|$|\s)'), (_) => '1')
    .replaceAllMapped(RegExp(r'(\d)\s*\.\s*(\d{2})(?!\d)'), (m) => '${m[1]}.${m[2]}')
    .replaceAllMapped(RegExp(r'(\d),(\d{2})(?=\s|$)(?!,)'), (m) => '${m[1]}.${m[2]}');

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

/// The column titles above the items.
final _heading = _re(
  r'^\W*(?:item|description|particulars|product|name|dish|qty|sr|sl|s\.?\s?no|no)\b.*(?:qty|quantity|rate|price|amount|amt|value)',
);

/// Details of the bill itself. These sit above the items, or below the total.
final _about = _re(
  r'gstin|\bgst\s*(?:no|reg|number)\b|fssai|invoice|\bbill\s*(?:no|of|date)\b|\border\s*(?:no|id|#)|\breceipt\s*no|\btable\b|\btoken\b|'
  r'cashier|waiter|steward|\bserver\b|customer|address|www\.|\w@[a-z]|\.com\b|\bpax\b|^\W*covers?\b|'
  r'^\W*(?:bill|order|receipt|ref|txn|counter)\b\W*(?:no|id)?\W*\d|'
  r'\b(?:ph(?:one)?|mob(?:ile)?|tel|contact)\b\D{0,12}\d{4}|\bdate\b(?:\W*(?:and)?\W*time\b)?\W*\d|\btime\b\W*\d|'
  r'^\W*(?:[a-z]{3,9}\W+)?\d{1,2}[/\-. ](?:\d{1,2}|[a-z]{3,9})[/\-., ]+\d{2,4}\W*(?:\d{1,2}:\d{2}(?::\d{2})?)?\s*(?:[ap]\.?m\.?)?\W*$',
);

/// Other rows that are never an item, wherever they are.
final _aside = _re(
  r'\bkot\b|^\W*(?:hsn|sac|rate|volume|density|nozzle|pump)\b|\bthank|visit\s*(?:us|again)|^\W*welcome\s*to\b|'
  r'^\W*(?:payment|paid|cash|card|credit|debit|upi|gpay|phonepe|paytm|visa|mastercard|rupay|change|tender\w*|you\s*saved?)\b',
);

/// Titles that are printed where a shop's name could be.
final _notShop = _re(r'^\W*(?:bill|receipt|estimate|quotation|original|duplicate|copy|(?:your\s*)?order|summary)\b');

final _subtotal = _re(
  r'sub\s*-?\s*total|item\s*total|total\s*(?:qty|items?|quantity|covers|pax|guests|nos|pcs|points?|units?)\b|\bitems\b\W*\d|^\W*(?:qty|pcs)\b\W*\d|taxable|\bgross\b|food\s*total|\bmrp\b',
);
final _total = _re(
  r'\bgrand\s*total|\bnet\s*(?:amt|amount|total|payable|bill)|amount\s*(?:payable|due)|bill\s*(?:total|amount)|\bto\s*pay\b|\btotal\b|balance\s*due|^\W*(?:net|amount|amt|sale)\W*(?:rs|inr)?\W*$',
);
final _plainTotal = _re(r'^\W*(?:total|amount|amt|sale)\W*(?:amt|amount|bill|rs|inr)?\W*$');
final _totalTax = _re(r'total\s*(?:gst|tax(?:es)?|vat)\b|\b(?:gst|tax(?:es)?|vat)\s*total');
final _strongTotal = _re(r'grand|\bnet\b|payable|\bto\s*pay\b|\bdue\b');
// "VAT 69" is a whisky.
final _tax = _re(r'\b[csiu]?\s?gst\b|\bvat\b(?!\s*69)|\btax(?:es)?\b|\bcess\b|[cs]\.gst');
final _rounding = _re(r'\bround(?:ing|ed)?\s*-?\s*off\b|\brounding\b|\br/off\b');
final _service = _re(
  r'\bserv(?:ice)?s?\.?\s*(?:ch\w*|fees?|crg)\b|^\W*service\b\W*(?:@|\d|$)|\bs\.?\s?c\b|packing|packaging|delivery|platform|handling|convenience|\bsurge\b',
);
final _tip = _re(r'\btips?\b|gratuity');
final _discount = _re(r'discount|\bdisc\b|\boff\b|coupon|promo|savings?|voucher');

BillGuess readBill(List<String> lines, String currency, {DateTime? now}) {
  final unit = Currency.of(currency).unit;
  int minor(double v) => (v * unit).round();

  // Items, and whether each could be part of an address instead: "Goa 403516".
  final found = <(BillItem, bool)>[];
  var started = false; // the column titles have been passed
  var ended = false; // the subtotal, tax or total has been reached
  var decimals = false; // prices are printed with decimals
  var tax = 0, service = 0, tip = 0, discount = 0;
  int? total;
  double? grand;
  DateTime? date;
  String? shop;
  String? waiting; // words whose number is on the next line
  var sawTotal = false;
  int letters(String s) => RegExp(r'\p{L}', unicode: true).allMatches(s).length;

  for (final raw in lines) {
    final row = _fixDigits(raw.replaceAll('\t', '   ').trim());
    if (row.isEmpty) continue;
    date ??= _findDate(row, now);
    final (words, nums) = _columns(row);
    final before = waiting;
    waiting = null;

    if (nums.isEmpty && !row.contains(RegExp(r'\d')) && _heading.hasMatch(row)) {
      // Whatever came before the first titles was not an item.
      if (!started) found.clear();
      started = true;
      continue;
    }
    if (!_total.hasMatch(words)) {
      if (_about.hasMatch(row)) {
        if (!started && !ended) found.removeWhere((f) => f.$2);
        continue;
      }
      if (_aside.hasMatch(row)) {
        waiting = before;
        continue;
      }
    }
    if (nums.isEmpty) {
      if (letters(row) < 3) continue;
      if (shop == null && !_notShop.hasMatch(row)) {
        shop = _calm(_tidy(row));
      } else {
        waiting = _tidy(row);
      }
      continue;
    }

    final name = letters(words) < 2 && before != null ? before : words;
    final amount = nums.last;
    // Order matters: "service tax" is tax, "total discount" is a discount and
    // "subtotal" must not be taken for the total.
    if (_subtotal.hasMatch(name) || _subtotal.hasMatch(row)) {
      ended = true;
      continue;
    }
    final rounding = _rounding.hasMatch(name);
    if (_discount.hasMatch(name) && !rounding) {
      discount += minor(amount.abs());
      ended = true;
      continue;
    }
    if (_totalTax.hasMatch(name)) {
      // Says again what the tax rows above it said.
      if (tax == 0) tax = minor(amount);
      ended = true;
      continue;
    }
    if (_total.hasMatch(name)) {
      final strong = _strongTotal.hasMatch(name);
      if (total == null ||
          strong && amount > (grand ?? 0) ||
          grand == null && _plainTotal.hasMatch(name) && minor(amount) > total) {
        total = minor(amount);
        if (strong) grand = amount;
      }
      sawTotal = ended = true;
      continue;
    }
    if (_tax.hasMatch(name)) {
      tax += minor(amount);
      ended = true;
      continue;
    }
    if (_tip.hasMatch(name)) {
      tip += minor(amount);
      ended = true;
      continue;
    }
    if (rounding || _service.hasMatch(name)) {
      service += minor(amount);
      ended = true;
      continue;
    }

    // Shops print the tax code of the item too: "0401 Amul Taaza", "Naan HSN:2106".
    var label = _tidy(name.replaceAll(_re(r'\b(?:hsn|sac)\b\W*\d+|^\W*\d{4,8}\s+(?=[a-z])'), ''));
    if (sawTotal || amount <= 0 || letters(label) < 2) continue;

    var qty = 1;
    if (nums.length >= 2) {
      final q = _quantity(nums);
      if (q != null) qty = q;
    }
    final lead = RegExp(r'^(\d{1,2})\s*[x×]\s*(.+)$', caseSensitive: false).firstMatch(label);
    final tail = RegExp(r'^(.+?)\s*[x×]\s*(\d{1,2})$', caseSensitive: false).firstMatch(label);
    if (lead != null) {
      qty = int.parse(lead[1]!);
      label = lead[2]!;
    } else if (tail != null) {
      qty = int.parse(tail[2]!);
      label = tail[1]!;
    } else {
      // "1 Paneer Tikka" or "3. Butter Naan": a serial number or a quantity.
      final n = RegExp(r'^(\d{1,2})[.)]?\s+(\p{L}.*)$', unicode: true).firstMatch(label);
      if (n != null) {
        final v = int.parse(n[1]!);
        final isSerial = v == found.length + 1 && nums.length >= 2;
        if (!isSerial && qty == 1 && v > 0 && nums.length == 1) qty = v;
        label = n[2]!;
      }
    }
    if (RegExp(r'\d\.\d\d\b').hasMatch(row)) decimals = true;
    final plain = !_re(r'\d[.,]\d|[₹$€£@×]|\brs\b|/-').hasMatch(row);
    found.add((BillItem(name: _calm(label), amount: minor(amount), qty: qty.clamp(1, 99)), plain));
  }

  // Nothing costs more than the whole bill did before the discount. If that is
  // true of every row, though, it's the total that was misread. A plain
  // six-digit number is a PIN code, unless the total says otherwise.
  final most = total == null ? null : total + discount;
  bool tooMuch((BillItem, bool) f) => f.$2 && most != null && f.$1.amount > most;
  bool pin((BillItem, bool) f) =>
      f.$2 &&
      f.$1.amount >= minor(100000) &&
      f.$1.amount < minor(1000000) &&
      (most == null ? decimals : f.$1.amount > most);
  found.removeWhere(pin);
  if (!found.every(tooMuch)) found.removeWhere(tooMuch);

  return BillGuess(
    items: [for (final f in found) f.$1],
    extras: BillExtras(tax: tax, service: service, tip: tip, discount: discount),
    total: total,
    shop: shop,
    date: date,
  );
}

/// Finds the quantity by checking which column times the rate gives the amount.
int? _quantity(List<double> nums) {
  final amount = nums.last;
  final before = nums.sublist(0, nums.length - 1);
  for (final q in before) {
    if (q != q.roundToDouble() || q < 1 || q > 99) continue;
    for (final rate in before) {
      if (identical(q, rate) && before.length > 1) continue;
      if ((q * rate - amount).abs() < 0.011) return q.toInt();
    }
  }
  if (before.length == 1) {
    final q = before.first;
    if (q == q.roundToDouble() && q >= 1 && q <= 20) return q.toInt();
  }
  return null;
}

String _tidy(String s) =>
    s.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[\s.\-:*•|_]+|[\s.\-:*•|_@x×]+$'), '').trim();

/// "SEA BREEZE CAFE" reads better as "Sea Breeze Cafe". Short words with no
/// vowel, like KFC, stay as they are.
String _calm(String s) => s != s.toUpperCase() || s == s.toLowerCase()
    ? s
    : s.replaceAllMapped(RegExp(r"(?<![A-Za-z0-9'])[A-Z][A-Z']*"), (m) {
        final word = m[0]!;
        return word.length <= 3 && !word.contains(RegExp('[AEIOUY]'))
            ? word
            : word[0] + word.substring(1).toLowerCase();
      });

DateTime? _findDate(String row, DateTime? now) {
  final m = RegExp(r'(?<!\d)(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4}|\d{2})(?!\d)').firstMatch(row);
  if (m != null) {
    var y = int.parse(m[3]!);
    if (y < 100) y += 2000;
    return _valid(y, int.parse(m[2]!), int.parse(m[1]!), now);
  }
  final w = RegExp(r'(?<!\d)(\d{1,2})[\s\-]([A-Za-z]{3})[a-z]*[\s\-,]+(\d{4}|\d{2})(?!\d)').firstMatch(row);
  if (w != null) {
    final mon = months.indexWhere((x) => x.toLowerCase() == w[2]!.toLowerCase());
    var y = int.parse(w[3]!);
    if (y < 100) y += 2000;
    if (mon >= 0) return _valid(y, mon + 1, int.parse(w[1]!), now);
  }
  return null;
}

DateTime? _valid(int y, int m, int d, DateTime? now) {
  if (m < 1 || m > 12 || d < 1 || d > DateTime(y, m + 1, 0).day) return null;
  final date = DateTime(y, m, d);
  final t = dayOf(now ?? timeNow());
  return date.isAfter(addDays(t, 1)) || date.year < t.year - 5 ? null : date;
}
