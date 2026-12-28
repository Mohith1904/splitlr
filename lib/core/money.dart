/// Money is always held as a whole number of the currency's smallest unit
/// (paise for INR, cents for USD). Nothing in the app does arithmetic on
/// fractional rupees, so splits always add back up to the exact total.
library;

class Currency {
  const Currency(this.code, this.symbol, this.name, [this.decimals = 2]);

  final String code;
  final String symbol;
  final String name;
  final int decimals;

  int get unit => switch (decimals) {
    0 => 1,
    3 => 1000,
    _ => 100,
  };

  static const all = <Currency>[
    Currency('INR', '₹', 'Indian rupee'),
    Currency('USD', r'$', 'US dollar'),
    Currency('EUR', '€', 'Euro'),
    Currency('GBP', '£', 'British pound'),
    Currency('AED', 'AED', 'UAE dirham'),
    Currency('SGD', r'S$', 'Singapore dollar'),
    Currency('THB', '฿', 'Thai baht'),
    Currency('MYR', 'RM', 'Malaysian ringgit'),
    Currency('IDR', 'Rp', 'Indonesian rupiah', 0),
    Currency('VND', '₫', 'Vietnamese dong', 0),
    Currency('LKR', 'LKR', 'Sri Lankan rupee'),
    Currency('NPR', 'NPR', 'Nepalese rupee'),
    Currency('BDT', 'BDT', 'Bangladeshi taka'),
    Currency('BTN', 'BTN', 'Bhutanese ngultrum'),
    Currency('MVR', 'MVR', 'Maldivian rufiyaa'),
    Currency('PKR', 'PKR', 'Pakistani rupee'),
    Currency('JPY', '¥', 'Japanese yen', 0),
    Currency('CNY', 'CN¥', 'Chinese yuan'),
    Currency('HKD', r'HK$', 'Hong Kong dollar'),
    Currency('KRW', '₩', 'South Korean won', 0),
    Currency('TWD', r'NT$', 'New Taiwan dollar'),
    Currency('PHP', '₱', 'Philippine peso'),
    Currency('AUD', r'A$', 'Australian dollar'),
    Currency('NZD', r'NZ$', 'New Zealand dollar'),
    Currency('CAD', r'C$', 'Canadian dollar'),
    Currency('CHF', 'CHF', 'Swiss franc'),
    Currency('SEK', 'SEK', 'Swedish krona'),
    Currency('NOK', 'NOK', 'Norwegian krone'),
    Currency('DKK', 'DKK', 'Danish krone'),
    Currency('PLN', 'PLN', 'Polish zloty'),
    Currency('CZK', 'CZK', 'Czech koruna'),
    Currency('HUF', 'HUF', 'Hungarian forint', 0),
    Currency('TRY', '₺', 'Turkish lira'),
    Currency('ILS', '₪', 'Israeli shekel'),
    Currency('SAR', 'SAR', 'Saudi riyal'),
    Currency('QAR', 'QAR', 'Qatari riyal'),
    Currency('OMR', 'OMR', 'Omani rial', 3),
    Currency('KWD', 'KWD', 'Kuwaiti dinar', 3),
    Currency('BHD', 'BHD', 'Bahraini dinar', 3),
    Currency('EGP', 'EGP', 'Egyptian pound'),
    Currency('KES', 'KES', 'Kenyan shilling'),
    Currency('ZAR', 'R', 'South African rand'),
    Currency('MUR', 'MUR', 'Mauritian rupee'),
    Currency('GEL', '₾', 'Georgian lari'),
    Currency('KZT', '₸', 'Kazakhstani tenge'),
    Currency('AZN', '₼', 'Azerbaijani manat'),
    Currency('BRL', r'R$', 'Brazilian real'),
    Currency('MXN', r'MX$', 'Mexican peso'),
  ];

  static final _byCode = {for (final c in all) c.code: c};

  static Currency of(String code) => _byCode[code] ?? Currency(code, code, code);

  static bool isKnown(String code) => _byCode.containsKey(code);
}

String _group(String digits, {required bool indian}) {
  if (digits.length <= 3) return digits;
  final last = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final step = indian ? 2 : 3;
  final parts = <String>[];
  while (rest.length > step) {
    parts.insert(0, rest.substring(rest.length - step));
    rest = rest.substring(0, rest.length - step);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last';
}

const _indianGrouping = {'INR', 'NPR', 'PKR', 'BDT', 'LKR', 'BTN'};

/// The number alone, with grouping: `1,20,000` or `1,234.50`.
/// Decimals are dropped when they are all zero, unless [fixed] is set.
String formatNumber(int minor, String code, {bool fixed = false}) {
  final c = Currency.of(code);
  final abs = minor.abs();
  final whole = abs ~/ c.unit;
  final frac = abs % c.unit;
  final text = _group('$whole', indian: _indianGrouping.contains(code));
  if (c.decimals == 0 || (frac == 0 && !fixed)) return text;
  return '$text.${'$frac'.padLeft(c.decimals, '0')}';
}

/// `₹1,20,000`, `$12.50`, `AED 40`. Negative amounts get a true minus sign.
String formatMoney(int minor, String code, {bool fixed = false, bool plus = false}) {
  final c = Currency.of(code);
  final sign = minor < 0 ? '−' : (plus && minor > 0 ? '+' : '');
  final wordy = RegExp(r'[A-Za-z]$').hasMatch(c.symbol);
  return '$sign${c.symbol}${wordy ? '\u00A0' : ''}${formatNumber(minor, code, fixed: fixed)}';
}

/// Plain digits for putting back into a text field: `1234.50`, or `-200` for someone who had
/// less.
String editableAmount(int minor, String code) {
  if (minor == 0) return '';
  final c = Currency.of(code);
  final whole = '${minor < 0 ? '-' : ''}${minor.abs() ~/ c.unit}';
  final frac = minor.abs() % c.unit;
  return frac == 0 ? whole : '$whole.${'$frac'.padLeft(c.decimals, '0')}';
}

/// The same with its commas, for the big amount on a page: `1,234.50`.
String typedAmount(int minor, String code) => minor == 0 ? '' : formatNumber(minor, code);

/// Puts the commas where they belong in something that is being typed, a sum too:
/// `120000+80` becomes `1,20,000+80`.
String groupTyped(String text, String code) => text.replaceAllMapped(RegExp(r'\.[\d,]*|[\d,]+'), (m) {
  final digits = m[0]!.replaceAll(',', '');
  return digits.startsWith('.') ? digits : _group(digits, indian: _indianGrouping.contains(code));
});

/// The amount in a piece of text from elsewhere, like a message from a bank: `Rs. 1,250.00
/// debited on 3 Dec` has `1,250.00` in it, `A/C X1234 debited by 500.0` has `500.0`. One next
/// to a currency counts most, then one that was paid, then the first that stands alone. Null
/// when there is none.
String? amountIn(String text) {
  const number = r'(\d[\d,]*(?:\.\d+)?)', signs = r'₹|[$€£¥]', words = 'rs|inr|usd|eur|gbp|aed';
  for (final look in [
    '(?:$signs|(?:^|[^a-z])(?:$words))\\.?\\s*$number',
    '$number\\s*(?:$signs|(?:$words)(?![a-z]))',
    '(?:debited|credited|deducted|paid|sent|received|spent|amount|amt|total)[^0-9\\n]{1,20}?$number',
    '(?:^|[^a-z0-9.,/-])$number(?![0-9]*[a-z/-])',
    number,
  ]) {
    if (RegExp(look, caseSensitive: false).firstMatch(text) case final m?) return m[1];
  }
  return null;
}

/// Reads what someone typed into an amount box. Accepts grouping commas and
/// simple sums such as `120+80` or `1200/3`. Returns null when it isn't a
/// usable amount.
int? parseAmount(String input, String code) {
  final value = _evaluate(input);
  if (value == null || !value.isFinite) return null;
  final minor = (value * Currency.of(code).unit).round();
  return minor.abs() > 1e13 ? null : minor;
}

double? _evaluate(String input) {
  final s = input
      .replaceAll(RegExp(r'[,\s₹]'), '')
      .replaceAll('×', '*')
      .replaceAll('x', '*')
      .replaceAll('÷', '/')
      .replaceAll('−', '-');
  if (s.isEmpty || !RegExp(r'^[0-9.+\-*/]+$').hasMatch(s)) return null;
  final tokens = RegExp(r'\d+\.?\d*|\.\d+|[+\-*/]').allMatches(s).map((m) => m[0]!).toList();
  if (tokens.join() != s) return null;
  // A trailing operator means they are still typing, so ignore it.
  while (tokens.isNotEmpty && '+-*/'.contains(tokens.last)) {
    tokens.removeLast();
  }
  if (tokens.isEmpty) return null;
  final terms = <double>[];
  var sign = 1.0;
  var i = 0;
  if (tokens.first == '-' || tokens.first == '+') {
    sign = tokens.first == '-' ? -1 : 1;
    i = 1;
  }
  double? current;
  var op = '';
  for (; i < tokens.length; i++) {
    final t = tokens[i];
    final n = double.tryParse(t);
    if (n != null) {
      if (current == null) {
        current = n;
      } else if (op == '*') {
        current *= n;
      } else if (op == '/') {
        if (n == 0) return null;
        current /= n;
      } else {
        return null;
      }
      op = '';
    } else {
      if (current == null || op.isNotEmpty) return null;
      if (t == '+' || t == '-') {
        terms.add(sign * current);
        sign = t == '-' ? -1 : 1;
        current = null;
      } else {
        op = t;
      }
    }
  }
  if (current == null) return null;
  terms.add(sign * current);
  return terms.fold<double>(0, (a, b) => a + b);
}

/// Shares [total] out in proportion to [weights] so the parts add up exactly.
///
/// The units left over after rounding down go to the largest remainders. Ties
/// are broken by [seed], so it isn't always the same person who pays the extra
/// paisa when three people split ₹100.
Map<String, int> allocate(int total, Map<String, num> weights, {int seed = 0}) {
  final ids = weights.keys.where((k) => weights[k]! > 0).toList()..sort();
  if (ids.isEmpty) return {};
  final sum = ids.fold<double>(0, (a, k) => a + weights[k]!);
  final sign = total < 0 ? -1 : 1;
  final abs = total.abs();
  final out = <String, int>{};
  final rest = <String, double>{};
  var used = 0;
  for (final id in ids) {
    // As a decimal: two large whole numbers would run over.
    final exact = abs.toDouble() * weights[id]! / sum;
    // Guard against 32.9999999 where the true answer is 33.
    final near = exact.roundToDouble();
    final base = (exact - near).abs() < 1e-7 ? near.toInt() : exact.floor();
    out[id] = base;
    rest[id] = exact - base;
    used += base;
  }
  final n = ids.length;
  final order = List.generate(n, (i) => ids[(i + seed.abs()) % n]);
  final rank = {for (var i = 0; i < n; i++) order[i]: i};
  order.sort((a, b) {
    final d = rest[b]! - rest[a]!;
    if (d.abs() > 1e-9) return d > 0 ? 1 : -1;
    return rank[a]! - rank[b]!;
  });
  var left = abs - used;
  // Only with sums too large for a decimal to hold every unit of.
  final each = left ~/ n;
  if (each != 0) {
    for (final id in ids) {
      out[id] = out[id]! + each;
    }
    left -= each * n;
  }
  for (var i = 0; left != 0; i = (i + 1) % n) {
    out[order[i]] = out[order[i]]! + (left > 0 ? 1 : -1);
    left += left > 0 ? -1 : 1;
  }
  return {for (final id in ids) id: sign * out[id]!};
}

/// Converts between currencies with different numbers of decimals.
/// [rate] is how many units of [to] one unit of [from] buys.
int convertMinor(int minor, String from, String to, double rate) {
  if (from == to) return minor;
  return (minor * rate * Currency.of(to).unit / Currency.of(from).unit).round();
}
