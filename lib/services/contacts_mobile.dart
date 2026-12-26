import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _contacts = MethodChannel('splitlr/contacts');

bool get canPick => defaultTargetPlatform == TargetPlatform.android;

Future<List<(String?, String?)>> pick({required bool several}) => _people('pick', several);

Future<String?> access() => _contacts.invokeMethod<String>('access');

Future<bool> ask() async => await _contacts.invokeMethod<bool>('ask') ?? false;

Future<List<(String?, String?)>> all() => _people('all');

/// Someone with several numbers comes back with all of them. One is enough: a mobile if
/// it's marked as that, or else the first.
Future<List<(String?, String?)>> _people(String method, [Object? how]) async {
  final rows = await _contacts.invokeListMethod<Map<Object?, Object?>>(method, how) ?? const [];
  final people = <Object?, Map<Object?, Object?>>{};
  for (final row in rows) {
    final other = people[row['key']];
    if (other == null || (row['mobile'] == true && other['mobile'] != true)) people[row['key']] = row;
  }
  return [for (final p in people.values) (p['name'] as String?, p['phone'] as String?)];
}
