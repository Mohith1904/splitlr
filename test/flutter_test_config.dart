import 'dart:async';

import 'package:splitlr/core/dates.dart';

/// Every test here starts at the same moment, so it sees the same on any day.
Future<void> testExecutable(FutureOr<void> Function() tests) async {
  final began = DateTime.now(), noon = DateTime(2026, 12, 24, 12);
  timeNow = () => noon.add(DateTime.now().difference(began));
  await tests();
}
