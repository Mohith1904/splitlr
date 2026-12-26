/// Moving data around in one piece: from this device into an account the first
/// time someone signs in, and to or from a backup file.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../core/dates.dart';
import 'doc_store.dart';
import 'models.dart';

/// Collections under `users/<uid>`.
const privateCollections = ['people', 'loans', 'spends', 'photos'];

/// Collections under `groups/<id>` that hold the group's records.
const groupCollections = ['entries', 'activity', 'comments', 'recurring', 'photos'];

/// Rewrites a record that belonged to [from] so it belongs to [to].
Json changeOwner(Json data, String from, String to) {
  Object? walk(Object? v) => switch (v) {
    String() when v == from => to,
    String() when v.startsWith('$from/') => '$to${v.substring(from.length)}',
    Uint8List() => v,
    Map() => <String, Object?>{for (final e in v.entries) '${e.key}': walk(e.value)},
    List() => [for (final x in v) walk(x)],
    _ => v,
  };
  // Only the fields that hold account IDs: a note that says "local" is left alone.
  const keys = {'uids', 'members', 'createdBy', 'byUid'};
  return {
    for (final e in data.entries) e.key: keys.contains(e.key) ? walk(e.value) : e.value,
    // Keyed by account, and only your own entry is yours to save.
    if (data['upi'] case final Map<Object?, Object?> upi) 'upi': {to: ?upi[from]},
  };
}

/// Copies everything made before signing in to the account. Safe to run again
/// if it stops half way: records keep their IDs, so nothing is duplicated.
Future<int> moveToAccount(Map<String, Json> local, DocStore account, String uid) async {
  const old = Me.guestUid;
  final groups = <Write>[];
  final rest = <Write>[];
  final photos = <Write>[];
  final open = <Write>[];
  final profile = local['users/$old'];

  for (final e in local.entries) {
    if (e.key == 'users/$old') continue;
    final path = e.key.startsWith('users/$old/') ? 'users/$uid${e.key.substring('users/$old'.length)}' : e.key;
    final data = {...changeOwner(e.value, old, uid), 'updatedAt': const ServerNow()};
    final parts = path.split('/');
    if (parts.length == 2) {
      // Friends are let in at the end, once everything has arrived.
      final others = [...(data['uids'] as List? ?? const [])]..remove(uid);
      groups.add(
        SetDoc(path, {
          ...data,
          'uids': [uid],
        }),
      );
      if (others.isNotEmpty) {
        open.add(EditDoc(path, {'uids': ArrayAdd(others), 'updatedAt': const ServerNow()}));
      }
      continue;
    }
    (parts[2] == 'photos' ? photos : rest).add(SetDoc(path, data));
  }

  if (profile != null) {
    final there = await account.read('users/$uid');
    if (there == null) {
      await account.commitAndWait([
        SetDoc('users/$uid', {...profile, 'updatedAt': const ServerNow()}),
      ]);
    }
  }
  // Groups first: the server only accepts expenses for a group it knows.
  await account.commitAndWait(groups);
  await account.commitAndWait(rest);
  for (final p in photos) {
    await account.commitAndWait([p]); // one at a time, they're big
  }
  await account.commitAndWait(open);
  return groups.length + rest.length + photos.length;
}

// ---- backup files ----------------------------------------------------------

class Backup {
  const Backup({required this.uid, required this.made, required this.docs});
  final String uid;
  final DateTime made;
  final Map<String, Json> docs;

  String encode() => jsonEncode({
    'app': 'splitlr',
    'version': 1,
    'uid': uid,
    'made': made.toUtc().toIso8601String(),
    'docs': {for (final e in docs.entries) e.key: _toJson(e.value)},
  });

  static Backup decode(String text) {
    try {
      final m = jsonDecode(text);
      // Backups made under the app's first name open too.
      if (m is! Map || !const {'splitlr', 'barabar'}.contains(m['app']) || m['docs'] is! Map) {
        throw const FormatException();
      }
      return Backup(
        uid: m['uid'] as String,
        made: DateTime.parse(m['made'] as String).toLocal(),
        docs: {for (final e in (m['docs'] as Map).entries) '${e.key}': _fromJson(e.value) as Json},
      );
    } on Object catch (_) {
      throw const StoreProblem("That file isn't a Splitlr backup.");
    }
  }
}

Object? _toJson(Object? v) => switch (v) {
  DateTime() => {r'$time': v.toUtc().toIso8601String()},
  Uint8List() => {r'$bytes': base64Encode(v)},
  Map() => {for (final e in v.entries) '${e.key}': _toJson(e.value)},
  List() => [for (final x in v) _toJson(x)],
  _ => v,
};

Object? _fromJson(Object? v) => switch (v) {
  {r'$time': final String t} => DateTime.parse(t),
  {r'$bytes': final String b} => base64Decode(b),
  Map() => <String, Object?>{for (final e in v.entries) '${e.key}': _fromJson(e.value)},
  List() => [for (final x in v) _fromJson(x)],
  _ => v,
};

/// Gathers everything this person can see into one backup.
Future<Backup> makeBackup(DocStore store, Me me, List<Group> groups, {bool photos = true}) async {
  final docs = <String, Json>{};
  final mine = 'users/${me.uid}';
  if (await store.read(mine) case final p?) docs[mine] = p.data;
  Future<void> take(String collection) async {
    for (final d in await store.readAll(collection)) {
      docs['$collection/${d.id}'] = d.data;
    }
  }

  for (final c in privateCollections) {
    if (c != 'photos' || photos) await take('$mine/$c');
  }
  for (final g in groups) {
    if (await store.read('groups/${g.id}') case final d?) docs['groups/${g.id}'] = d.data;
    for (final c in groupCollections) {
      if (c != 'photos' || photos) await take('groups/${g.id}/$c');
    }
  }
  return Backup(uid: me.uid, made: timeNow(), docs: docs);
}

class RestoreResult {
  const RestoreResult(this.records, this.groups);
  final int records;
  final int groups;
}

/// Puts back what is missing. Anything newer than the backup is left alone, and
/// so are groups you are still in, because friends may have changed them since.
/// A group you've lost comes back as a private copy with just you in it.
Future<RestoreResult> restoreBackup(Backup b, DocStore store, Me me, List<Group> current) async {
  final writes = <Write>[];
  final photos = <Write>[];
  final groupWrites = <Write>[];
  final here = {for (final g in current) g.id};
  final mine = 'users/${me.uid}';
  var groups = 0;

  final existing = <String, Json>{};
  for (final c in privateCollections) {
    for (final d in await store.readAll('$mine/$c')) {
      existing['$mine/$c/${d.id}'] = d.data;
    }
  }

  for (final e in b.docs.entries) {
    final parts = e.key.split('/');
    if (parts.first == 'users') {
      if (parts.length == 2) {
        // Your profile: only fills in what isn't set.
        final now = (await store.read(mine))?.data;
        if (now == null) continue;
        bool blank(Object? v) => v == null || (v is Map && v.isEmpty);
        final missing = {
          for (final k in const ['upiId', 'budgets'])
            if (blank(now[k]) && !blank(e.value[k])) k: e.value[k],
        };
        if (missing.isNotEmpty) writes.add(EditDoc(mine, {...missing, 'updatedAt': const ServerNow()}));
      }
      if (parts.length != 4) continue;
      final path = '$mine/${parts[2]}/${parts[3]}';
      final now = existing[path];
      if (now != null) {
        final a = now['updatedAt'], z = e.value['updatedAt'];
        if (a is! DateTime || z is! DateTime || !z.isAfter(a)) continue;
      }
      (parts[2] == 'photos' ? photos : writes).add(
        SetDoc(path, {
          ...e.value,
          // Where you wait for someone to join is worked out again.
          if (parts[2] == 'people') 'waits': null,
          'updatedAt': const ServerNow(),
        }),
      );
      continue;
    }
    final gid = parts[1];
    // A copy made by an earlier restore counts as already here.
    if (here.contains(gid) || here.contains('$gid-${_short(me.uid)}')) continue;
    final copy = '$gid-${_short(me.uid)}';
    var data = changeOwner(e.value, b.uid, me.uid);
    if (parts.length == 2) {
      groups++;
      data = {
        ...data,
        'uids': [me.uid],
        'createdBy': me.uid,
        'code': null,
        'members': {
          for (final m in (data['members'] as Map).entries)
            '${m.key}': {
              ...(m.value as Map).cast<String, Object?>(),
              if ((m.value as Map)['uid'] != me.uid) 'uid': null,
            },
        },
      };
    }
    final path = ['groups', copy, ...parts.skip(2)].join('/');
    (parts.length == 2
            ? groupWrites
            : parts[2] == 'photos'
            ? photos
            : writes)
        .add(SetDoc(path, {...data, 'updatedAt': const ServerNow()}));
  }

  await store.commitAndWait(groupWrites);
  await store.commitAndWait(writes);
  for (final p in photos) {
    await store.commitAndWait([p]);
  }
  return RestoreResult(writes.length + photos.length, groups);
}

String _short(String uid) => uid.length <= 6 ? uid : uid.substring(0, 6);
