/// The one place the app reads and writes data.
///
/// Records live at paths such as `groups/abc/entries/xyz`. There are two
/// versions: [LocalStore] keeps everything on this device, and
/// [FirestoreStore] syncs with Firebase. The rest of the app can't tell which
/// it is using, so a different database later means one new class.
library;

import 'dart:async';
import 'dart:typed_data';

import '../core/problem.dart';

typedef Json = Map<String, Object?>;

class Doc {
  const Doc(this.id, this.data);
  final String id;
  final Json data;
}

/// Special values that are worked out when the write lands.
sealed class FieldOp {
  const FieldOp();
}

/// The time the write reaches the database.
class ServerNow extends FieldOp {
  const ServerNow();
}

class ArrayAdd extends FieldOp {
  const ArrayAdd(this.values);
  final List<Object?> values;
}

class ArrayRemove extends FieldOp {
  const ArrayRemove(this.values);
  final List<Object?> values;
}

class RemoveField extends FieldOp {
  const RemoveField();
}

sealed class Write {
  const Write(this.path);
  final String path;
}

/// Replaces the whole record.
class SetDoc extends Write {
  const SetDoc(super.path, this.data);
  final Json data;
}

/// Changes only the named fields of an existing record. Dots reach into nested
/// maps: `members.abc.name`.
class EditDoc extends Write {
  const EditDoc(super.path, this.fields);
  final Json fields;
}

class DeleteDoc extends Write {
  const DeleteDoc(super.path);
}

class StoreProblem implements Problem {
  const StoreProblem(this.message, {this.denied = false});
  @override
  final String message;

  /// The database refused: not a member any more, or not allowed.
  final bool denied;

  @override
  String toString() => message;
}

abstract interface class DocStore {
  /// Live contents of a collection.
  ///
  /// With [catchUp], only records changed since the last visit are downloaded
  /// and the rest come from this device. That needs every record to carry
  /// `updatedAt` and never to be hard-deleted (they are marked `deleted`).
  Stream<List<Doc>> watch(String collection, {String? whereArray, Object? contains, bool catchUp = false});

  Stream<Doc?> watchDoc(String path);

  Future<Doc?> read(String path);

  Future<List<Doc>> readAll(String collection);

  /// Applies all writes together or not at all. Returns as soon as they are
  /// saved on this device, so it works offline; a later refusal from the server
  /// arrives on [problems].
  Future<void> commit(List<Write> writes);

  /// Like [commit], but waits for the server and throws if it refuses.
  Future<void> commitAndWait(List<Write> writes);

  /// Creates a record only if nothing is there yet. Returns false if there was.
  Future<bool> createIfMissing(String path, Json data);

  Stream<StoreProblem> get problems;

  Future<void> close();
}

// ---- helpers for the on-device store and backups ---------------------------

/// Applies an [EditDoc] to a plain map.
Json applyEdit(Json base, Json fields, DateTime now) {
  final out = deepCopy(base);
  fields.forEach((key, value) {
    final parts = key.split('.');
    var at = out;
    for (final p in parts.take(parts.length - 1)) {
      final next = at[p];
      final map = next is Map ? Json.from(next) : <String, Object?>{};
      at[p] = map;
      at = map;
    }
    final last = parts.last;
    switch (value) {
      case RemoveField():
        at.remove(last);
      case ArrayAdd(:final values):
        final list = [...(at[last] as List? ?? const [])];
        for (final v in values) {
          if (!list.contains(v)) list.add(v);
        }
        at[last] = list;
      case ArrayRemove(:final values):
        at[last] = [...(at[last] as List? ?? const [])]..removeWhere(values.contains);
      default:
        at[last] = settle(value, now);
    }
  });
  return out;
}

/// Replaces [ServerNow] with a real time, at any depth.
Object? settle(Object? v, DateTime now) => switch (v) {
  ServerNow() => now,
  ArrayAdd(:final values) => [...values],
  Uint8List() => v,
  Map() => {for (final e in v.entries) '${e.key}': settle(e.value, now)},
  List() => [for (final x in v) settle(x, now)],
  _ => v,
};

Json deepCopy(Map<Object?, Object?> m) => {for (final e in m.entries) '${e.key}': _copy(e.value)};

Object? _copy(Object? v) => switch (v) {
  Uint8List() => v,
  Map() => deepCopy(v),
  List() => [for (final x in v) _copy(x)],
  _ => v,
};

/// `groups/abc/entries/xyz` → (`groups/abc/entries`, `xyz`)
(String, String) splitPath(String path) {
  final i = path.lastIndexOf('/');
  return (path.substring(0, i), path.substring(i + 1));
}
