import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' as fs;

import 'doc_store.dart';

/// Remembers which collections this device has fully downloaded once.
abstract interface class SyncMarks {
  bool has(String key);
  void add(String key);
}

/// Syncs with Cloud Firestore. Firestore keeps its own copy on the device, so
/// reading and writing both work offline and catch up later.
class FirestoreStore implements DocStore {
  FirestoreStore(this._db, this._marks, this._uid);

  final fs.FirebaseFirestore _db;
  final SyncMarks _marks;
  final String _uid;
  final _problems = StreamController<StoreProblem>.broadcast();

  @override
  Stream<StoreProblem> get problems => _problems.stream;

  @override
  Stream<List<Doc>> watch(String collection, {String? whereArray, Object? contains, bool catchUp = false}) {
    final col = _db.collection(collection);
    if (catchUp) return _catchUp(col);
    final query = whereArray == null ? col : col.where(whereArray, arrayContains: contains);
    return query.snapshots().map((s) => [for (final d in s.docs) _doc(d)]).handleError(_translate);
  }

  /// The free plan allows 50,000 reads a day, and a plain listener re-reads the
  /// whole collection every time the app opens. This shows what is already on
  /// the device, then listens only for records changed since the newest of
  /// those, so opening a group with 500 expenses costs a read or two.
  Stream<List<Doc>> _catchUp(fs.CollectionReference<Json> col) {
    final docs = <String, Doc>{};
    final mark = '$_uid:${col.path}';
    StreamSubscription<fs.QuerySnapshot<Json>>? sub;
    late final StreamController<List<Doc>> out;

    Future<void> start() async {
      DateTime? newest;
      if (_marks.has(mark)) {
        try {
          final cached = await col.get(const fs.GetOptions(source: fs.Source.cache));
          for (final d in cached.docs) {
            docs[d.id] = _doc(d);
            final at = d.data()['updatedAt'];
            // A record still waiting to upload has no real time yet.
            if (at is fs.Timestamp && !d.metadata.hasPendingWrites) {
              final t = at.toDate();
              if (newest == null || t.isAfter(newest)) newest = t;
            }
          }
        } on fs.FirebaseException catch (_) {
          docs.clear();
          newest = null;
        }
        if (docs.isNotEmpty && !out.isClosed) out.add(docs.values.toList());
      }
      if (out.isClosed) return;

      final since = newest?.subtract(const Duration(minutes: 5));
      final query = since == null ? col : col.where('updatedAt', isGreaterThan: fs.Timestamp.fromDate(since));
      var first = true;
      // Where the device has it all already, the server's yes is no change to the records.
      // Without asking for it that would never be known, and all be read again next time.
      sub = query
          .snapshots(includeMetadataChanges: since == null)
          .listen(
            (snap) async {
              if (since == null && !snap.metadata.isFromCache) _marks.add(mark);
              if (!first && snap.docChanges.isEmpty) return;
              first = false;
              for (final c in snap.docChanges) {
                if (c.type != fs.DocumentChangeType.removed) {
                  docs[c.doc.id] = _doc(c.doc);
                  continue;
                }
                // Dropped out of the query. Usually a rejected edit rolling back to
                // an older version, so look at what the device has now.
                try {
                  final now = await c.doc.reference.get(const fs.GetOptions(source: fs.Source.cache));
                  if (now.exists) {
                    docs[c.doc.id] = Doc(now.id, _decode(now.data()) as Json);
                    continue;
                  }
                } on fs.FirebaseException catch (_) {}
                docs.remove(c.doc.id);
              }
              if (!out.isClosed) out.add(docs.values.toList());
            },
            onError: (Object e, StackTrace s) {
              if (!out.isClosed) out.addError(_problem(e), s);
            },
          );
    }

    out = StreamController<List<Doc>>(
      onListen: start,
      onCancel: () async {
        await sub?.cancel();
        await out.close();
      },
    );
    return out.stream;
  }

  @override
  Stream<Doc?> watchDoc(String path) => _db
      .doc(path)
      .snapshots()
      .map((d) => d.exists ? Doc(d.id, _decode(d.data()) as Json) : null)
      .handleError(_translate);

  @override
  Future<Doc?> read(String path) => _guard(() async {
    final d = await _db.doc(path).get();
    return d.exists ? Doc(d.id, _decode(d.data()) as Json) : null;
  });

  @override
  Future<List<Doc>> readAll(String collection) => _guard(() async {
    final s = await _db.collection(collection).get();
    return [for (final d in s.docs) _doc(d)];
  });

  @override
  Future<void> commit(List<Write> writes) async {
    // Firestore's future only completes once the server answers, which never
    // happens offline. The change is already saved on the device by then.
    unawaited(
      _batch(writes).commit().catchError((Object e) {
        if (!_problems.isClosed) _problems.add(_problem(e));
      }),
    );
  }

  @override
  Future<void> commitAndWait(List<Write> writes) async {
    // Firestore allows 500 writes at once, but the security rules may only do
    // so much work per request, so long imports go up in small batches.
    const size = 40;
    for (var i = 0; i < writes.length; i += size) {
      final end = i + size < writes.length ? i + size : writes.length;
      await _guard(() => _batch(writes.sublist(i, end)).commit());
    }
  }

  fs.WriteBatch _batch(List<Write> writes) {
    final batch = _db.batch();
    for (final w in writes) {
      final ref = _db.doc(w.path);
      switch (w) {
        case SetDoc(:final data):
          batch.set(ref, _encode(data) as Json);
        case EditDoc(:final fields):
          batch.update(ref, _encode(fields) as Json);
        case DeleteDoc():
          batch.delete(ref);
      }
    }
    return batch;
  }

  @override
  Future<bool> createIfMissing(String path, Json data) => _guard(
    () => _db.runTransaction((tx) async {
      final ref = _db.doc(path);
      if ((await tx.get(ref)).exists) return false;
      tx.set(ref, _encode(data) as Json);
      return true;
    }),
  );

  @override
  Future<void> close() => _problems.close();

  Doc _doc(fs.DocumentSnapshot<Json> d) => Doc(d.id, _decode(d.data()) as Json);

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on fs.FirebaseException catch (e) {
      throw _problem(e);
    }
  }

  Never _translate(Object e) => throw _problem(e);
}

StoreProblem _problem(Object e) {
  if (e is StoreProblem) return e;
  if (e is fs.FirebaseException) {
    return switch (e.code) {
      'permission-denied' => const StoreProblem("Not saved. You can't change this any more.", denied: true),
      'unavailable' => const StoreProblem("You're offline. Connect and try again."),
      'resource-exhausted' => const StoreProblem("Today's limit is used up. Your changes sync tomorrow."),
      _ => StoreProblem('Something went wrong while syncing (${e.code}).'),
    };
  }
  return const StoreProblem('Something went wrong while syncing.');
}

Object? _encode(Object? v) => switch (v) {
  ServerNow() => fs.FieldValue.serverTimestamp(),
  ArrayAdd(:final values) => fs.FieldValue.arrayUnion(values),
  ArrayRemove(:final values) => fs.FieldValue.arrayRemove(values),
  RemoveField() => fs.FieldValue.delete(),
  DateTime() => fs.Timestamp.fromDate(v),
  Uint8List() => fs.Blob(v),
  Map() => <String, Object?>{for (final e in v.entries) '${e.key}': _encode(e.value)},
  List() => [for (final x in v) _encode(x)],
  _ => v,
};

Object? _decode(Object? v) => switch (v) {
  fs.Timestamp() => v.toDate(),
  fs.Blob() => v.bytes,
  Map() => <String, Object?>{for (final e in v.entries) '${e.key}': _decode(e.value)},
  List() => [for (final x in v) _decode(x)],
  _ => v,
};
