import 'dart:typed_data';

import '../core/ids.dart';
import 'doc_store.dart';
import 'shrink.dart';

/// Where bill photos are kept, separate from the expenses themselves.
///
/// Firebase's file storage needs a billing account, so for now
/// photos are shrunk and stored as their own Firestore records. They are only
/// downloaded when someone opens one. To move to real file storage later, write
/// another class with these two methods and swap it in `photoStoreProvider`;
/// nothing else in the app changes.
abstract interface class PhotoStore {
  /// [owner] is `groups/<id>` for shared bills or `users/<uid>` for private ones.
  /// A [cover] is only ever shown small, so it is kept much smaller.
  Future<String> save(String owner, Uint8List photo, {bool cover = false});
  Future<Uint8List?> load(String owner, String id);

  /// Puts a copy of a photo with another owner, and returns the copy's ID.
  Future<String> copy(String from, String id, String to);
}

class DocPhotoStore implements PhotoStore {
  DocPhotoStore(this._store);
  final DocStore _store;
  final _recent = <String, Uint8List>{};

  @override
  Future<String> save(String owner, Uint8List photo, {bool cover = false}) async {
    final small = await shrinkPhoto(photo, cover: cover);
    final id = newId();
    _recent[id] = small;
    await _store.commit([
      SetDoc('$owner/photos/$id', {'bytes': small, 'updatedAt': const ServerNow()}),
    ]);
    return id;
  }

  @override
  Future<Uint8List?> load(String owner, String id) async {
    if (_recent[id] case final hit?) return hit;
    final bytes = (await _store.read('$owner/photos/$id'))?.data['bytes'];
    if (bytes is! Uint8List) return null;
    if (_recent.length > 12) _recent.remove(_recent.keys.first);
    return _recent[id] = bytes;
  }

  @override
  Future<String> copy(String from, String id, String to) async {
    final bytes = await load(from, id);
    if (bytes == null) throw const StoreProblem("A photo couldn't be found. Try again when you're online.");
    final copy = newId();
    _recent[copy] = bytes;
    await _store.commit([
      SetDoc('$to/photos/$copy', {'bytes': bytes, 'updatedAt': const ServerNow()}),
    ]);
    return copy;
  }
}
