import 'dart:async';
import 'dart:typed_data';

import 'package:sembast/blob.dart';
import 'package:sembast/sembast.dart';
import 'package:sembast/timestamp.dart';

import '../core/dates.dart';
import 'doc_store.dart';

/// Keeps everything on this device: a file on Android, IndexedDB in a browser.
class LocalStore implements DocStore {
  LocalStore(this._db);

  final Database _db;

  // One table, keyed by full path. `c` is the collection, `d` the record.
  final _docs = stringMapStoreFactory.store('docs');

  static Finder _in(String collection) => Finder(filter: Filter.equals('c', collection));

  Doc _doc(RecordSnapshot<String, Map<String, Object?>> s) => Doc(splitPath(s.key).$2, _decode(s.value['d']) as Json);

  @override
  Stream<List<Doc>> watch(String collection, {String? whereArray, Object? contains, bool catchUp = false}) => _docs
      .query(finder: _in(collection))
      .onSnapshots(_db)
      .map(
        (rows) => [
          for (final r in rows)
            if (_doc(r) case final d
                when whereArray == null || (d.data[whereArray] as List? ?? const []).contains(contains))
              d,
        ],
      );

  @override
  Stream<Doc?> watchDoc(String path) => _docs.record(path).onSnapshot(_db).map((s) => s == null ? null : _doc(s));

  @override
  Future<Doc?> read(String path) async {
    final s = await _docs.record(path).getSnapshot(_db);
    return s == null ? null : _doc(s);
  }

  @override
  Future<List<Doc>> readAll(String collection) async => [
    for (final r in await _docs.find(_db, finder: _in(collection))) _doc(r),
  ];

  /// Every record by full path. Used for backups and for moving to an account.
  Future<Map<String, Json>> everything() async => {
    for (final r in await _docs.find(_db)) r.key: _decode(r.value['d']) as Json,
  };

  @override
  Future<void> commit(List<Write> writes) => _db.transaction((tx) async {
    final now = timeNow().toUtc();
    for (final w in writes) {
      final ref = _docs.record(w.path);
      switch (w) {
        case SetDoc(:final data):
          await _put(tx, w.path, settle(data, now) as Json);
        case EditDoc(:final fields):
          final old = await ref.get(tx);
          if (old == null) throw StoreProblem('Nothing saved at ${w.path}');
          await _put(tx, w.path, applyEdit(_decode(old['d']) as Json, fields, now));
        case DeleteDoc():
          await ref.delete(tx);
      }
    }
  });

  Future<void> _put(DatabaseClient tx, String path, Json data) =>
      _docs.record(path).put(tx, {'c': splitPath(path).$1, 'd': _encode(data)});

  @override
  Future<void> commitAndWait(List<Write> writes) => commit(writes);

  @override
  Future<bool> createIfMissing(String path, Json data) => _db.transaction((tx) async {
    if (await _docs.record(path).exists(tx)) return false;
    await _put(tx, path, settle(data, timeNow().toUtc()) as Json);
    return true;
  });

  Future<void> clear() => _docs.delete(_db);

  @override
  Stream<StoreProblem> get problems => const Stream.empty();

  @override
  Future<void> close() => _db.close();
}

Object? _encode(Object? v) => switch (v) {
  DateTime() => Timestamp.fromDateTime(v),
  Uint8List() => Blob(v),
  Map() => {for (final e in v.entries) '${e.key}': _encode(e.value)},
  List() => [for (final x in v) _encode(x)],
  _ => v,
};

Object? _decode(Object? v) => switch (v) {
  Timestamp() => v.toDateTime(),
  Blob() => v.bytes,
  Map() => <String, Object?>{for (final e in v.entries) '${e.key}': _decode(e.value)},
  List() => [for (final x in v) _decode(x)],
  _ => v,
};
