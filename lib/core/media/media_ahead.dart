import 'dart:async';
import 'dart:io';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/media/media_vault.dart';
import 'package:englizia/core/network/media_client.dart';

/// Pictures and clips fetched a little before they are needed (the next
/// cards', the next lesson's), so a slow line doesn't hold them up. In the
/// phone's cache, which the system may empty, within [limit]: the oldest go
/// first. Not a download: nothing promises they are there (ADR 22).
final class MediaAhead {
  MediaAhead(
    this._client,
    this._root, {
    this.limit = 40 * 1024 * 1024,
    this.largest = 4 * 1024 * 1024,
  }) {
    try {
      if (!_root.existsSync()) return;
      for (final file in _root.listSync().whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (name.endsWith(_part)) {
          file.deleteSync();
        } else {
          _kept.add(name);
        }
      }
    } on FileSystemException catch (error) {
      AppLogger.debug('Media ahead unread: $error');
    }
  }

  static const _part = '.part';

  final MediaClient _client;
  final Directory _root;

  /// Bytes kept in all.
  final int limit;

  /// A bigger file is left to be fetched when it is needed.
  final int largest;

  final _kept = <String>{};
  final _asked = <String>{};
  Future<void> _last = Future.value();

  static String _nameOf(String url) {
    final end = Uri.parse(url).path.split('.').last.toLowerCase();
    // The player tells a clip's kind by its end.
    return RegExp(r'^[a-z0-9]{2,4}$').hasMatch(end)
        ? '${mediaKeyOf(url)}.$end'
        : mediaKeyOf(url);
  }

  /// [url]'s file, once it has come; cheap, asked while building.
  File? fileOf(String url) {
    if (!url.startsWith('http')) return null;
    final name = _nameOf(url);
    if (!_kept.contains(name)) return null;
    final file = File('${_root.path}/$name');
    if (file.existsSync()) return file;
    _kept.remove(name);
    return null;
  }

  /// Fetches what isn't here of [urls], one at a time, after what was asked
  /// before. Never fails: one that doesn't come is fetched when it is needed.
  Future<void> load(Iterable<String> urls) {
    final wanted = [
      for (final url in urls)
        if (url.startsWith('http') && fileOf(url) == null && _asked.add(url))
          url,
    ];
    if (wanted.isEmpty) return _last;
    return _last = _last.then((_) async {
      var room = limit ~/ 2;
      for (final url in wanted) {
        // One lesson never takes it all, nor pushes itself out.
        final size = room > 0 ? await _fetch(url) : 0;
        room -= size;
        // One too big stays asked for, so it isn't fetched again and again.
        if (size <= largest) _asked.remove(url);
      }
    });
  }

  /// The bytes that came.
  Future<int> _fetch(String url) async {
    try {
      final bytes = await _client.fetch(Uri.parse(url));
      if (bytes.isEmpty || bytes.length > largest) return bytes.length;
      final name = _nameOf(url);
      await _root.create(recursive: true);
      final part = File('${_root.path}/$name$_part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename('${_root.path}/$name');
      _kept.add(name);
      await _trim(name);
      return bytes.length;
    } on Object catch (error) {
      AppLogger.debug('A file did not come ahead: $error');
      return 0;
    }
  }

  /// Back within [limit], the oldest first and never [latest].
  Future<void> _trim(String latest) async {
    final files = [
      for (final name in _kept)
        if (File('${_root.path}/$name') case final file when file.existsSync())
          (name: name, file: file, stat: file.statSync()),
    ]..sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
    var total = files.fold(0, (sum, one) => sum + one.stat.size);
    for (final (:name, :file, :stat) in files) {
      if (total <= limit) return;
      if (name == latest) continue;
      _kept.remove(name);
      await file.delete();
      total -= stat.size;
    }
  }
}
