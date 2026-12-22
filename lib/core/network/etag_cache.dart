import 'dart:convert';
import 'dart:io';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/storage/hashed_name.dart';

/// A body as the server sent it, and the `ETag` it came with.
typedef TaggedBody = ({String etag, Object? body});

/// The server's answers to the GETs that carry an `ETag` (the map, a lesson,
/// the word and mistake banks; docs/api/README.md), to ask for each again
/// with `If-None-Match`: a `304` says the one kept is still the server's.
///
/// Losing one costs a whole answer, never a wrong one, so a failure to read
/// or write is only a miss.
abstract interface class EtagCache {
  Future<TaggedBody?> read(String key);

  Future<void> write(String key, TaggedBody answer);

  /// Everything kept, as an account's data is cleared.
  Future<void> clear();
}

/// Keeps nothing: where the phone gives no folder.
final class NoEtagCache implements EtagCache {
  const NoEtagCache();

  @override
  Future<TaggedBody?> read(String key) async => null;

  @override
  Future<void> write(String key, TaggedBody answer) async {}

  @override
  Future<void> clear() async {}
}

/// [EtagCache] on files under [root], in the app's own cache folder: the
/// system may empty it, which costs only whole answers. A file per key,
/// named by its hash; the [limit] used last stay.
final class FileEtagCache implements EtagCache {
  FileEtagCache(this._root, {this.limit = 100});

  final Directory _root;

  /// The most answers kept: the phone's own bound, not one of the panel's.
  final int limit;

  var _writes = 0;

  static const _part = '.part';

  File _file(String key) => File('${_root.path}/${hashedName(key)}');

  @override
  Future<TaggedBody?> read(String key) async {
    final file = _file(key);
    try {
      if (!file.existsSync()) return null;
      final kept = jsonDecode(await file.readAsString());
      if (kept case {'etag': final String etag, 'body': final body}) {
        // Used now: the last to go when the folder is full.
        await file.setLastModified(DateTime.now());
        return (etag: etag, body: body);
      }
    } on Object catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'A kept answer could not be read');
    }
    return null;
  }

  @override
  Future<void> write(String key, TaggedBody answer) async {
    final file = _file(key);
    try {
      await _root.create(recursive: true);
      // Written beside its place, then moved: a file is whole or absent.
      final part = File('${file.path}.${_writes++}$_part');
      await part.writeAsString(
        jsonEncode({'etag': answer.etag, 'body': answer.body}),
        flush: true,
      );
      await part.rename(file.path);
      await _prune();
    } on Object catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'An answer could not be kept');
    }
  }

  Future<void> _prune() async {
    final kept = [
      for (final entity in _root.listSync())
        if (entity is File && !entity.path.endsWith(_part))
          (file: entity, used: entity.lastModifiedSync()),
    ];
    if (kept.length <= limit) return;
    kept.sort((a, b) => a.used.compareTo(b.used));
    for (final (:file, used: _) in kept.take(kept.length - limit)) {
      await file.delete();
    }
  }

  @override
  Future<void> clear() async {
    try {
      if (_root.existsSync()) await _root.delete(recursive: true);
    } on Object catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'The kept answers stayed');
    }
  }
}
