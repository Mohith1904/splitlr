import 'dart:math';

final _random = Random.secure();

const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

/// No 0/O, 1/I/L, so a group ID can be read out over the phone.
const _codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

String _pick(String from, int n) => List.generate(n, (_) => from[_random.nextInt(from.length)]).join();

/// Unique ID for any stored record.
String newId() => _pick(_alphabet, 20);

/// Six-character group ID that people can type to ask to join.
String newGroupCode() => _pick(_codeAlphabet, 6);

/// Long secret for invite links (about 142 bits), which can't be guessed.
String newInviteToken() => _pick(_alphabet, 24);

String normaliseCode(String input) => input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

/// Stable small number from a string. Used to pick colours and rounding order.
int stableHash(String s) {
  var h = 7;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}
