/// Something that went wrong, in words the person can act on.
abstract interface class Problem implements Exception {
  String get message;
}
