/// Mobile numbers, written the same way whoever typed them, so that two people can be
/// matched by one.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'upi.dart';

/// `+919876543210`, however it was written. Null for what can't be a mobile number.
///
/// Without a country code it's from the same country as [mine], your own number, or else
/// from India.
String? fullNumber(String? text, {String? mine}) {
  // Contacts can have marks for the direction of writing in them, even before the plus.
  final raw = (text ?? '').replaceAll(RegExp(r'[\p{Cf}\s]', unicode: true), '');
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (raw.startsWith('+')) {
    // Some write the zero that is only for calls inside the country: +44 (0)7911 123456.
    digits = digits.replaceFirstMapped(RegExp('^(91|44|49|33|61|971)0'), (m) => m[1]!);
  } else if (digits.startsWith('00')) {
    digits = digits.substring(2);
  } else {
    final local = digits.replaceFirst(RegExp('^0+'), '');
    if (mine == null || mine.startsWith('+91')) return _indian(local);
    // As long as yours without its country code.
    final code = mine.length - 1 - local.length;
    if (code == 0) return _plausible(local);
    if (code < 1 || code > 3) return null;
    digits = '${mine.substring(1, 1 + code)}$local';
  }
  return digits.startsWith('91') ? _indian(digits) : _plausible(digits);
}

String? _indian(String digits) {
  final own = RegExp(r'^(?:91)?([6-9]\d{9})$').firstMatch(digits)?[1];
  return own == null ? null : '+91$own';
}

String? _plausible(String digits) => RegExp(r'^[1-9]\d{7,14}$').hasMatch(digits) ? '+$digits' : null;

/// What to say about a number that can't be right.
String? numberProblem(String text) {
  if (text.trim().isEmpty) return 'Enter your number';
  if (fullNumber(text) != null) return null;
  return text.trim().startsWith('+') ? "That number isn't complete" : 'Enter 10 digits. From abroad, start with +';
}

/// `98765 43210`, or with the country code from anywhere but India.
String shownNumber(String full) => full.startsWith('+91') ? spacedNumber(full.substring(3)) : full;

/// What stands for a number in the database, where it can't be read. Whoever has the same
/// number gets the same one.
String numberKey(String full) => sha256.convert(utf8.encode('splitlr $full')).toString();
