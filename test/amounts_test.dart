import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/core/money.dart';
import 'package:splitlr/ui/kit.dart';

/// Types into a box one key at a time: digits and signs, `<` for backspace,
/// `>` for delete, `(` and `)` for moving left and right.
String type(String keys, {String currency = 'INR'}) {
  const cursor = '|';
  var v = TextEditingValue.empty;
  for (final k in keys.split('')) {
    final at = v.selection.end < 0 ? v.text.length : v.selection.end;
    final next = switch (k) {
      '(' => v.copyWith(selection: TextSelection.collapsed(offset: at - 1)),
      ')' => v.copyWith(selection: TextSelection.collapsed(offset: at + 1)),
      '<' => TextEditingValue(
        text: v.text.replaceRange(at - 1, at, ''),
        selection: TextSelection.collapsed(offset: at - 1),
      ),
      '>' => TextEditingValue(
        text: v.text.replaceRange(at, at + 1, ''),
        selection: TextSelection.collapsed(offset: at),
      ),
      _ => TextEditingValue(
        text: v.text.replaceRange(at, at, k),
        selection: TextSelection.collapsed(offset: at + 1),
      ),
    };
    v = k == '(' || k == ')' ? next : GroupedInput(currency).formatEditUpdate(v, amountInput.formatEditUpdate(v, next));
  }
  return v.text.replaceRange(v.selection.end, v.selection.end, cursor);
}

void main() {
  test('commas arrive while you type', () {
    expect(type('5000'), '5,000|');
    expect(type('120000'), '1,20,000|');
    expect(type('120000', currency: 'USD'), '120,000|');
    expect(type('1,200'), '1,200|', reason: 'typed with its comma');
    expect(type('1234.5678'), '1,234.5678|');
    expect(type('.5000'), '.5000|');
    expect(type('12000+8000'), '12,000+8,000|');
    expect(type('12000/3'), '12,000/3|');
  });
  test('the cursor stays with its digit', () {
    expect(type('5000(((('), '5|,000');
    expect(type('5000((((1'), '51|,000', reason: 'typed after the 5');
    expect(type('50000((<'), '5,0|00');
    expect(type('5000<'), '500|');
    expect(type('5000((('), '5,|000');
    expect(type('5000(((<'), '|000', reason: 'backspace on the comma takes the 5');
    expect(type('5000((((>'), '5|00', reason: 'delete on the comma takes the 0');
    expect(type('5000<<<<'), '|');
  });
  test('what is typed means the same with and without commas', () {
    for (final t in ['5000', '120000.5', '.5', '1200/3', '100+50*2', '9999999', '12000-', '0.05']) {
      expect(parseAmount(groupTyped(t, 'INR'), 'INR'), parseAmount(t, 'INR'), reason: t);
    }
    for (final n in [1, 99, 100, 99900, 100000, 12000050, 123456789]) {
      expect(parseAmount(typedAmount(n, 'INR'), 'INR'), n);
      expect(typedAmount(n, 'INR'), groupTyped(editableAmount(n, 'INR'), 'INR'));
    }
  });

  test('something pasted comes down to its amount', () {
    String paste(String words, {String into = ''}) {
      final old = TextEditingValue(
        text: into,
        selection: TextSelection.collapsed(offset: into.length),
      );
      final now = TextEditingValue(
        text: into + words,
        selection: TextSelection.collapsed(offset: into.length + words.length),
      );
      return const GroupedInput('INR').formatEditUpdate(old, amountInput.formatEditUpdate(old, now)).text;
    }

    expect(
      {
        for (final words in [
          'Rs. 1,250.00 debited on 3 Dec',
          'Rs.500',
          'Paid ₹899 to Ravi for 2 tickets',
          '2 tickets, INR 900',
          '₹5,000/-',
          '750 rs only',
          '3 orders 40.50',
          'Dear UPI user A/C X1234 debited by 500.0 on date 23Dec26 trf to RAVI Refno 635800112233',
          'A/C no. 99887766 credited 2,300 on 3/12',
          'Paid to Ravi 650',
          r'$12.50',
          'hello',
          // Sums and plain numbers stay as they are.
          '1200+300',
          '1,20,000',
          ' 640 ',
        ])
          words: paste(words),
      },
      {
        'Rs. 1,250.00 debited on 3 Dec': '1,250.00',
        'Rs.500': '500',
        'Paid ₹899 to Ravi for 2 tickets': '899',
        '2 tickets, INR 900': '900',
        '₹5,000/-': '5,000',
        '750 rs only': '750',
        '3 orders 40.50': '3',
        'Dear UPI user A/C X1234 debited by 500.0 on date 23Dec26 trf to RAVI Refno 635800112233': '500.0',
        'A/C no. 99887766 credited 2,300 on 3/12': '2,300',
        'Paid to Ravi 650': '650',
        r'$12.50': '12.50',
        'hello': '',
        '1200+300': '1,200+300',
        '1,20,000': '1,20,000',
        ' 640 ': '640',
      },
    );
    expect(paste('Rs. 20', into: '100+'), '100+20');
  });

  test('pasting the same number again keeps all of it', () {
    TextEditingValue over(String all, String words) {
      final old = TextEditingValue(
        text: all,
        selection: TextSelection(baseOffset: 0, extentOffset: all.length),
      );
      final now = TextEditingValue(
        text: words,
        selection: TextSelection.collapsed(offset: words.length),
      );
      return const GroupedInput('INR').formatEditUpdate(old, amountInput.formatEditUpdate(old, now));
    }

    expect(over('1,039', '1039').text, '1,039');
    expect(over('1,039', 'Rs. 1039/-').text, '1,039');
    expect(over('3,500', '3500').text, '3,500');
    expect(over('3,500', '7').text, '7');
  });
}
