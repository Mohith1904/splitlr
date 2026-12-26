import 'package:flutter_test/flutter_test.dart';
import 'package:splitlr/core/numbers.dart';

void main() {
  test('one number, however it was written', () {
    for (final written in [
      '9876543210',
      '98765 43210',
      '98765-43210',
      '098765 43210',
      '+91 98765 43210',
      '+91 098765 43210',
      '+91-98765-43210',
      '919876543210',
      '0091 98765 43210',
      // As Android's contacts sometimes hand it over, with marks for the direction of writing.
      '\u202a+91 98765 43210\u202c',
      '\u200e98765\u00a043210',
    ]) {
      expect(fullNumber(written), '+919876543210', reason: written);
    }
  });

  test('what is not a mobile number finds nobody', () {
    for (final written in [
      null,
      '',
      '   ',
      'abc',
      '12345',
      '022 2345 6789',
      '1234567890',
      '98765 4321',
      '987654321012',
    ]) {
      expect(fullNumber(written), isNull, reason: '$written');
    }
    // India's codes for calls and numbers with another ending are no use either.
    expect(fullNumber('+91 12345 67890'), isNull);
    expect(fullNumber('+91'), isNull);
    expect(fullNumber('+0 123 456 7890'), isNull);
  });

  test('from abroad, with the code or as people there write it', () {
    expect(fullNumber('+44 7911 123456'), '+447911123456');
    expect(fullNumber('+44 (0)7911 123456'), '+447911123456');
    expect(fullNumber('0044 7911 123456'), '+447911123456');
    expect(fullNumber('+1 (415) 555-0132'), '+14155550132');
    // Somebody in London has a friend's number the way it's dialled there.
    expect(fullNumber('07911 123456', mine: '+447700900123'), '+447911123456');
    expect(fullNumber('(415) 555-0132', mine: '+12125550100'), '+14155550132');
    // And one in India, with its code.
    expect(fullNumber('+91 98765 43210', mine: '+447700900123'), '+919876543210');
    // Yours being Indian changes nothing.
    expect(fullNumber('98765 43210', mine: '+919800000001'), '+919876543210');
    expect(fullNumber('12', mine: '+447700900123'), isNull);
  });

  test('says what is wrong with a number', () {
    expect(numberProblem(' '), 'Enter your number');
    expect(numberProblem('98765'), 'Enter 10 digits. From abroad, start with +');
    expect(numberProblem('+91 98765'), "That number isn't complete");
    expect(numberProblem('98765 43210'), isNull);
    expect(numberProblem('+44 7911 123456'), isNull);
  });

  test('is shown the way people say it, and saved so that nobody can read it', () {
    expect(shownNumber('+919876543210'), '98765 43210');
    expect(shownNumber('+447911123456'), '+447911123456');
    final key = numberKey('+919876543210');
    expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(key, numberKey(fullNumber('098765 43210')!));
    expect(key, isNot(numberKey('+919876543211')));
  });
}
